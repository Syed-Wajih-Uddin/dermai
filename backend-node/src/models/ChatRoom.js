const mongoose = require('mongoose');
const { Schema } = mongoose;
module.exports = mongoose.model('ChatRoom', new Schema({
  participants: [{ type: Schema.Types.ObjectId, ref: 'User' }],
  lastMessage: String, lastMessageAt: Date,
}, { timestamps: true, collection: 'chat_rooms' }));
