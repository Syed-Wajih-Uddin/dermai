const UnknownCase = require('../models/UnknownCase');
const DiseaseInfo = require('../models/DiseaseInfo');
const Prediction = require('../models/Prediction');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const paginate = require('../utils/paginate');
const { notifyRole, notify } = require('../services/notify');
const { logAudit } = require('../middleware/audit');

const slug = (s) => s.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_|_$/g, '');

exports.list = asyncHandler(async (req, res) => {
  const filter = {};
  if (['pending', 'approved', 'rejected', 'modified'].includes(req.query.status)) filter.status = req.query.status;
  res.json(await paginate(UnknownCase, filter, req, { populate: { path: 'prediction', select: 'predictedDisease confidence riskLevel finalDiagnosis' } }));
});

// Doctor proposes a new disease for an unknown case
exports.contribute = asyncHandler(async (req, res) => {
  const c = await UnknownCase.findById(req.params.id);
  if (!c) throw new ApiError(404, 'Case not found');
  const prev = { proposedDisease: c.proposedDisease, status: c.status };
  c.proposedDisease = {
    name: req.body.name, description: req.body.description, notes: req.body.notes,
    referenceImages: (req.files || []).map((f) => `/uploads/${f.filename}`),
  };
  c.doctorComments = req.body.comments || c.doctorComments;
  c.status = 'pending';
  await c.save();
  await notifyRole('admin', 'New disease proposal', `Dr. ${req.user.fullName} proposed "${req.body.name}"`, 'unknown', '/admin/unknown');
  await logAudit(req, 'Doctor contributed new disease', prev, { proposedDisease: c.proposedDisease });
  res.json({ success: true, data: c });
});

// Admin approves / rejects / modifies. Approved cases join the disease knowledge base + future training dataset.
exports.verify = asyncHandler(async (req, res) => {
  const c = await UnknownCase.findById(req.params.id);
  if (!c) throw new ApiError(404, 'Case not found');
  const { status, name, description, riskLevel } = req.body;
  const prev = { status: c.status, proposedDisease: c.proposedDisease };
  if (name) c.proposedDisease.name = name;
  if (description !== undefined) c.proposedDisease.description = description;
  if (status !== 'rejected') {
    const dn = c.proposedDisease?.name;
    if (!dn) throw new ApiError(400, 'A disease name is required before approving');
    await DiseaseInfo.findOneAndUpdate({ name: dn },
      { $setOnInsert: { name: dn, modelClassCode: slug(dn) }, $set: { description: c.proposedDisease.description, riskLevel: riskLevel || 'medium' }, $addToSet: { images: { $each: [c.imageUrl, ...(c.proposedDisease.referenceImages || [])].filter(Boolean) } } },
      { upsert: true, new: true });
    c.addedToDataset = true; // staged for the next retraining run
    await Prediction.updateOne({ _id: c.prediction }, { finalDiagnosis: dn });
  }
  c.status = status;
  await c.save();
  await logAudit(req, `Admin ${status} unknown case`, prev, { status, disease: c.proposedDisease?.name });
  res.json({ success: true, data: c });
});
