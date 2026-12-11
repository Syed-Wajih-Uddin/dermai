import json
import subprocess
import sys
import threading
from pathlib import Path
from fastapi import FastAPI, UploadFile, File, Form, Header, HTTPException, Depends
from pydantic import BaseModel
from .config import settings
from .services import preprocess, gradcam, qwen
from .services.inference import holder

ROOT = Path(__file__).resolve().parents[1]  # backend-ai/
app = FastAPI(title="DermAI AI Service", version="1.0.0")
retrain_state = {"running": False, "log": "", "returncode": None}


def require_key(x_api_key: str = Header(default="")):
    """Internal service: only the Node backend (which knows the key) may call it."""
    if settings.ai_api_key and x_api_key != settings.ai_api_key:
        raise HTTPException(401, "Invalid API key")


def register_active_model():
    """Make the trained model from the notebook visible in the Admin 'Model versions' panel."""
    try:
        pointer = ROOT / settings.active_model_pointer
        if holder.demo or not pointer.exists():
            return
        from datetime import datetime
        from pymongo import MongoClient
        meta = json.loads(pointer.read_text())
        db = MongoClient(settings.mongo_uri, serverSelectionTimeoutMS=2000).get_default_database()
        if db.model_versions.count_documents({"version": meta["version"]}):
            return
        mdir = ROOT / Path(meta["model_path"]).parent
        mfile = mdir / "metrics.json"
        now = datetime.utcnow()
        db.model_versions.insert_one({"version": meta["version"], "modelPath": meta["model_path"], "classes": [c["name"] for c in holder.classes],
                                      "metrics": json.loads(mfile.read_text()) if mfile.exists() else {}, "isActive": True, "trainedAt": now, "createdAt": now, "updatedAt": now})
    except Exception as e:  # never block startup
        print("Could not register model version:", e)


@app.on_event("startup")
def startup():
    holder.load()
    register_active_model()


@app.get("/health")
async def health():
    return {"status": "ok", "model_version": holder.version, "demo": holder.demo, "classes": len(holder.classes), "qwen": await qwen.available()}


@app.post("/predict", dependencies=[Depends(require_key)])
async def predict(file: UploadFile = File(...), meta: str = Form("{}")):
    data = await file.read()
    if len(data) > 8 * 1024 * 1024:
        raise HTTPException(413, "Image too large")
    try:
        img = preprocess.load_image(data)
    except ValueError as e:
        raise HTTPException(400, str(e))
    arr = preprocess.to_array(img)
    probs = holder.predict_probs(arr, data)
    order = probs.argsort()[::-1]
    top = [{"code": holder.classes[i]["code"], "name": holder.classes[i]["name"], "confidence": round(float(probs[i]), 4)} for i in order[:3]]
    best = int(order[0])
    conf = float(probs[best])
    is_unknown = conf < settings.unknown_threshold  # low confidence -> "Unknown case. Doctor review required."
    malignant = float(sum(probs[i] for i, c in enumerate(holder.classes) if c.get("risk") == "high"))
    high_risk_alert = malignant >= settings.high_risk_alert_threshold

    # Explainable AI: Grad-CAM heatmap + highlighted region
    if holder.model is not None:
        cam = gradcam.compute_heatmap(holder.model, arr, best)
    else:
        cam = gradcam.demo_heatmap(data)
    overlay_b64, xai_text = gradcam.overlay(img.resize((448, 448)), cam)
    if holder.demo:
        xai_text = "[DEMO MODE - not a real model] " + xai_text
    return {
        "disease_code": holder.classes[best]["code"], "disease": holder.classes[best]["name"], "confidence": round(conf, 4),
        "risk_level": holder.classes[best].get("risk", "medium"), "is_unknown": is_unknown, "top": top,
        "malignant_probability": round(malignant, 4), "high_risk_alert": high_risk_alert,
        "gradcam_base64": overlay_b64, "xai_text": xai_text, "model_version": holder.version, "demo": holder.demo,
    }


@app.post("/qwen/{task}", dependencies=[Depends(require_key)])
async def qwen_task(task: str, payload: dict):
    try:
        return {"text": await qwen.generate(task, payload)}
    except ValueError as e:
        raise HTTPException(400, str(e))
    except Exception as e:
        raise HTTPException(503, f"Qwen unavailable: {e}")


class ReloadBody(BaseModel):
    model_path: str | None = None


@app.post("/admin/reload-model", dependencies=[Depends(require_key)])
def reload_model(body: ReloadBody):
    try:
        holder.load(body.model_path)
    except Exception as e:
        raise HTTPException(400, str(e))
    return {"model_version": holder.version}


def _run_retrain():
    retrain_state.update(running=True, log="", returncode=None)
    p = subprocess.Popen([sys.executable, str(ROOT.parent / "ml" / "retrain.py")], cwd=str(ROOT), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    for line in p.stdout:
        retrain_state["log"] = (retrain_state["log"] + line)[-6000:]
    p.wait()
    retrain_state.update(running=False, returncode=p.returncode)
    if p.returncode == 0:
        try:
            holder.load()  # pick up a newly promoted model
        except Exception as e:
            retrain_state["log"] += f"\nReload failed: {e}"


@app.post("/admin/retrain", dependencies=[Depends(require_key)])
def retrain():
    if retrain_state["running"]:
        raise HTTPException(409, "Retraining already running")
    threading.Thread(target=_run_retrain, daemon=True).start()
    return {"started": True}


@app.get("/admin/retrain/status", dependencies=[Depends(require_key)])
def retrain_status():
    return retrain_state
