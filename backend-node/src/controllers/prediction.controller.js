const fs = require('fs');
const path = require('path');
const Prediction = require('../models/Prediction');
const DiseaseInfo = require('../models/DiseaseInfo');
const DoctorReview = require('../models/DoctorReview');
const Prescription = require('../models/Prescription');
const UnknownCase = require('../models/UnknownCase');
const Report = require('../models/Report');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const paginate = require('../utils/paginate');
const ai = require('../services/ai');
const { notify, notifyRole } = require('../services/notify');
const { makePdf, header, DISCLAIMER } = require('../services/pdf');
const { logAudit } = require('../middleware/audit');

const FIELDS = ['symptoms', 'duration', 'bodyLocation', 'painLevel', 'itching', 'previousHistory'];

// POST /api/predictions  (multipart: image + symptom fields)
exports.create = asyncHandler(async (req, res) => {
  if (!req.file) throw new ApiError(400, 'Skin image is required');
  let r;
  try { r = await ai.predict(req.file.path, req.body); }
  catch (e) { console.error('AI service error:', e.message); await notifyRole('admin', 'System alert', 'AI service failed to process a prediction request', 'system', '/admin'); throw new ApiError(502, 'AI service is unavailable. Please try again later.'); }

  const disease = r.is_unknown ? null : await DiseaseInfo.findOne({ modelClassCode: r.disease_code });
  const pred = new Prediction({
    patient: req.user._id, imageUrl: `/uploads/${req.file.filename}`,
    predictedDisease: r.is_unknown ? 'Unknown' : (disease?.name || r.disease), predictedCode: r.disease_code,
    confidence: r.confidence, topPredictions: (r.top || []).map((t) => ({ disease: t.name, confidence: t.confidence })),
    riskLevel: r.high_risk_alert ? 'high' : (r.is_unknown ? 'unknown' : (disease?.riskLevel || r.risk_level)), isUnknown: r.is_unknown,
    malignantProbability: r.malignant_probability, highRiskAlert: !!r.high_risk_alert,
    xaiExplanation: r.xai_text, modelVersion: r.model_version, demoModel: !!r.demo,
  });
  FIELDS.forEach((f) => { if (req.body[f] !== undefined) pred[f] = req.body[f]; });
  if (r.gradcam_base64) {
    const name = `gradcam_${pred._id}.png`;
    fs.writeFileSync(path.join('uploads', name), Buffer.from(r.gradcam_base64, 'base64'));
    pred.gradcamUrl = `/uploads/${name}`;
  }
  try { // Qwen is optional: the prediction is still saved if the LLM is offline
    const q = await ai.qwen('patient-explain', { disease: pred.predictedDisease, confidence: pred.confidence, is_unknown: pred.isUnknown, symptoms: pred.symptoms, body_location: pred.bodyLocation, duration: pred.duration, xai_text: pred.xaiExplanation });
    pred.qwenExplanation = q.text;
  } catch (e) { console.warn('Qwen unavailable:', e.message); }
  await pred.save();

  if (pred.isUnknown) await UnknownCase.create({ prediction: pred._id, imageUrl: pred.imageUrl, symptoms: pred.symptoms, aiOutput: r.top });
  await notify(req.user._id, 'Prediction completed', (pred.isUnknown ? 'Unknown case. Doctor review required.' : `Result: ${pred.predictedDisease}`) + (pred.highRiskAlert ? ' - safety alert: please see a dermatologist soon.' : ''), 'prediction', `/prediction/${pred._id}`);
  await notifyRole('doctor', 'Pending AI review', `${pred.highRiskAlert ? 'HIGH-RISK ALERT - ' : ''}New case from ${req.user.fullName}`, 'review', `/prediction/${pred._id}`);
  await logAudit(req, 'Prediction created', null, { id: pred._id, disease: pred.predictedDisease, confidence: pred.confidence });
  res.status(201).json({ success: true, data: pred });
});

