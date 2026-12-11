import base64
import io
import numpy as np
import cv2
from PIL import Image
from ..config import settings


def _region_name(cx: float, cy: float) -> str:
    v = "upper" if cy < 0.4 else "lower" if cy > 0.6 else "central"
    h = "left" if cx < 0.4 else "right" if cx > 0.6 else ""
    return f"{v} {h}".strip() if (v != "central" or h) else "central"


def compute_heatmap(model, arr: np.ndarray, class_idx: int) -> np.ndarray:
    import tensorflow as tf
    grad_model = tf.keras.Model(model.inputs, [model.get_layer(settings.last_conv_layer).output, model.output])
    with tf.GradientTape() as tape:
        conv_out, preds = grad_model([arr])
        score = preds[:, class_idx]
    grads = tape.gradient(score, conv_out)
    weights = tf.reduce_mean(grads, axis=(0, 1, 2))
    cam = tf.reduce_sum(conv_out[0] * weights, axis=-1).numpy()
    cam = np.maximum(cam, 0)
    return cam / (cam.max() + 1e-8)


def demo_heatmap(image_bytes: bytes) -> np.ndarray:
    """Centre-weighted placeholder heatmap for DEMO mode only."""
    y, x = np.mgrid[0:14, 0:14]
    return np.exp(-(((x - 7) ** 2 + (y - 7) ** 2) / 20.0)).astype("float32")


def overlay(img: Image.Image, cam: np.ndarray):
    """Returns (base64 PNG of heatmap overlay with highlighted region box, plain-language explanation)."""
    w, h = img.size
    heat = cv2.resize(cam, (w, h))
    colored = cv2.applyColorMap(np.uint8(255 * heat), cv2.COLORMAP_JET)
    colored = cv2.cvtColor(colored, cv2.COLOR_BGR2RGB)
    base = np.asarray(img)
    out = cv2.addWeighted(base, 0.55, colored, 0.45, 0)
    mask = (heat > 0.6).astype("uint8")
    cnts, _ = cv2.findContours(mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    text = "The model's attention is spread across the image without a clear focus."
    if cnts:
        x, y, bw, bh = cv2.boundingRect(np.vstack(cnts))
        cv2.rectangle(out, (x, y), (x + bw, y + bh), (255, 255, 255), 2)
        pct = int(mask.mean() * 100)
        region = _region_name((x + bw / 2) / w, (y + bh / 2) / h)
        text = (f"The model focused mainly on the {region} area of the image (highlighted box). "
                f"About {pct}% of the image received high attention, which usually corresponds to the lesion and its borders.")
    buf = io.BytesIO()
    Image.fromarray(out).save(buf, format="PNG")
    return base64.b64encode(buf.getvalue()).decode(), text
