const asyncHandler = require('../utils/asyncHandler');
const ApiError = require('../utils/ApiError');
const paginate = require('../utils/paginate');
const esc = require('../utils/regex');
const { logAudit } = require('../middleware/audit');

const clean = (o) => { const c = { ...(o || {}) }; ['password', 'refreshTokenHash', 'resetTokenHash'].forEach((k) => delete c[k]); return c; };

// Generic CRUD handlers (list/search/paginate, get, create, update, delete) with audit logging
module.exports = (Model, { populate, searchFields = [], label = Model.modelName, sort = '-createdAt' } = {}) => ({
  list: asyncHandler(async (req, res) => {
    const filter = {};
    if (req.query.search && searchFields.length) { const rx = esc(req.query.search); filter.$or = searchFields.map((f) => ({ [f]: rx })); }
    for (const k of ['role', 'status', 'type', 'isRead', 'riskLevel', 'approvalStatus']) {
      if (typeof req.query[k] === 'string' && Model.schema.path(k)) filter[k] = req.query[k];
    }
    res.json(await paginate(Model, filter, req, { populate, sort }));
  }),
  get: asyncHandler(async (req, res) => {
    const doc = await Model.findById(req.params.id).populate(populate || '');
    if (!doc) throw new ApiError(404, `${label} not found`);
    res.json({ success: true, data: doc });
  }),
  create: asyncHandler(async (req, res) => {
    const doc = new Model(req.body); await doc.save();
    await logAudit(req, `Admin created ${label}`, null, clean(doc.toObject()));
    res.status(201).json({ success: true, data: doc });
  }),
  update: asyncHandler(async (req, res) => {
    const doc = await Model.findById(req.params.id);
    if (!doc) throw new ApiError(404, `${label} not found`);
    const prev = clean(doc.toObject());
    delete req.body._id;
    doc.set(req.body); await doc.save();
    await logAudit(req, `Admin updated ${label}`, prev, clean(doc.toObject()));
    res.json({ success: true, data: doc });
  }),
  remove: asyncHandler(async (req, res) => {
    const doc = await Model.findByIdAndDelete(req.params.id);
    if (!doc) throw new ApiError(404, `${label} not found`);
    await logAudit(req, `Admin deleted ${label}`, clean(doc.toObject()), null);
    res.json({ success: true, message: `${label} deleted` });
  }),
});
