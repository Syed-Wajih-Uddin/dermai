const jwt = require('jsonwebtoken');
const signAccess = (u) => jwt.sign({ id: u._id, role: u.role }, process.env.JWT_ACCESS_SECRET, { expiresIn: process.env.JWT_ACCESS_EXPIRES });
const signRefresh = (u) => jwt.sign({ id: u._id }, process.env.JWT_REFRESH_SECRET, { expiresIn: process.env.JWT_REFRESH_EXPIRES });
module.exports = { signAccess, signRefresh };
