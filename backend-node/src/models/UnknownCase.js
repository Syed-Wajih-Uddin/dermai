const mongoose = require('mongoose');
const { Schema } = mongoose;
module.exports = mongoose.model('UnknownCase', new Schema({
  prediction: { type: Schema.Types.ObjectId, ref: 'Prediction', required: true },
  imageUrl: String, symptoms: String, aiOutput: Schema.Types.Mixed,
  doctorComments: String,
  proposedDisease: { name: String, description: String, referenceImages: [String], notes: String },
  status: { type: String, enum: ['pending', 'approved', 'rejected', 'modified'], default: 'pending' },
  addedToDataset: { type: Boolean, default: false }, usedInModel: String,
}, { timestamps: true, collection: 'unknown_cases' }));
