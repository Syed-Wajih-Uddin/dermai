import json
import hashlib
import threading
from pathlib import Path
import numpy as np
from ..config import settings, DEFAULT_CLASSES

BASE = Path(__file__).resolve().parents[2]


class ModelHolder:
    """Loads the ACTIVE model (see models/active.json). New diseases = new class_map + retrained model; no code change."""

    def __init__(self):
        self.model = None
        self.classes = DEFAULT_CLASSES
        self.temperature = 1.0
        self.version = "none"
        self.demo = False
        self.lock = threading.Lock()

    def load(self, model_path: str | None = None):
        with self.lock:
            pointer = BASE / settings.active_model_pointer
            meta = {}
            if model_path is None and pointer.exists():
                meta = json.loads(pointer.read_text())
                model_path = meta.get("model_path")
            if model_path and (BASE / model_path).exists():
                import tensorflow as tf  # imported lazily so the API starts fast
                self.model = tf.keras.models.load_model(BASE / model_path, compile=False)
                cmap = BASE / Path(model_path).parent / "class_map.json"
                self.classes = json.loads(cmap.read_text()) if cmap.exists() else DEFAULT_CLASSES
                self.temperature = float(meta.get("temperature", 1.0))
                self.version = meta.get("version", Path(model_path).parent.name)
                self.demo = False
            elif settings.allow_demo_mode:
                self.model, self.classes, self.version, self.demo, self.temperature = None, DEFAULT_CLASSES, "demo", True, 1.0
            else:
                raise RuntimeError("No trained model found. Train one with ml/notebooks and place it in models/active.json")

    def predict_probs(self, arr: np.ndarray, image_bytes: bytes) -> np.ndarray:
        if self.model is None:  # DEMO: deterministic pseudo-probabilities from the image hash. NOT a real diagnosis.
            seed = int(hashlib.sha256(image_bytes).hexdigest()[:8], 16)
            rng = np.random.default_rng(seed)
            p = rng.dirichlet(np.ones(len(self.classes)) * 0.6)
            return p.astype("float32")
        p = self.model.predict(arr, verbose=0)[0]
        # temperature scaling for better-calibrated confidence
        logits = np.log(np.clip(p, 1e-8, 1)) / max(self.temperature, 1e-3)
        e = np.exp(logits - logits.max())
        return (e / e.sum()).astype("float32")


holder = ModelHolder()
