const mongoose = require('mongoose');
module.exports = mongoose.model('Admin', new mongoose.Schema({
  user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, unique: true },
  permissions: { type: [String], default: ['all'] },
}, { timestamps: true }));
