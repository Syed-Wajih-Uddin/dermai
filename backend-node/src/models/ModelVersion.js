const mongoose = require('mongoose');
module.exports = mongoose.model('ModelVersion', new mongoose.Schema({
  version: { type: String, required: true, unique: true },
  modelPath: String, classes: [String],
  metrics: { accuracy: Number, precision: Number, recall: Number, f1: Number },
  isActive: { type: Boolean, default: false },
  trainedAt: Date,
}, { timestamps: true, collection: 'model_versions' }));
