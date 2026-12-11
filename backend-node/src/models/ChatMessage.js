const mongoose = require('mongoose');
const { Schema } = mongoose;
module.exports = mongoose.model('ChatMessage', new Schema({
  room: { type: Schema.Types.ObjectId, ref: 'ChatRoom', required: true, index: true },
  sender: { type: Schema.Types.ObjectId, ref: 'User', required: true },
  text: String,
  attachment: { url: String, kind: { type: String, enum: ['image', 'pdf', 'report', 'prescription'] } },
  readBy: [{ type: Schema.Types.ObjectId, ref: 'User' }],
}, { timestamps: true, collection: 'chat_messages' }));
