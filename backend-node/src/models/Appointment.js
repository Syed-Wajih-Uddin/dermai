const mongoose = require('mongoose');
const { Schema } = mongoose;
module.exports = mongoose.model('Appointment', new Schema({
  patient: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },
  doctor: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },
  slot: { type: Schema.Types.ObjectId, ref: 'AvailabilitySlot' },
  date: { type: Date, required: true },
  reason: String,
  prediction: { type: Schema.Types.ObjectId, ref: 'Prediction' },
  status: { type: String, enum: ['pending', 'accepted', 'rejected', 'completed', 'cancelled', 'rescheduled'], default: 'pending' },
}, { timestamps: true }));
