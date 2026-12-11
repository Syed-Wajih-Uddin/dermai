const mongoose = require('mongoose');
const { Schema } = mongoose;
module.exports = mongoose.model('Prescription', new Schema({
  doctor: { type: Schema.Types.ObjectId, ref: 'User', required: true },
  patient: { type: Schema.Types.ObjectId, ref: 'User', required: true },
  review: { type: Schema.Types.ObjectId, ref: 'DoctorReview' },
  prediction: { type: Schema.Types.ObjectId, ref: 'Prediction' }, notes: String,
  medicines: [{ name: String, dosage: String, frequency: String, duration: String, instructions: String }],
  followUpDate: Date, pdfUrl: String,
}, { timestamps: true }));
