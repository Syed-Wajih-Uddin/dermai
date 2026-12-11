const User = require('../models/User');
const Doctor = require('../models/Doctor');
const AuditLog = require('../models/AuditLog');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const { logAudit } = require('../middleware/audit');

// GET /api/admin/doctors/pending
exports.pendingDoctors = asyncHandler(async (req, res) => {
  const users = await User.find({ role: 'doctor', approvalStatus: 'pending' }).sort('-createdAt');
  const profiles = await Doctor.find({ user: { $in: users.map((u) => u._id) } });
  const data = users.map((u) => ({ user: u, profile: profiles.find((p) => p.user.equals(u._id)) }));
  res.json({ success: true, data });
});

// PATCH /api/admin/doctors/:id/approval   body: { status: 'approved' | 'rejected' }
exports.setDoctorApproval = asyncHandler(async (req, res) => {
  const { status } = req.body;
  if (!['approved', 'rejected'].includes(status)) throw new ApiError(400, "status must be 'approved' or 'rejected'");
  const doctor = await User.findOne({ _id: req.params.id, role: 'doctor' });
  if (!doctor) throw new ApiError(404, 'Doctor not found');
  const previous = doctor.approvalStatus;
  doctor.approvalStatus = status;
  await doctor.save();
  await logAudit(req, `Doctor ${status}`, { approvalStatus: previous }, { approvalStatus: status, doctorId: doctor._id });
  res.json({ success: true, message: `Doctor ${status}` });
});

// GET /api/admin/users?role=&search=&page=&limit=
exports.listUsers = asyncHandler(async (req, res) => {
  const page = Math.max(+req.query.page || 1, 1), limit = Math.min(+req.query.limit || 10, 100);
  const filter = {};
  if (['patient', 'doctor', 'admin'].includes(req.query.role)) filter.role = req.query.role;
  if (['pending', 'approved', 'rejected'].includes(req.query.approvalStatus)) filter.approvalStatus = req.query.approvalStatus;
  if (req.query.search) {
    const rx = new RegExp(String(req.query.search).replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i');
    filter.$or = [{ fullName: rx }, { email: rx }];
  }
  const [data, total] = await Promise.all([
    User.find(filter).sort('-createdAt').skip((page - 1) * limit).limit(limit),
    User.countDocuments(filter),
  ]);
  res.json({ success: true, data, page, pages: Math.ceil(total / limit), total });
});

// PATCH /api/admin/users/:id/active   body: { isActive: true|false }
exports.setActive = asyncHandler(async (req, res) => {
  if (req.params.id === String(req.user._id)) throw new ApiError(400, 'You cannot deactivate yourself');
  const user = await User.findById(req.params.id);
  if (!user) throw new ApiError(404, 'User not found');
  user.isActive = !!req.body.isActive;
  await user.save();
  await logAudit(req, req.body.isActive ? 'User activated' : 'User deactivated', null, { userId: user._id });
  res.json({ success: true, data: user });
});

// DELETE /api/admin/users/:id
exports.deleteUser = asyncHandler(async (req, res) => {
  if (req.params.id === String(req.user._id)) throw new ApiError(400, 'You cannot delete yourself');
  const user = await User.findByIdAndDelete(req.params.id);
  if (!user) throw new ApiError(404, 'User not found');
  if (user.role === 'doctor') await Doctor.deleteOne({ user: user._id });
  await logAudit(req, 'Admin deleted user', { email: user.email, role: user.role }, null);
  res.json({ success: true, message: 'User deleted' });
});

// GET /api/admin/audit-logs
exports.auditLogs = asyncHandler(async (req, res) => {
  const page = Math.max(+req.query.page || 1, 1), limit = Math.min(+req.query.limit || 20, 100);
  const [data, total] = await Promise.all([
    AuditLog.find().sort('-createdAt').skip((page - 1) * limit).limit(limit).populate('userId', 'fullName email'),
    AuditLog.countDocuments(),
  ]);
  res.json({ success: true, data, page, pages: Math.ceil(total / limit), total });
});

// ---------- model management, retraining, AI summaries ----------
const ModelVersion = require('../models/ModelVersion');
const ai = require('../services/ai');
const paginate = require('../utils/paginate');
const { adminStats } = require('./dashboard.controller');

exports.models = asyncHandler(async (req, res) => res.json(await paginate(ModelVersion, {}, req)));
exports.retrain = asyncHandler(async (req, res) => {
  let out;
  try { out = await ai.retrain(); } catch (e) { throw new ApiError(502, e.response?.data?.detail || 'AI service unavailable'); }
  await logAudit(req, 'Model retraining started');
  res.json({ success: true, ...out });
});
exports.retrainStatus = asyncHandler(async (req, res) => {
  try { res.json({ success: true, ...(await ai.retrainStatus()) }); } catch { throw new ApiError(502, 'AI service unavailable'); }
});
exports.activateModel = asyncHandler(async (req, res) => {
  const mv = await ModelVersion.findById(req.params.id);
  if (!mv) throw new ApiError(404, 'Model version not found');
  try { await ai.reload(mv.modelPath); } catch { throw new ApiError(502, 'AI service could not load this model'); }
  await ModelVersion.updateMany({}, { isActive: false });
  mv.isActive = true; await mv.save();
  await logAudit(req, 'Model version deployed', null, { version: mv.version });
  res.json({ success: true, data: mv });
});
exports.analyticsSummary = asyncHandler(async (req, res) => {
  const stats = await adminStats();
  try { res.json({ success: true, text: (await ai.qwen('admin-summary', { stats })).text }); }
  catch { throw new ApiError(503, 'Qwen assistant is not available right now'); }
});
