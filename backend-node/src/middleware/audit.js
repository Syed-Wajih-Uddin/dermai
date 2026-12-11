const AuditLog = require('../models/AuditLog');

// Call from any controller: await logAudit(req, 'Appointment updated', oldObj, newObj)
async function logAudit(req, action, previousValue = null, newValue = null, userOverride = null) {
  try {
    const u = userOverride || req.user;
    await AuditLog.create({
      userId: u?._id, role: u?.role || 'anonymous', action,
      ip: req.ip, browser: req.headers['user-agent'], previousValue, newValue,
    });
  } catch (e) { console.error('Audit failed:', e.message); }
}
module.exports = { logAudit };
