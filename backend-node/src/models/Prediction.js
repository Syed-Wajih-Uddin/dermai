const mongoose = require('mongoose');
const { Schema } = mongoose;
module.exports = mongoose.model('Prediction', new Schema({
  patient: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },
  imageUrl: { type: String, required: true },
  symptoms: String, duration: String, bodyLocation: String,
  painLevel: { type: Number, min: 0, max: 10 }, itching: Boolean, previousHistory: String,
  predictedDisease: String, malignantProbability: Number, highRiskAlert: { type: Boolean, default: false }, predictedCode: String, finalDiagnosis: String, usedInModel: String, demoModel: Boolean,
  confidence: Number,
  topPredictions: [{ disease: String, confidence: Number }],
  riskLevel: { type: String, enum: ['low', 'medium', 'high', 'unknown'] },
  isUnknown: { type: Boolean, default: false },
  gradcamUrl: String, xaiExplanation: String,
  qwenExplanation: String,
  modelVersion: String,
  reviewStatus: { type: String, enum: ['pending', 'reviewed'], default: 'pending' },
}, { timestamps: true }));
