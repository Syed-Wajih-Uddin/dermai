const router = require('express').Router();
const c = require('../controllers/admin.controller');
const makeCrud = require('../controllers/crud');
const ApiError = require('../utils/ApiError');
const { protect } = require('../middleware/auth');
const authorize = require('../middleware/role');
const M = (n) => require(`../models/${n}`);

router.use(protect, authorize('admin')); // every route below is admin-only
router.get('/doctors/pending', c.pendingDoctors);
router.patch('/doctors/:id/approval', c.setDoctorApproval);
router.get('/users', c.listUsers);
router.patch('/users/:id/active', c.setActive);
router.delete('/users/:id', c.deleteUser);
router.get('/audit-logs', c.auditLogs);
router.get('/models', c.models);
router.patch('/models/:id/activate', c.activateModel);
router.post('/retrain', c.retrain);
router.get('/retrain/status', c.retrainStatus);
router.post('/analytics-summary', c.analyticsSummary);

// Generic admin CRUD: /api/admin/crud/<resource>
const people = [{ path: 'patient', select: 'fullName email' }, { path: 'doctor', select: 'fullName email' }];
const resources = {
  users: makeCrud(M('User'), { searchFields: ['fullName', 'email', 'phone'], label: 'User' }),
  doctors: makeCrud(M('Doctor'), { populate: { path: 'user', select: 'fullName email' }, searchFields: ['specialization', 'licenseNumber'], label: 'Doctor' }),
  predictions: makeCrud(M('Prediction'), { populate: { path: 'patient', select: 'fullName email' }, searchFields: ['predictedDisease', 'finalDiagnosis'], label: 'Prediction' }),
  appointments: makeCrud(M('Appointment'), { populate: people, searchFields: ['reason'], label: 'Appointment' }),
  reports: makeCrud(M('Report'), { searchFields: ['title'], label: 'Report' }),
  notifications: makeCrud(M('Notification'), { populate: { path: 'user', select: 'fullName email' }, searchFields: ['title', 'message'], label: 'Notification' }),
  diseases: makeCrud(M('DiseaseInfo'), { searchFields: ['name', 'description'], label: 'Disease' }),
};
router.use('/crud/:resource', (req, res, next) => {
  req.crud = resources[req.params.resource];
  req.crud ? next() : next(new ApiError(404, 'Unknown resource'));
});
router.get('/crud/:resource', (req, res, next) => req.crud.list(req, res, next));
router.get('/crud/:resource/:id', (req, res, next) => req.crud.get(req, res, next));
router.post('/crud/:resource', (req, res, next) => req.crud.create(req, res, next));
router.put('/crud/:resource/:id', (req, res, next) => req.crud.update(req, res, next));
router.delete('/crud/:resource/:id', (req, res, next) => req.crud.remove(req, res, next));
module.exports = router;
