const mongoose = require('mongoose');
const User = require('../models/User');
const Appointment = require('../models/Appointment');
const Prediction = require('../models/Prediction');
const DoctorReview = require('../models/DoctorReview');
const Notification = require('../models/Notification');
const Report = require('../models/Report');
const ChatRoom = require('../models/ChatRoom');
const ChatMessage = require('../models/ChatMessage');
const UnknownCase = require('../models/UnknownCase');
const AuditLog = require('../models/AuditLog');
const ModelVersion = require('../models/ModelVersion');
const asyncHandler = require('../utils/asyncHandler');
const ai = require('../services/ai');

const day0 = () => { const d = new Date(); return new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate())); };
const POP = [{ path: 'patient', select: 'fullName profilePicture' }, { path: 'doctor', select: 'fullName profilePicture' }, { path: 'slot' }];

async function unreadMessages(userId) {
  const rooms = await ChatRoom.find({ participants: userId }).select('_id');
  return ChatMessage.countDocuments({ room: { $in: rooms.map((r) => r._id) }, sender: { $ne: userId }, readBy: { $ne: userId } });
}

async function adminStats() {
  const since = new Date(); since.setMonth(since.getMonth() - 5); since.setDate(1);
  const monthly = async (Model) => { // counts per month (YYYY-MM) for the last 6 months
    const rows = await Model.find({ createdAt: { $gte: since } }).select('createdAt').lean();
    const buckets = {};
    rows.forEach((r) => { const k = r.createdAt.toISOString().slice(0, 7); buckets[k] = (buckets[k] || 0) + 1; });
    return Object.keys(buckets).sort().map((k) => ({ _id: k, count: buckets[k] }));
  };
  const [users, doctors, predictions, appointments, pendingDoctors, unknownPending, dist, monthlyPred, growth, activity, verdicts, active, aiHealth] = await Promise.all([
    User.countDocuments({ role: 'patient' }), User.countDocuments({ role: 'doctor', approvalStatus: 'approved' }), Prediction.countDocuments(), Appointment.countDocuments(),
    User.countDocuments({ role: 'doctor', approvalStatus: 'pending' }), UnknownCase.countDocuments({ status: 'pending' }),
    Prediction.aggregate([{ $group: { _id: '$predictedDisease', count: { $sum: 1 } } }, { $sort: { count: -1 } }]),
    monthly(Prediction), monthly(User),
    DoctorReview.aggregate([{ $group: { _id: '$doctor', count: { $sum: 1 } } }, { $sort: { count: -1 } }, { $limit: 6 }]),
    DoctorReview.aggregate([{ $match: { action: { $in: ['confirmed', 'modified', 'rejected'] } } }, { $group: { _id: '$action', count: { $sum: 1 } } }]),
    ModelVersion.findOne({ isActive: true }), ai.health(),
  ]);
  const docs = await User.find({ _id: { $in: activity.map((a) => a._id) } }).select('fullName');
  const nameOf = Object.fromEntries(docs.map((u) => [String(u._id), u.fullName]));
  const v = Object.fromEntries(verdicts.map((x) => [x._id, x.count]));
  const total = (v.confirmed || 0) + (v.modified || 0) + (v.rejected || 0);
  return {
    totals: { users, doctors, predictions, appointments, pendingDoctors, unknownPending },
    aiAccuracy: total ? Math.round(((v.confirmed || 0) / total) * 1000) / 10 : null, reviewedCases: total,
    diseaseDistribution: dist.map((d) => ({ label: d._id || 'Unknown', count: d.count })),
    monthlyPredictions: monthlyPred.map((m) => ({ label: m._id, count: m.count })),
    userGrowth: growth.map((m) => ({ label: m._id, count: m.count })),
    doctorActivity: activity.map((a) => ({ label: nameOf[String(a._id)] || 'Doctor', count: a.count })),
    system: { database: mongoose.connection.readyState === 1, aiService: !!aiHealth, aiModel: aiHealth?.model_version || null, aiDemoMode: !!aiHealth?.demo, qwen: !!aiHealth?.qwen, activeModel: active?.version || null },
  };
}
exports.adminStats = adminStats;

exports.get = asyncHandler(async (req, res) => {
  const id = req.user._id; const role = req.user.role;
  if (role === 'patient') {
    const [appointments, predictions, notifications, reports, unread, reportList] = await Promise.all([
      Appointment.find({ patient: id, status: { $in: ['pending', 'accepted', 'rescheduled'] }, date: { $gte: day0() } }).sort('date').limit(5).populate(POP),
      Prediction.find({ patient: id }).sort('-createdAt').limit(5),
      Notification.find({ user: id }).sort('-createdAt').limit(5), Report.countDocuments({ patient: id }), unreadMessages(id),
      Report.find({ patient: id, fileUrl: { $exists: true } }).sort('-createdAt').limit(4),
    ]);
    return res.json({ success: true, role, appointments, predictions, notifications, reportsCount: reports, reports: reportList, unreadMessages: unread });
  }
  if (role === 'doctor') {
    const t0 = day0(), t1 = new Date(t0.getTime() + 86400000);
    const [today, pendingCount, pending, patients, completed, unread, notifications] = await Promise.all([
      Appointment.find({ doctor: id, date: { $gte: t0, $lt: t1 }, status: { $in: ['pending', 'accepted', 'rescheduled'] } }).populate(POP),
      Prediction.countDocuments({ reviewStatus: 'pending' }),
      Prediction.find({ reviewStatus: 'pending' }).sort('-createdAt').limit(5).populate('patient', 'fullName profilePicture'),
      Appointment.distinct('patient', { doctor: id }),
      DoctorReview.countDocuments({ doctor: id, action: { $in: ['confirmed', 'modified', 'rejected'] } }),
      unreadMessages(id), Notification.find({ user: id }).sort('-createdAt').limit(5),
    ]);
    return res.json({ success: true, role, todayAppointments: today, pendingReviews: pendingCount, pendingList: pending, patients: patients.length, completedCases: completed, unreadMessages: unread, notifications });
  }
  const recentActivity = await AuditLog.find().sort('-createdAt').limit(8).populate('userId', 'fullName email');
  res.json({ success: true, role, ...(await adminStats()), recentActivity, unreadMessages: await unreadMessages(id) });
});
