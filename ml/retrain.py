"""
Continuous-learning pipeline  (AI prediction -> doctor decision -> dataset -> retrain -> evaluate -> deploy)

Run by the FastAPI service (admin clicks "Retrain") or manually:  python ml/retrain.py   (from backend-ai/)

Data used:
  1. Base dataset list  ml/data/base_train.csv  (columns: path,label,group)  - export it from the notebook/HAM10000
  2. Doctor-confirmed / modified predictions  (predictions.finalDiagnosis + imageUrl)
  3. Admin-approved unknown cases  (unknown_cases.status in approved|modified, addedToDataset=true)
New classes are added automatically (class_map grows, classification head is rebuilt).
The new model is promoted ONLY if its macro-F1 on a held-out set beats the active model. Nothing auto-deploys otherwise.
"""
import json, sys, datetime
from pathlib import Path
import numpy as np, pandas as pd
from pymongo import MongoClient
import tensorflow as tf
from tensorflow.keras import layers, models
from tensorflow.keras.applications import EfficientNetB0
from sklearn.model_selection import train_test_split
from sklearn.metrics import f1_score, accuracy_score, precision_score, recall_score

ROOT = Path.cwd()                              # backend-ai/
MODELS = ROOT / "models"; UPLOADS = ROOT.parent / "backend-node" / "uploads"
BASE_CSV = ROOT.parent / "ml" / "data" / "base_train.csv"
IMG = (224, 224)
env = {}
if (ROOT / ".env").exists():
    env = dict(l.strip().split("=", 1) for l in (ROOT / ".env").read_text().splitlines() if "=" in l and not l.startswith("#"))
db = MongoClient(env.get("MONGO_URI", "mongodb://127.0.0.1:27017/dermai")).get_default_database()

# ---- 1. build dataset -------------------------------------------------
rows = []
if BASE_CSV.exists():
    rows += pd.read_csv(BASE_CSV).to_dict("records")
else:
    print("WARNING: ml/data/base_train.csv not found - training only on doctor-verified data")
for p in db.predictions.find({"finalDiagnosis": {"$exists": True, "$ne": None}, "usedInModel": {"$exists": False}}):
    rows.append({"path": str(UPLOADS / Path(p["imageUrl"]).name), "label": p["finalDiagnosis"], "group": str(p["_id"]), "src": "doctor"})
for u in db.unknown_cases.find({"status": {"$in": ["approved", "modified"]}, "addedToDataset": True, "usedInModel": {"$exists": False}}):
    name = (u.get("proposedDisease") or {}).get("name")
    if name:
        for img in [u.get("imageUrl")] + (u["proposedDisease"].get("referenceImages") or []):
            if img: rows.append({"path": str(UPLOADS / Path(img).name), "label": name, "group": str(u["_id"]), "src": "unknown"})
df = pd.DataFrame(rows)
df = df[df["path"].map(lambda p: Path(p).exists())].reset_index(drop=True)
if len(df) < 50 or df["label"].nunique() < 2:
    print("Not enough data to retrain."); sys.exit(1)
classes = sorted(df["label"].unique()); idx = {c: i for i, c in enumerate(classes)}
df["y"] = df["label"].map(idx)
print(f"Dataset: {len(df)} images, {len(classes)} classes")

# held-out evaluation set (grouped by lesion/prediction to avoid leakage)
groups = df["group"].unique()
tr_g, te_g = train_test_split(groups, test_size=0.15, random_state=42)
train, test = df[df.group.isin(tr_g)], df[df.group.isin(te_g)]

def ds(d, training):
    x = tf.data.Dataset.from_tensor_slices((d["path"].values, d["y"].values))
    f = lambda p, y: (tf.image.resize(tf.io.decode_image(tf.io.read_file(p), channels=3, expand_animations=False), IMG), tf.one_hot(y, len(classes)))
    x = x.map(f, num_parallel_calls=tf.data.AUTOTUNE).batch(32)
    if training:
        aug = tf.keras.Sequential([layers.RandomFlip("horizontal_and_vertical"), layers.RandomRotation(0.2), layers.RandomZoom(0.1)])
        x = x.map(lambda a, b: (aug(a, training=True), b))
    return x.prefetch(tf.data.AUTOTUNE)

