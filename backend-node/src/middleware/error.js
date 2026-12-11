exports.notFound = (req, res) => res.status(404).json({ success: false, message: 'Route not found' });
exports.errorHandler = (err, req, res, next) => {
  if (err.code === 11000) return res.status(409).json({ success: false, message: 'Duplicate value: ' + Object.keys(err.keyValue).join(', ') });
  if (err.name === 'MulterError') {   // upload problems (file too large, too many files, unexpected field)
    const msg = err.code === 'LIMIT_FILE_SIZE' ? 'File is too large (max 5 MB)' : `Upload error: ${err.message}`;
    return res.status(400).json({ success: false, message: msg });
  }
  const status = err.status || 500;
  if (status === 500) console.error(err);
  res.status(status).json({ success: false, message: status === 500 ? 'Server error' : err.message });
};
