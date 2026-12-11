const mongoose = require('mongoose');
// Knowledge base. Adding a new disease = adding a document here (no code change)
module.exports = mongoose.model('DiseaseInfo', new mongoose.Schema({
  name: { type: String, required: true, unique: true },
  modelClassCode: String,            // e.g. "mel" - links to the ML class
  description: String, symptoms: [String], causes: [String],
  riskLevel: { type: String, enum: ['low', 'medium', 'high'] },
  treatmentInfo: String, careAdvice: [String],
  faqs: [{ question: String, answer: String }],
  images: [String],
}, { timestamps: true, collection: 'disease_database' }));
