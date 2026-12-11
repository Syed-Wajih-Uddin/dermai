const Prescription = require('../models/Prescription');
const Prediction = require('../models/Prediction');
const Report = require('../models/Report');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const paginate = require('../utils/paginate');
const { notify } = require('../services/notify');
const { makePdf, header, DISCLAIMER } = require('../services/pdf');
const { logAudit } = require('../middleware/audit');

exports.create = asyncHandler(async (req, res) => {
  const p = await Prediction.findById(req.body.predictionId).populate('patient', 'fullName gender dateOfBirth');
  if (!p) throw new ApiError(404, 'Prediction not found');
  const rx = new Prescription({ doctor: req.user._id, patient: p.patient._id, prediction: p._id, medicines: req.body.medicines, followUpDate: req.body.followUpDate || undefined, notes: req.body.notes });
  rx.pdfUrl = await makePdf('prescriptions', (doc) => {
    header(doc, 'Prescription');
    doc.fontSize(11).fillColor('#000').text(`Doctor: Dr. ${req.user.fullName}`).text(`Patient: ${p.patient.fullName}`).text(`Date: ${new Date().toISOString().slice(0, 10)}`)
      .text(`Diagnosis: ${p.finalDiagnosis || p.predictedDisease}`).moveDown();
    doc.fontSize(13).fillColor('#0d6e6e').text('Medicines').moveDown(0.5).fontSize(11).fillColor('#000');
    rx.medicines.forEach((m, i) => {
      doc.font('Helvetica-Bold').text(`${i + 1}. ${m.name}`).font('Helvetica')
        .text(`   Dosage: ${m.dosage}   Frequency: ${m.frequency}   Duration: ${m.duration}`);
      if (m.instructions) doc.text(`   Instructions: ${m.instructions}`);
      doc.moveDown(0.5);
    });
    if (rx.notes) doc.moveDown().text(`Notes: ${rx.notes}`);
    if (rx.followUpDate) doc.moveDown().text(`Follow-up date: ${rx.followUpDate.toISOString().slice(0, 10)}`);
    doc.moveDown(2).fontSize(9).fillColor('#777').text(DISCLAIMER);
  });
  await rx.save();
  await notify(p.patient._id, 'Prescription uploaded', `Dr. ${req.user.fullName} issued a prescription.`, 'prescription', `/prediction/${p._id}`);
  await logAudit(req, 'Prescription created', null, { id: rx._id, patient: p.patient._id });
  res.status(201).json({ success: true, data: rx });
});

exports.list = asyncHandler(async (req, res) => {
  const filter = {};
  if (req.user.role === 'patient') filter.patient = req.user._id;
  if (req.user.role === 'doctor') filter.doctor = req.user._id;
  res.json(await paginate(Prescription, filter, req, { populate: [{ path: 'doctor', select: 'fullName' }, { path: 'patient', select: 'fullName' }] }));
});

exports.listReports = asyncHandler(async (req, res) => {
  const filter = req.user.role === 'admin' ? {} : { $or: [{ patient: req.user._id }, { generatedBy: req.user._id }] };
  res.json(await paginate(Report, filter, req));
});