exports.list = asyncHandler(async (req, res) => {
  const filter = {};
  if (req.user.role === 'patient') filter.patient = req.user._id;
  if (['pending', 'reviewed'].includes(req.query.reviewStatus)) filter.reviewStatus = req.query.reviewStatus;
  res.json(await paginate(Prediction, filter, req, { populate: { path: 'patient', select: 'fullName profilePicture' } }));
});

const loadPrediction = async (req) => {
  const p = await Prediction.findById(req.params.id).populate('patient', 'fullName email gender dateOfBirth profilePicture medicalHistory allergies');
  if (!p) throw new ApiError(404, 'Prediction not found');
  if (req.user.role === 'patient' && !p.patient._id.equals(req.user._id)) throw new ApiError(403, 'Access denied');
  return p;
};

exports.get = asyncHandler(async (req, res) => {
  const p = await loadPrediction(req);
  const [disease, review, prescriptions] = await Promise.all([
    DiseaseInfo.findOne({ modelClassCode: p.predictedCode }),
    DoctorReview.findOne({ prediction: p._id }).sort('-createdAt').populate('doctor', 'fullName'),
    Prescription.find({ prediction: p._id }).sort('-createdAt').populate('doctor', 'fullName'),
  ]);
  res.json({ success: true, data: p, disease, review, prescriptions });
});

// POST /api/predictions/:id/review  (doctor decision becomes the final medical record)
exports.review = asyncHandler(async (req, res) => {
  const p = await Prediction.findById(req.params.id);
  if (!p) throw new ApiError(404, 'Prediction not found');
  const { action, finalDiagnosis, notes, labTest, followUpDate } = req.body;
  if (action === 'modified' && !finalDiagnosis) throw new ApiError(400, 'Final diagnosis is required when modifying');
  if (action === 'lab_test' && !labTest) throw new ApiError(400, 'Describe the laboratory test');

  const prev = { reviewStatus: p.reviewStatus, predictedDisease: p.predictedDisease, finalDiagnosis: p.finalDiagnosis };
  const diagnosis = action === 'confirmed' ? p.predictedDisease : action === 'modified' ? finalDiagnosis : undefined;
  const rev = await DoctorReview.create({ prediction: p._id, doctor: req.user._id, patient: p.patient, action, finalDiagnosis: diagnosis, notes, labTest, followUpDate: followUpDate || undefined });
  if (['confirmed', 'modified', 'rejected'].includes(action)) {
    p.reviewStatus = 'reviewed';
    if (diagnosis && diagnosis !== 'Unknown') p.finalDiagnosis = diagnosis;  // used later for dataset updates / retraining
  }
  await p.save();
  if (p.isUnknown) await UnknownCase.updateOne({ prediction: p._id }, { doctorComments: notes || '' });

  const msg = { confirmed: 'Your doctor confirmed the AI result.', modified: `Your doctor updated the diagnosis to ${finalDiagnosis}.`, rejected: 'Your doctor rejected the AI prediction.', request_image: 'Your doctor requests another image.', lab_test: `Your doctor recommends a lab test: ${labTest}` }[action];
  await notify(p.patient, 'Doctor response', msg, 'review', `/prediction/${p._id}`);
  await logAudit(req, action === 'modified' ? 'Doctor modified diagnosis' : `Doctor review: ${action}`, prev, { reviewStatus: p.reviewStatus, finalDiagnosis: p.finalDiagnosis, notes });
  res.status(201).json({ success: true, data: rev });
});

