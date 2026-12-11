const multer = require('multer');
const path = require('path');
const crypto = require('crypto');
const fs = require('fs');
const ApiError = require('../utils/ApiError');

fs.mkdirSync('uploads', { recursive: true });
const storage = multer.diskStorage({
  destination: 'uploads/',
  filename: (req, file, cb) => cb(null, crypto.randomBytes(16).toString('hex') + path.extname(file.originalname).toLowerCase()),
});
const IMG = { mimes: ['image/jpeg', 'image/png', 'image/webp'], exts: ['.jpg', '.jpeg', '.png', '.webp'] };
const PDF = { mimes: ['application/pdf'], exts: ['.pdf'] };

// File validation: allowed MIME type, or generic octet-stream with an allowed extension. Max 5 MB.
const make = (allowed) => multer({
  storage,
  limits: { fileSize: 5 * 1024 * 1024 },
  fileFilter: (req, file, cb) => {
    const ext = path.extname(file.originalname).toLowerCase();
    const ok = allowed.exts.includes(ext) && (allowed.mimes.includes(file.mimetype) || file.mimetype === 'application/octet-stream');
    ok ? cb(null, true) : cb(new ApiError(400, 'File type not allowed'));
  },
});
module.exports = make(IMG);
module.exports.attachments = make({ mimes: [...IMG.mimes, ...PDF.mimes], exts: [...IMG.exts, ...PDF.exts] });
