const mongoose = require('mongoose');
// Extra profile data for users with role = doctor (collection: doctors)
module.exports = mongoose.model('Doctor', new mongoose.Schema({
  user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, unique: true },
  licenseNumber: { type: String, required: true, unique: true },
  qualification: { type: String, required: true },
  experienceYears: { type: Number, required: true, min: 0 },
  specialization: { type: String, required: true },
  bio: String,
  consultationFee: Number,
  rating: { type: Number, default: 0 },
}, { timestamps: true }));
