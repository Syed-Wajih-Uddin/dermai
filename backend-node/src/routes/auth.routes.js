const router = require('express').Router();
const c = require('../controllers/auth.controller');
const v = require('../validators/auth.validators');
const validate = require('../middleware/validate');
const upload = require('../middleware/upload');
const { protect } = require('../middleware/auth');

router.post('/register', upload.single('profilePicture'), validate(v.register), c.register);
router.post('/login', validate(v.login), c.login);
router.post('/refresh', validate(v.refresh), c.refresh);
router.post('/forgot-password', validate(v.forgot), c.forgotPassword);
router.post('/reset-password', validate(v.reset), c.resetPassword);
router.post('/logout', protect, c.logout);
router.get('/me', protect, c.me);
router.put('/change-password', protect, validate(v.changePassword), c.changePassword);
module.exports = router;
