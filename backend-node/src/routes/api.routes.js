const router = require('express').Router();
const { protect } = require('../middleware/auth');
const authorize = require('../middleware/role');
const validate = require('../middleware/validate');
const upload = require('../middleware/upload');
const v = require('../validators/app.validators');
const profile = require('../controllers/profile.controller');
const ap = require('../controllers/appointment.controller');
const pred = require('../controllers/prediction.controller');
const rx = require('../controllers/prescription.controller');
const unk = require('../controllers/unknown.controller');
const chat = require('../controllers/chat.controller');
const notif = require('../controllers/notification.controller');
const dash = require('../controllers/dashboard.controller');
const exp = require('../controllers/export.controller');
const support = require('../controllers/support.controller');
const makeCrud = require('../controllers/crud');
const DiseaseInfo = require('../models/DiseaseInfo');
const disease = makeCrud(DiseaseInfo, { searchFields: ['name', 'description', 'symptoms'], sort: 'name' });

router.use(protect); // everything below needs a valid token

router.get('/dashboard', dash.get);
router.put('/profile', validate(v.profile), profile.update);
router.put('/profile/picture', upload.single('picture'), profile.picture);
router.put('/profile/doctor', authorize('doctor'), validate(v.doctorProfile), profile.doctorProfile);
router.post('/support/report', validate(v.report), support.report);
router.get('/doctors', profile.listDoctors);

router.post('/slots', authorize('doctor'), validate(v.slot), ap.createSlot);
router.get('/slots/mine', authorize('doctor'), ap.mySlots);
router.delete('/slots/:id', authorize('doctor'), ap.removeSlot);
router.get('/doctors/:id/slots', ap.doctorSlots);
router.post('/appointments', authorize('patient'), validate(v.book), ap.book);
router.get('/appointments', ap.list);
router.patch('/appointments/:id/status', authorize('patient', 'doctor'), validate(v.apptStatus), ap.setStatus);

router.post('/predictions', authorize('patient'), upload.single('image'), validate(v.prediction), pred.create);
router.get('/predictions', pred.list);
router.get('/predictions/:id', pred.get);
router.post('/predictions/:id/review', authorize('doctor'), validate(v.review), pred.review);
router.post('/predictions/:id/assist', validate(v.assist), pred.assist);
router.post('/predictions/:id/report', pred.report);

router.post('/prescriptions', authorize('doctor'), validate(v.prescription), rx.create);
router.get('/prescriptions', rx.list);
router.get('/reports', rx.listReports);

router.get('/unknown', authorize('doctor', 'admin'), unk.list);
router.patch('/unknown/:id/contribute', authorize('doctor'), upload.array('referenceImages', 3), validate(v.contribute), unk.contribute);
router.patch('/unknown/:id/verify', authorize('admin'), validate(v.verify), unk.verify);

router.get('/diseases', disease.list);
router.get('/diseases/:id', disease.get);
router.post('/diseases', authorize('admin'), disease.create);
router.put('/diseases/:id', authorize('admin'), disease.update);
router.delete('/diseases/:id', authorize('admin'), disease.remove);

router.get('/chat/contacts', chat.contacts);
router.get('/chat/rooms', chat.rooms);
router.post('/chat/rooms', validate(v.openRoom), chat.openRoom);
router.get('/chat/rooms/:id/messages', chat.messages);
router.post('/chat/upload', upload.attachments.single('file'), chat.upload);

router.get('/notifications', notif.list);
router.get('/notifications/unread-count', notif.unreadCount);
router.patch('/notifications/read-all', notif.markAll);
router.patch('/notifications/:id/read', notif.markRead);

router.get('/export/:source', exp.run);
module.exports = router;
