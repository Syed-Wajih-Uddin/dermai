const mongoose = require('mongoose');
const { Schema } = mongoose;
module.exports = mongoose.model('Notification', new Schema({
  user: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },
  title: String, message: String, type: String, link: String,
  isRead: { type: Boolean, default: false },
}, { timestamps: true }));
