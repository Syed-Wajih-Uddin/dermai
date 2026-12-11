const User = require('../models/User');
const ChatRoom = require('../models/ChatRoom');
const ChatMessage = require('../models/ChatMessage');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const esc = require('../utils/regex');
const { notify } = require('../services/notify');

// Allowed pairs: patient<->doctor, doctor<->admin, patient<->admin (support)
const PAIRS = ['doctor-patient', 'admin-doctor', 'admin-patient'];
const CONTACT_ROLES = { patient: ['doctor', 'admin'], doctor: ['patient', 'admin'], admin: ['doctor', 'patient'] };
const SAFE = 'fullName role profilePicture isOnline lastSeen';

exports.contacts = asyncHandler(async (req, res) => {
  const filter = { role: { $in: CONTACT_ROLES[req.user.role] }, isActive: true, approvalStatus: 'approved', _id: { $ne: req.user._id } };
  if (req.query.search) filter.fullName = esc(req.query.search);
  res.json({ success: true, data: await User.find(filter).select(SAFE).limit(30) });
});

exports.openRoom = asyncHandler(async (req, res) => {
  const other = await User.findById(req.body.userId);
  if (!other || !PAIRS.includes([req.user.role, other.role].sort().join('-'))) throw new ApiError(403, 'You cannot chat with this user');
  let room = await ChatRoom.findOne({ participants: { $all: [req.user._id, other._id], $size: 2 } });
  if (!room) {
    room = await ChatRoom.create({ participants: [req.user._id, other._id] });
    if (req.user.role === 'patient' && other.role === 'doctor') {
      await notify(other._id, 'New patient request', `${req.user.fullName} wants to contact you`, 'patient_request', '/chat');
    }
  }
  res.json({ success: true, data: await room.populate('participants', SAFE) });
});

exports.rooms = asyncHandler(async (req, res) => {
  const rooms = await ChatRoom.find({ participants: req.user._id }).sort('-lastMessageAt -createdAt').populate('participants', SAFE);
  const data = await Promise.all(rooms.map(async (r) => ({
    ...r.toObject(),
    unread: await ChatMessage.countDocuments({ room: r._id, sender: { $ne: req.user._id }, readBy: { $ne: req.user._id } }),
  })));
  res.json({ success: true, data });
});

exports.messages = asyncHandler(async (req, res) => {
  const room = await ChatRoom.findOne({ _id: req.params.id, participants: req.user._id });
  if (!room) throw new ApiError(404, 'Room not found');
  const filter = { room: room._id };
  if (req.query.search) filter.text = esc(req.query.search);
  const msgs = await ChatMessage.find(filter).sort('-createdAt').limit(200);
  res.json({ success: true, data: msgs.reverse() });
});

exports.upload = asyncHandler(async (req, res) => {
  if (!req.file) throw new ApiError(400, 'File required');
  const kind = req.file.originalname.toLowerCase().endsWith('.pdf') ? 'pdf' : 'image';
  res.json({ success: true, url: `/uploads/${req.file.filename}`, kind, name: req.file.originalname });
});
