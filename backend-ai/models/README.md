Trained models live here. The notebook (ml/notebooks/skin_disease_training.ipynb) exports:

    models/v1/model.keras
    models/v1/class_map.json
    models/active.json   -> {"version": "v1", "model_path": "models/v1/model.keras", "temperature": 1.0}

If no model exists and ALLOW_DEMO_MODE=true, the service runs a clearly-labelled DEMO model (random-looking outputs) so you can test the whole app.
