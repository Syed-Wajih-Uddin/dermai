const mongoose = require('mongoose');
const { Schema } = mongoose;
module.exports = mongoose.model('DoctorReview', new Schema({
  prediction: { type: Schema.Types.ObjectId, ref: 'Prediction', required: true },
  doctor: { type: Schema.Types.ObjectId, ref: 'User', required: true },
  patient: { type: Schema.Types.ObjectId, ref: 'User', required: true },
  action: { type: String, enum: ['confirmed', 'modified', 'rejected', 'request_image', 'lab_test'], required: true },
  finalDiagnosis: String, notes: String, labTest: String, followUpDate: Date, reminderSent: { type: Boolean, default: false },
}, { timestamps: true, collection: 'doctor_reviews' }));
