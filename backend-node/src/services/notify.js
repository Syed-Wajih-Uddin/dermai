const Notification = require('../models/Notification');
const User = require('../models/User');
const ioHolder = require('../socket/io');

// Save a notification and push it in real time to the user's socket room
async function notify(userId, title, message, type = 'info', link = null) {
  const n = await Notification.create({ user: userId, title, message, type, link });
  const io = ioHolder.get();
  if (io) io.to(`user:${userId}`).emit('notification', n);
  return n;
}
async function notifyRole(role, title, message, type, link) {
  const users = await User.find({ role, isActive: true, approvalStatus: 'approved' }).select('_id');
  await Promise.all(users.map((u) => notify(u._id, title, message, type, link)));
}
module.exports = { notify, notifyRole };
