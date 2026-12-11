const mongoose = require('mongoose');
const { Schema } = mongoose;
module.exports = mongoose.model('AvailabilitySlot', new Schema({
  doctor: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },
  date: { type: Date, required: true },
  startTime: { type: String, required: true },
  endTime: { type: String, required: true },
  isBooked: { type: Boolean, default: false },
}, { timestamps: true, collection: 'availability_slots' }));
