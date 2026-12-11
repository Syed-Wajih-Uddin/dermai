const Notification = require('../models/Notification');
const asyncHandler = require('../utils/asyncHandler');
const paginate = require('../utils/paginate');

exports.list = asyncHandler(async (req, res) => res.json(await paginate(Notification, { user: req.user._id }, req)));
exports.unreadCount = asyncHandler(async (req, res) => res.json({ success: true, count: await Notification.countDocuments({ user: req.user._id, isRead: false }) }));
exports.markRead = asyncHandler(async (req, res) => { await Notification.updateOne({ _id: req.params.id, user: req.user._id }, { isRead: true }); res.json({ success: true }); });
exports.markAll = asyncHandler(async (req, res) => { await Notification.updateMany({ user: req.user._id, isRead: false }, { isRead: true }); res.json({ success: true }); });