// POST /api/predictions/:id/assist  -> Qwen (explanations only, never a diagnosis)
const PATIENT_TASKS = ['explain', 'faq', 'terms', 'lifestyle', 'precautions'];
const DOCTOR_TASKS = ['summary', 'notes', 'soap', 'differential', 'report'];
exports.assist = asyncHandler(async (req, res) => {
  const { task, question } = req.body;
  const role = req.user.role === 'patient' ? 'patient' : 'doctor';
  if (!(role === 'patient' ? PATIENT_TASKS : DOCTOR_TASKS).includes(task)) throw new ApiError(400, 'Task not available for your role');
  const p = await loadPrediction(req);
  const review = await DoctorReview.findOne({ prediction: p._id }).sort('-createdAt');
  let out;
  try {
    out = await ai.qwen(`${role}-${task}`, {
      disease: p.finalDiagnosis || p.predictedDisease, ai_prediction: p.predictedDisease, confidence: p.confidence, is_unknown: p.isUnknown, risk: p.riskLevel,
      symptoms: p.symptoms, duration: p.duration, body_location: p.bodyLocation, pain_level: p.painLevel, itching: p.itching, history: p.previousHistory,
      xai_text: p.xaiExplanation, top: p.topPredictions, doctor_notes: review?.notes, question,
      patient: role === 'doctor' ? { gender: p.patient.gender, dob: p.patient.dateOfBirth, allergies: p.patient.allergies, medicalHistory: p.patient.medicalHistory } : undefined,
    });
  } catch (e) { throw new ApiError(503, 'Qwen assistant is not available right now'); }
  if (task === 'explain' && role === 'patient') { p.qwenExplanation = out.text; await p.save(); }
  res.json({ success: true, text: out.text });
});

// POST /api/predictions/:id/report -> PDF prediction report
exports.report = asyncHandler(async (req, res) => {
  const p = await loadPrediction(req);
  const review = await DoctorReview.findOne({ prediction: p._id }).sort('-createdAt').populate('doctor', 'fullName');
  const url = await makePdf('reports', (doc) => {
    header(doc, 'Skin Analysis Report');
    doc.fontSize(11).fillColor('#000');
    doc.text(`Patient: ${p.patient.fullName}`).text(`Date: ${p.createdAt.toISOString().slice(0, 10)}`).text(`Model: ${p.modelVersion || '-'}${p.demoModel ? ' (DEMO)' : ''}`).moveDown();
    const y = doc.y;
    const img = (f, x) => { try { doc.image(path.join('.', f), x, y, { fit: [230, 200] }); } catch { /* image missing */ } };
    img(p.imageUrl, 50); if (p.gradcamUrl) img(p.gradcamUrl, 300);
    doc.y = y + 210; doc.x = 50;
    doc.fontSize(10).fillColor('#666').text('Original image                                                      Grad-CAM attention heatmap').moveDown();
    doc.fontSize(13).fillColor('#0d6e6e').text('AI Prediction').fontSize(11).fillColor('#000');
    doc.text(`Disease: ${p.predictedDisease}`).text(`Confidence: ${(p.confidence * 100).toFixed(1)}%`).text(`Risk level: ${p.riskLevel}`);
    if (p.isUnknown) doc.fillColor('#b00020').text('Unknown case. Doctor review required.').fillColor('#000');
    if (p.xaiExplanation) doc.moveDown().fontSize(13).fillColor('#0d6e6e').text('Explanation (XAI)').fontSize(11).fillColor('#000').text(p.xaiExplanation);
    doc.moveDown().fontSize(13).fillColor('#0d6e6e').text('Reported symptoms').fontSize(11).fillColor('#000')
      .text(`Symptoms: ${p.symptoms || '-'}  |  Duration: ${p.duration || '-'}  |  Location: ${p.bodyLocation || '-'}  |  Pain: ${p.painLevel ?? '-'}/10  |  Itching: ${p.itching ? 'yes' : 'no'}`);
    if (review) doc.moveDown().fontSize(13).fillColor('#0d6e6e').text('Doctor decision (final)').fontSize(11).fillColor('#000')
      .text(`Dr. ${review.doctor?.fullName}: ${review.action}${review.finalDiagnosis ? ' - ' + review.finalDiagnosis : ''}`).text(review.notes || '');
    doc.moveDown().fontSize(9).fillColor('#777').text(DISCLAIMER);
  });
  await Report.create({ type: 'prediction', generatedBy: req.user._id, patient: p.patient._id, title: `Prediction report ${p._id}`, fileUrl: url });
  await logAudit(req, 'Report generated', null, { prediction: p._id });
  res.json({ success: true, url });
});
