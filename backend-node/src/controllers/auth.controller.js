const crypto = require('crypto');
const jwt = require('jsonwebtoken');
const User = require('../models/User');
const Doctor = require('../models/Doctor');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const { signAccess, signRefresh } = require('../utils/jwt');
const { logAudit } = require('../middleware/audit');
const { notifyRole } = require('../services/notify');

const sha256 = (s) => crypto.createHash('sha256').update(s).digest('hex');

const issueTokens = async (user) => {
  const accessToken = signAccess(user);
  const refreshToken = signRefresh(user);
  user.refreshTokenHash = sha256(refreshToken);
  await user.save();
  return { accessToken, refreshToken };
};
const publicUser = (u) => ({
  id: u._id, fullName: u.fullName, email: u.email, phone: u.phone, gender: u.gender,
  dateOfBirth: u.dateOfBirth, medicalHistory: u.medicalHistory, allergies: u.allergies, profilePicture: u.profilePicture, role: u.role, approvalStatus: u.approvalStatus,
});

// POST /api/auth/register  (multipart/form-data, optional field "profilePicture")
exports.register = asyncHandler(async (req, res) => {
  const { licenseNumber, qualification, experienceYears, specialization, ...base } = req.body;
  const isDoctor = base.role === 'doctor';

  const user = await User.create({
    ...base,
    profilePicture: req.file ? `/uploads/${req.file.filename}` : null,
    approvalStatus: isDoctor ? 'pending' : 'approved',
  });
  if (isDoctor) {
    try { await Doctor.create({ user: user._id, licenseNumber, qualification, experienceYears, specialization }); }
    catch (e) { await User.findByIdAndDelete(user._id); throw e; }
  }
  await logAudit(req, `${base.role} registered`, null, { email: user.email }, user);

  if (isDoctor) {
    await notifyRole('admin', 'Doctor registration request', `${user.fullName} (${specialization}) is awaiting approval`, 'approval', '/admin/approvals');
    return res.status(201).json({ success: true, message: 'Registration received. An admin must approve your account before you can log in.', user: publicUser(user) });
  }
  const tokens = await issueTokens(user);
  res.status(201).json({ success: true, user: publicUser(user), ...tokens });
});

// POST /api/auth/login
exports.login = asyncHandler(async (req, res) => {
  const { email, password } = req.body;
  const user = await User.findOne({ email }).select('+password +refreshTokenHash');
  if (!user || !(await user.comparePassword(password))) {
    await logAudit(req, 'Failed login', null, { email }, { role: 'anonymous' });
    throw new ApiError(401, 'Invalid email or password');
  }
  if (!user.isActive) throw new ApiError(403, 'Account is deactivated');
  if (user.approvalStatus === 'pending') throw new ApiError(403, 'Your doctor account is awaiting admin approval');
  if (user.approvalStatus === 'rejected') throw new ApiError(403, 'Your doctor registration was rejected');

  const tokens = await issueTokens(user);
  await logAudit(req, 'Login', null, null, user);
  res.json({ success: true, user: publicUser(user), ...tokens });
});

// POST /api/auth/refresh
exports.refresh = asyncHandler(async (req, res) => {
  let payload;
  try { payload = jwt.verify(req.body.refreshToken, process.env.JWT_REFRESH_SECRET); }
  catch { throw new ApiError(401, 'Invalid refresh token'); }
  const user = await User.findById(payload.id).select('+refreshTokenHash');
  if (!user || user.refreshTokenHash !== sha256(req.body.refreshToken)) throw new ApiError(401, 'Refresh token revoked');
  res.json({ success: true, ...(await issueTokens(user)) });
});

// POST /api/auth/logout
exports.logout = asyncHandler(async (req, res) => {
  await User.updateOne({ _id: req.user._id }, { refreshTokenHash: null, isOnline: false, lastSeen: new Date() });
  await logAudit(req, 'Logout');
  res.json({ success: true, message: 'Logged out' });
});

// POST /api/auth/forgot-password
// Phase 1: token is returned in the response when NODE_ENV=development (email sending comes later)
exports.forgotPassword = asyncHandler(async (req, res) => {
  const user = await User.findOne({ email: req.body.email });
  const response = { success: true, message: 'If that email exists, a reset link has been sent.' };
  if (user) {
    const token = crypto.randomBytes(32).toString('hex');
    user.resetTokenHash = sha256(token);
    user.resetTokenExpires = Date.now() + 15 * 60 * 1000;
    await user.save();
    await logAudit(req, 'Password reset requested', null, null, user);
    if (process.env.NODE_ENV === 'development') response.devResetToken = token;
  }
  res.json(response); // same response whether or not the email exists
});

// POST /api/auth/reset-password
exports.resetPassword = asyncHandler(async (req, res) => {
  const user = await User.findOne({ resetTokenHash: sha256(req.body.token), resetTokenExpires: { $gt: Date.now() } })
    .select('+resetTokenHash +resetTokenExpires +refreshTokenHash');
  if (!user) throw new ApiError(400, 'Reset token is invalid or expired');
  user.password = req.body.password;
  user.resetTokenHash = undefined; user.resetTokenExpires = undefined; user.refreshTokenHash = undefined;
  await user.save();
  await logAudit(req, 'Password reset completed', null, null, user);
  res.json({ success: true, message: 'Password updated. Please log in.' });
});

// GET /api/auth/me
exports.me = asyncHandler(async (req, res) => {
  const doctor = req.user.role === 'doctor' ? await Doctor.findOne({ user: req.user._id }) : null;
  res.json({ success: true, user: publicUser(req.user), doctorProfile: doctor });
});

// PUT /api/auth/change-password
exports.changePassword = asyncHandler(async (req, res) => {
  const user = await User.findById(req.user._id).select('+password');
  if (!(await user.comparePassword(req.body.currentPassword))) throw new ApiError(400, 'Current password is wrong');
  user.password = req.body.newPassword;
  await user.save();
  await logAudit(req, 'Password changed');
  res.json({ success: true, message: 'Password changed' });
});

exports.publicUser = publicUser;
