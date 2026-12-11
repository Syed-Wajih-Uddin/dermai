const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const ExcelJS = require('exceljs');
const Prediction = require('../models/Prediction');
const Appointment = require('../models/Appointment');
const Prescription = require('../models/Prescription');
const User = require('../models/User');
const AuditLog = require('../models/AuditLog');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const { makePdf, header } = require('../services/pdf');
const { adminStats } = require('./dashboard.controller');
const { logAudit } = require('../middleware/audit');

const d = (x) => (x ? new Date(x).toISOString().slice(0, 10) : '');
const scope = (u, field) => (u.role === 'admin' ? {} : { [field]: u._id });
const SOURCES = {
  predictions: { roles: ['patient', 'doctor', 'admin'], model: Prediction, populate: 'patient', filter: (u) => (u.role === 'patient' ? { patient: u._id } : {}),
    cols: { Date: (r) => d(r.createdAt), Patient: (r) => r.patient?.fullName, 'AI Disease': (r) => r.predictedDisease, 'Confidence %': (r) => +(r.confidence * 100).toFixed(1), Risk: (r) => r.riskLevel, 'Review status': (r) => r.reviewStatus, 'Final diagnosis': (r) => r.finalDiagnosis } },
  appointments: { roles: ['patient', 'doctor', 'admin'], model: Appointment, populate: ['patient', 'doctor', 'slot'], filter: (u) => (u.role === 'patient' ? { patient: u._id } : u.role === 'doctor' ? { doctor: u._id } : {}),
    cols: { Date: (r) => d(r.date), Time: (r) => r.slot ? `${r.slot.startTime}-${r.slot.endTime}` : '', Patient: (r) => r.patient?.fullName, Doctor: (r) => r.doctor?.fullName, Status: (r) => r.status, Reason: (r) => r.reason } },
  prescriptions: { roles: ['patient', 'doctor', 'admin'], model: Prescription, populate: ['patient', 'doctor'], filter: (u) => (u.role === 'patient' ? { patient: u._id } : u.role === 'doctor' ? { doctor: u._id } : {}),
    cols: { Date: (r) => d(r.createdAt), Patient: (r) => r.patient?.fullName, Doctor: (r) => r.doctor?.fullName, Medicines: (r) => r.medicines.map((m) => `${m.name} ${m.dosage}`).join('; ') } },
  users: { roles: ['admin'], model: User, filter: () => ({}), cols: { Name: (r) => r.fullName, Email: (r) => r.email, Role: (r) => r.role, Approval: (r) => r.approvalStatus, Active: (r) => r.isActive, Joined: (r) => d(r.createdAt) } },
  audit: { roles: ['admin'], model: AuditLog, populate: 'userId', filter: () => ({}), cols: { Time: (r) => new Date(r.createdAt).toISOString(), User: (r) => r.userId?.email, Role: (r) => r.role, Action: (r) => r.action, IP: (r) => r.ip, Browser: (r) => r.browser } },
};

// GET /api/export/:source?format=csv|xlsx|pdf   -> { url }
exports.run = asyncHandler(async (req, res) => {
  const { source } = req.params; const format = ['csv', 'xlsx', 'pdf'].includes(req.query.format) ? req.query.format : 'csv';
  let title, headers, rows;
  if (source === 'analytics') {
    if (req.user.role !== 'admin') throw new ApiError(403, 'Admins only');
    const s = await adminStats(); title = 'Analytics report'; headers = ['Metric', 'Value'];
    rows = [...Object.entries(s.totals), ['aiAccuracy %', s.aiAccuracy ?? 'n/a'], ...s.diseaseDistribution.map((x) => [`Disease: ${x.label}`, x.count]), ...s.monthlyPredictions.map((x) => [`Predictions ${x.label}`, x.count]), ...s.userGrowth.map((x) => [`New users ${x.label}`, x.count])];
  } else {
    const src = SOURCES[source];
    if (!src) throw new ApiError(404, 'Unknown export source');
    if (!src.roles.includes(req.user.role)) throw new ApiError(403, 'Not allowed');
    const docs = await src.model.find(src.filter(req.user)).sort('-createdAt').limit(5000).populate(src.populate || '');
    title = `${source} export`; headers = Object.keys(src.cols); rows = docs.map((r) => headers.map((h) => src.cols[h](r) ?? ''));
  }
  let url;
  if (format === 'pdf') {
    url = await makePdf('exports', (doc) => {
      header(doc, title); doc.fontSize(8);
      const w = 495 / headers.length;
      const line = (cells, bold) => { const y = doc.y; if (y > 760) { doc.addPage(); } const y2 = doc.y; cells.forEach((c, i) => doc.font(bold ? 'Helvetica-Bold' : 'Helvetica').text(String(c).slice(0, 40), 50 + i * w, y2, { width: w - 4, height: 12, ellipsis: true })); doc.y = y2 + 14; doc.x = 50; };
      line(headers, true); rows.slice(0, 1000).forEach((r) => line(r, false));
    });
  } else {
    fs.mkdirSync('uploads/exports', { recursive: true });
    const name = `${crypto.randomBytes(16).toString('hex')}.${format}`; const file = path.join('uploads/exports', name);
    if (format === 'csv') {
      const esc = (v) => `"${String(v ?? '').replace(/"/g, '""')}"`;
      fs.writeFileSync(file, '\uFEFF' + [headers, ...rows].map((r) => r.map(esc).join(',')).join('\n'));
    } else {
      const wb = new ExcelJS.Workbook(); const ws = wb.addWorksheet(title.slice(0, 30));
      ws.addRow(headers).font = { bold: true }; rows.forEach((r) => ws.addRow(r)); ws.columns.forEach((c) => { c.width = 22; });
      await wb.xlsx.writeFile(file);
    }
    url = `/uploads/exports/${name}`;
  }
  await logAudit(req, `Exported ${source} (${format})`);
  res.json({ success: true, url });
});
