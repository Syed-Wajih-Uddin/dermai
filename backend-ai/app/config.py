from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")
    ai_api_key: str = ""
    unknown_threshold: float = 0.50
    # If the COMBINED probability of high-risk classes (melanoma + basal cell carcinoma ...) reaches this value, raise a safety alert
    # even when another class (e.g. nevus) is the top prediction. Protects recall on the dangerous classes.
    high_risk_alert_threshold: float = 0.30
    allow_demo_mode: bool = True
    active_model_pointer: str = "models/active.json"
    last_conv_layer: str = "top_activation"
    qwen_base_url: str = "http://localhost:11434/v1"
    qwen_model: str = "qwen2.5:7b"
    qwen_api_key: str = "ollama"
    mongo_uri: str = "mongodb://127.0.0.1:27017/dermai"


settings = Settings()

# Default HAM10000 class map used by the DEMO model and as a fallback.
DEFAULT_CLASSES = [
    {"code": "akiec", "name": "Actinic Keratosis", "risk": "medium"},
    {"code": "bcc", "name": "Basal Cell Carcinoma", "risk": "high"},
    {"code": "bkl", "name": "Benign Keratosis", "risk": "low"},
    {"code": "df", "name": "Dermatofibroma", "risk": "low"},
    {"code": "mel", "name": "Melanoma", "risk": "high"},
    {"code": "nv", "name": "Melanocytic Nevus", "risk": "low"},
    {"code": "vasc", "name": "Vascular Lesion", "risk": "low"},
]
