# Training the model (step by step)

The notebook `notebooks/skin_disease_training.ipynb` trains EfficientNetB0 on HAM10000 and exports everything the AI service needs.
It was executed end to end on a small synthetic stand-in dataset to verify the code (all cells run, files are exported, and the FastAPI service loads the result and produces Grad-CAM). **It has not been run on the real HAM10000 data** because that data cannot be downloaded from the build environment - the accuracy numbers come from your run.

## Option A - Google Colab (recommended, free GPU, ~30-60 min)
1. Open https://colab.research.google.com -> *File -> Upload notebook* -> choose `ml/notebooks/skin_disease_training.ipynb`.
2. *Runtime -> Change runtime type -> T4 GPU -> Save*.
3. Get a Kaggle token: kaggle.com -> your avatar -> *Settings* -> *Create New Token* (downloads `kaggle.json`). Open the dataset page once ("Skin Cancer MNIST: HAM10000") and accept its terms.
4. *Runtime -> Run all*. When asked, upload `kaggle.json`.
5. The last cell downloads `models.zip`. Unzip it into `dermai/backend-ai/` so you have:
   ```
   backend-ai/models/active.json
   backend-ai/models/v1/model.keras
   backend-ai/models/v1/class_map.json
   backend-ai/models/v1/metrics.json
   ```
6. In `backend-ai/.env` set `ALLOW_DEMO_MODE=false`, then restart `uvicorn app.main:app --port 8000`.
7. Check `http://localhost:8000/health` -> `"demo": false, "model_version": "v1"`. If MongoDB is running, v1 also appears under *Admin dashboard -> Model versions*.

## Option B - your own computer
```bash
pip install jupyter pandas matplotlib seaborn scikit-learn opencv-python-headless tensorflow
# download HAM10000 from Kaggle and unzip into ml/notebooks/HAM10000/  (HAM10000_metadata.csv + the image folders)
cd ml/notebooks && jupyter notebook
```
A CPU run takes hours; use a GPU if you have one. Settings can be changed with environment variables before starting Jupyter: `DERMAI_DATA`, `DERMAI_OUT`, `DERMAI_EPOCHS_HEAD`, `DERMAI_EPOCHS_FINE`, `DERMAI_BATCH`.

## If your first run looks weak (example: accuracy 67%, macro-F1 0.44, melanoma recall 44%)
Accuracy is misleading on HAM10000 because ~67% of images are nevi. The notebook now (a) early-stops on **validation macro-F1** instead of `val_loss` (class weights make `val_loss` rise even while rare-class recall improves), (b) uses **square-root class weights** (full "balanced" weights over-predict rare classes: very low precision for akiec/df), and (c) fine-tunes the top ~80 layers at 1e-4 for up to 25 epochs. Tunables: `DERMAI_CW_POWER` (0.5 default, 1.0 = fully balanced), `DERMAI_EPOCHS_FINE`. If results are still weak, try a larger backbone (EfficientNetB3 at 300px), focal loss, or test-time augmentation, and always report per-class recall.

## Is the accuracy good enough for the app?
Reference run (before the improved recipe): test accuracy 67.2%, macro-F1 0.44, melanoma recall 44%, basal-cell recall 30%. That is **not** good enough to present as a reliable detector: always answering "nevus" already scores ~67% accuracy, and more than half of the cancers are missed.
Sensible targets before your final demo / report (lesion-grouped split): **macro-F1 >= 0.65, melanoma recall >= 0.70 (precision >= 0.5), basal-cell recall >= 0.65, balanced accuracy >= 0.70.** Published HAM10000 papers often report 85-90% accuracy, but many split by image (data leakage); with a lesion-grouped split expect lower.
The app adds safety nets that do not replace accuracy: *Unknown case* (confidence below `UNKNOWN_THRESHOLD`), a **high-risk alert** (`HIGH_RISK_ALERT_THRESHOLD`, default 0.30: combined melanoma + BCC probability) and mandatory doctor review. Lower the alert threshold to favour sensitivity (more alerts, fewer missed cancers).

## What to expect and check
* Typical overall accuracy on the lesion-grouped test set is roughly 75-85%. Melanoma and the rare classes (akiec, df, vasc) are harder: judge the **per-class recall** table, the confusion matrix and the ROC curves (notebook section 8), not accuracy alone.
* Section 9 prints accuracy and coverage at several confidence thresholds. Choose `UNKNOWN_THRESHOLD` (in `backend-ai/.env`) where accuracy on the kept cases is acceptable; cases below it become "Unknown case. Doctor review required."
* Section 10 shows Grad-CAM overlays. Check that the heat sits on the lesion, not on the background or rulers.
* If recall for a class is near zero: train longer (`DERMAI_EPOCHS_FINE=20`), confirm class weights are printed, and check the split printed three non-empty sets.
* Use the same major TensorFlow version for training and serving (the repo requires `tensorflow>=2.16,<3`).

## Limitations to state in your report
HAM10000 is dermoscopy data (not phone photos), melanocytic nevi are ~67% of images, and one lesion has several images (hence the grouped split). For better real-world performance add clinical-photo data (Fitzpatrick17k, PAD-UFES-20) and validate externally.
