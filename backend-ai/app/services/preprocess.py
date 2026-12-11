import io
import numpy as np
from PIL import Image, UnidentifiedImageError

IMG_SIZE = (224, 224)


def load_image(data: bytes) -> Image.Image:
    """Validate and decode an uploaded image."""
    try:
        img = Image.open(io.BytesIO(data))
        img.verify()
        img = Image.open(io.BytesIO(data)).convert("RGB")
    except (UnidentifiedImageError, OSError):
        raise ValueError("Uploaded file is not a valid image")
    return img


def to_array(img: Image.Image) -> np.ndarray:
    """Resize to model input. EfficientNet in Keras expects raw 0-255 floats (rescaling is inside the model)."""
    return np.asarray(img.resize(IMG_SIZE), dtype="float32")[None, ...]