# ---- 2. model: fine-tune the active model, or rebuild the head if classes changed ----
active = json.loads((MODELS / "active.json").read_text()) if (MODELS / "active.json").exists() else None
old_classes, old_f1 = [], -1.0
if active:
    old_classes = [c["name"] for c in json.loads((MODELS / Path(active["model_path"]).parent / "class_map.json").read_text())]
    m_path = MODELS / Path(active["model_path"]).parent / "metrics.json"
    old_f1 = json.loads(m_path.read_text()).get("f1", -1) if m_path.exists() else -1
    model = tf.keras.models.load_model(MODELS / Path(active["model_path"]).parent / "model.keras", compile=False)
    if old_classes != classes:                       # a NEW disease was added -> new classification head
        feat = model.get_layer("dense").output if "dense" in [l.name for l in model.layers] else model.layers[-2].output
        out = layers.Dense(len(classes), activation="softmax", name="predictions")(feat)
        model = models.Model(model.input, out)
else:
    base = EfficientNetB0(include_top=False, weights="imagenet", input_shape=IMG + (3,))
    x = layers.Dropout(0.3)(layers.GlobalAveragePooling2D()(base.output))
    model = models.Model(base.input, layers.Dense(len(classes), activation="softmax", name="predictions")(x))

cw = (len(train) / (len(classes) * train["y"].value_counts())).to_dict()
model.compile(optimizer=tf.keras.optimizers.Adam(1e-5), loss="categorical_crossentropy", metrics=["accuracy"])
model.fit(ds(train, True), epochs=8, class_weight=cw,
          callbacks=[tf.keras.callbacks.EarlyStopping(monitor="loss", patience=2, restore_best_weights=True)])

# ---- 3. evaluate ---------------------------------------------------------
pred = model.predict(ds(test, False)).argmax(1); yt = test["y"].values
metrics = dict(accuracy=float(accuracy_score(yt, pred)), precision=float(precision_score(yt, pred, average="macro", zero_division=0)),
               recall=float(recall_score(yt, pred, average="macro", zero_division=0)), f1=float(f1_score(yt, pred, average="macro", zero_division=0)))
print("New model:", metrics, "| current active F1:", old_f1)

# ---- 4. register + promote only if better -----------------------------------
n = db.model_versions.count_documents({}) + 1
version = f"v{n + 1}" if (MODELS / f"v{n}").exists() else f"v{n}"
out = MODELS / version; out.mkdir(parents=True, exist_ok=True)
model.save(out / "model.keras")
risk = {c["name"]: c.get("risk", "medium") for c in (json.loads((MODELS / Path(active["model_path"]).parent / "class_map.json").read_text()) if active else [])}
dis = {d["name"]: d for d in db.disease_database.find()}
class_map = [{"code": (dis.get(c) or {}).get("modelClassCode") or c.lower().replace(" ", "_"), "name": c, "risk": (dis.get(c) or {}).get("riskLevel") or risk.get(c, "medium")} for c in classes]
(out / "class_map.json").write_text(json.dumps(class_map, indent=2)); (out / "metrics.json").write_text(json.dumps(metrics, indent=2))
promote = metrics["f1"] > old_f1
db.model_versions.insert_one({"version": version, "modelPath": f"models/{version}/model.keras", "classes": classes, "metrics": metrics,
                              "isActive": promote, "trainedAt": datetime.datetime.utcnow(), "createdAt": datetime.datetime.utcnow(), "updatedAt": datetime.datetime.utcnow()})
if promote:
    db.model_versions.update_many({"version": {"$ne": version}}, {"$set": {"isActive": False}})
    (MODELS / "active.json").write_text(json.dumps({"version": version, "model_path": f"models/{version}/model.keras", "temperature": (active or {}).get("temperature", 1.0)}, indent=2))
    db.predictions.update_many({"finalDiagnosis": {"$exists": True}, "usedInModel": {"$exists": False}}, {"$set": {"usedInModel": version}})
    db.unknown_cases.update_many({"addedToDataset": True, "usedInModel": {"$exists": False}}, {"$set": {"usedInModel": version}})
    print(f"PROMOTED {version} (F1 {metrics['f1']:.3f} > {old_f1:.3f})")
else:
    print(f"NOT promoted: {version} is not better than the active model. Admin may still deploy it manually.")
