const Report = require('../models/Report');
const asyncHandler = require('../utils/asyncHandler');
const { notifyRole } = require('../services/notify');
const { logAudit } = require('../middleware/audit');

// POST /api/support/report  - any user can report a problem or another user; admins are notified in real time
exports.report = asyncHandler(async (req, res) => {
  const { subject, message, targetUserId } = req.body;
  const r = await Report.create({ type: 'user_report', generatedBy: req.user._id, title: subject, data: { message, targetUserId, reporterRole: req.user.role } });
  await notifyRole('admin', 'User report', `${req.user.fullName} (${req.user.role}): ${subject}`, 'report', '/admin/records');
  await logAudit(req, 'User report submitted', null, { id: r._id, subject });
  res.status(201).json({ success: true, data: r });
});
