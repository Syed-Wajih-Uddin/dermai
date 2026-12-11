import httpx
from ..config import settings

DISCLAIMER = "AI-generated information is for assistance only and does not replace professional medical advice."

SYSTEM = (
    "You are a medical communication assistant inside a dermatology platform. "
    "You MUST NOT diagnose, confirm a diagnosis, or prescribe treatment. You only explain, summarise and help draft text "
    "based on the data given. The AI classifier's output is a statistical suggestion, not a diagnosis. "
    "Use cautious wording ('may', 'can', 'a doctor will confirm'). Never claim certainty. "
    "Always encourage consulting a dermatologist, and urge urgent care for rapidly changing, bleeding or painful lesions."
)

AUDIENCE = {
    "patient": "Write for a patient with no medical background: simple, calm, supportive language, short paragraphs.",
    "doctor": "Write for a dermatologist: concise clinical language. Everything is decision support; the doctor decides.",
    "admin": "Write for a platform administrator: concise analytical summary with key trends and suggestions.",
}

TASKS = {
    "patient-explain": "Explain in simple words what the AI result may mean, what the condition generally is, and the next sensible step. Mention the confidence honestly. If the case is unknown, explain that a doctor must review it.",
    "patient-faq": "Write 5 frequently asked questions with short answers about this condition. If the patient asked a specific question, answer that first.",
    "patient-terms": "Explain the medical terms related to this result (e.g. lesion, pigmentation, benign, malignant, dermoscopy) in plain language as a short glossary.",
    "patient-lifestyle": "Give general lifestyle suggestions (sun protection, skin checks, habits). No medicines or doses.",
    "patient-precautions": "Give general precautions and warning signs that mean the patient should seek care quickly. No medicines or doses.",
    "doctor-summary": "Write a concise case summary: patient context, lesion description from the reported data, AI suggestion with confidence and the Grad-CAM note, and open questions.",
    "doctor-notes": "Draft concise clinical notes for the chart (presenting complaint, relevant history, lesion description from the reported data, AI findings with confidence, items to verify). Mark everything as DRAFT for the doctor to edit; do not invent examination findings.",
    "doctor-soap": "Draft SOAP notes (Subjective, Objective, Assessment, Plan) from the data. Mark the Assessment and Plan as DRAFT for the doctor to complete; do not invent examination findings.",
    "doctor-differential": "List a differential-diagnosis SUGGESTION list (most to least relevant) with the features that support or argue against each, and suggested confirmatory steps (e.g. dermoscopy, biopsy). Label as decision support only.",
    "doctor-report": "Draft a medical report for the doctor to edit: findings, AI assistance used, impression (DRAFT), recommendations and follow-up.",
    "admin-summary": "Summarise platform analytics (users, predictions, AI agreement with doctors, disease distribution, trends, system status) and give 3 short, practical suggestions. Write it like a monthly report.",
}


async def generate(task: str, payload: dict) -> str:
    if task not in TASKS:
        raise ValueError("Unknown Qwen task")
    audience = AUDIENCE[task.split("-")[0]]
    user_msg = f"{TASKS[task]}\n\nData (JSON):\n{payload}"
    body = {
        "model": settings.qwen_model, "temperature": 0.3, "max_tokens": 700,
        "messages": [{"role": "system", "content": f"{SYSTEM}\n{audience}"}, {"role": "user", "content": user_msg}],
    }
    async with httpx.AsyncClient(timeout=120) as client:
        r = await client.post(f"{settings.qwen_base_url.rstrip('/')}/chat/completions", json=body,
                              headers={"Authorization": f"Bearer {settings.qwen_api_key}"})
        r.raise_for_status()
        text = r.json()["choices"][0]["message"]["content"].strip()
    return f"{text}\n\n_{DISCLAIMER}_"


async def available() -> bool:
    try:
        async with httpx.AsyncClient(timeout=2) as c:
            await c.get(f"{settings.qwen_base_url.rstrip('/')}/models", headers={"Authorization": f"Bearer {settings.qwen_api_key}"})
        return True
    except Exception:
        return False
