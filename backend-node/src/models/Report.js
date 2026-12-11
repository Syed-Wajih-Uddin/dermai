const mongoose = require('mongoose');
const { Schema } = mongoose;
module.exports = mongoose.model('Report', new Schema({
  type: { type: String, enum: ['prediction', 'medical', 'prescription', 'analytics', 'user_report'] },
  generatedBy: { type: Schema.Types.ObjectId, ref: 'User' },
  patient: { type: Schema.Types.ObjectId, ref: 'User' },
  title: String, fileUrl: String, data: Schema.Types.Mixed,
}, { timestamps: true }));
