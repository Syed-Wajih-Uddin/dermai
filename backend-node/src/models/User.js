const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');

const userSchema = new mongoose.Schema({
  fullName: { type: String, required: true, trim: true },
  email: { type: String, required: true, unique: true, lowercase: true, trim: true },
  phone: { type: String, required: true },
  password: { type: String, required: true, minlength: 8, select: false },
  gender: { type: String, enum: ['male', 'female', 'other'], required: true },
  dateOfBirth: { type: Date, required: true },
  profilePicture: { type: String, default: null },
  role: { type: String, enum: ['patient', 'doctor', 'admin'], default: 'patient', index: true },
  // Doctors must be approved by an admin before they can log in
  approvalStatus: { type: String, enum: ['approved', 'pending', 'rejected'], default: 'approved' },
  isActive: { type: Boolean, default: true },
  isOnline: { type: Boolean, default: false },
  lastSeen: Date,
  // Patient extras
  medicalHistory: [String],
  allergies: [String],
  // Security
  refreshTokenHash: { type: String, select: false },
  resetTokenHash: { type: String, select: false },
  resetTokenExpires: { type: Date, select: false },
}, { timestamps: true });

userSchema.pre('save', async function (next) {
  if (!this.isModified('password')) return next();
  this.password = await bcrypt.hash(this.password, 12);
  next();
});
userSchema.methods.comparePassword = function (plain) { return bcrypt.compare(plain, this.password); };

module.exports = mongoose.model('User', userSchema);
