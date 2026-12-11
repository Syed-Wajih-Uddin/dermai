const User = require('../models/User');
const Doctor = require('../models/Doctor');
const asyncHandler = require('../utils/asyncHandler');
const paginate = require('../utils/paginate');
const esc = require('../utils/regex');
const { logAudit } = require('../middleware/audit');
const { publicUser } = require('./auth.controller');

exports.update = asyncHandler(async (req, res) => {
  const allowed = ['fullName', 'phone', 'gender', 'dateOfBirth'];
  if (req.user.role === 'patient') allowed.push('medicalHistory', 'allergies');
  const prev = {}, next = {};
  allowed.forEach((k) => { if (req.body[k] !== undefined) { prev[k] = req.user[k]; req.user[k] = req.body[k]; next[k] = req.body[k]; } });
  await req.user.save();
  await logAudit(req, 'Profile updated', prev, next);
  res.json({ success: true, user: publicUser(req.user) });
});

exports.picture = asyncHandler(async (req, res) => {
  if (!req.file) return res.status(400).json({ success: false, message: 'Image required' });
  const prev = req.user.profilePicture;
  req.user.profilePicture = `/uploads/${req.file.filename}`;
  await req.user.save();
  await logAudit(req, 'Profile picture changed', { profilePicture: prev }, { profilePicture: req.user.profilePicture });
  res.json({ success: true, user: publicUser(req.user) });
});

// PUT /api/profile/doctor  - doctors edit the public bio and fee shown to patients
exports.doctorProfile = asyncHandler(async (req, res) => {
  const doc = await Doctor.findOne({ user: req.user._id });
  if (!doc) return res.status(404).json({ success: false, message: 'Doctor profile not found' });
  const prev = { bio: doc.bio, consultationFee: doc.consultationFee };
  if (req.body.bio !== undefined) doc.bio = req.body.bio;
  if (req.body.consultationFee !== undefined) doc.consultationFee = req.body.consultationFee;
  await doc.save();
  await logAudit(req, 'Doctor profile updated', prev, { bio: doc.bio, consultationFee: doc.consultationFee });
  res.json({ success: true, doctorProfile: doc });
});

// GET /api/doctors?search=&specialization=
exports.listDoctors = asyncHandler(async (req, res) => {
  const filter = { role: 'doctor', approvalStatus: 'approved', isActive: true };
  if (req.query.search) filter.fullName = esc(req.query.search);
  if (req.query.specialization) {
    const ds = await Doctor.find({ specialization: esc(req.query.specialization) });
    filter._id = { $in: ds.map((d) => d.user) };
  }
  const result = await paginate(User, filter, req, { sort: 'fullName' });
  const profiles = await Doctor.find({ user: { $in: result.data.map((u) => u._id) } });
  result.data = result.data.map((u) => ({ ...u.toObject(), profile: profiles.find((p) => p.user.equals(u._id)) || null }));
  res.json(result);
});
