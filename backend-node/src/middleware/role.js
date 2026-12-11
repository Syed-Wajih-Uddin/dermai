const ApiError = require('../utils/ApiError');
// Usage: authorize('admin') or authorize('doctor','admin')
module.exports = (...roles) => (req, res, next) => {
  if (!roles.includes(req.user.role)) return next(new ApiError(403, 'Access denied for your role'));
  next();
};
