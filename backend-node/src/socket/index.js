const { Server } = require('socket.io');
const jwt = require('jsonwebtoken');
const User = require('../models/User');
const ChatRoom = require('../models/ChatRoom');
const ChatMessage = require('../models/ChatMessage');
const ioHolder = require('./io');

const online = new Map(); // userId -> number of open sockets

module.exports = (httpServer) => {
  const io = new Server(httpServer, { cors: { origin: process.env.CLIENT_URL, credentials: true } });
  ioHolder.set(io);
  const { notify } = require('../services/notify'); // required here to avoid circular import

  io.use(async (socket, next) => {
    try {
      const payload = jwt.verify(socket.handshake.auth.token, process.env.JWT_ACCESS_SECRET);
      const user = await User.findById(payload.id);
      if (!user || !user.isActive) throw new Error('inactive');
      socket.user = user; next();
    } catch { next(new Error('unauthorized')); }
  });

  const getRoom = (roomId, uid) => ChatRoom.findOne({ _id: roomId, participants: uid });

  io.on('connection', (socket) => {
    const uid = String(socket.user._id);
    socket.join(`user:${uid}`);
    online.set(uid, (online.get(uid) || 0) + 1);
    const firstConnection = online.get(uid) === 1;

    // Presence is announced AFTER all listeners below are registered, so no early client event is lost
    setImmediate(async () => {
      if (firstConnection) {
        await User.updateOne({ _id: uid }, { isOnline: true }).catch((e) => console.error('presence:', e.message));
        io.emit('presence', { userId: uid, online: true });
      }
      socket.emit('presence_list', [...online.keys()]);
    });

    // --- send message (text and/or attachment) ---
    socket.on('send_message', async (data, ack) => {
      try {
        const text = String(data?.text || '').trim().slice(0, 2000);
        const att = data?.attachment;
        if (!text && !att) throw new Error('Empty message');
        if (att && !String(att.url).startsWith('/uploads/')) throw new Error('Invalid attachment');
        const room = await getRoom(data.roomId, uid);
        if (!room) throw new Error('Room not found');
        const msg = await ChatMessage.create({ room: room._id, sender: uid, text, attachment: att, readBy: [uid] });
        room.lastMessage = text || `[${att.kind || 'file'}]`; room.lastMessageAt = new Date(); await room.save();
        for (const p of room.participants) {
          io.to(`user:${p}`).emit('new_message', msg);
          if (String(p) !== uid && !online.has(String(p))) {
            await notify(p, 'New message', `${socket.user.fullName}: ${room.lastMessage.slice(0, 60)}`, 'message', '/chat');
          }
        }
        ack && ack({ ok: true, message: msg });
      } catch (e) { ack && ack({ error: e.message }); }
    });

    // --- typing indicator ---
    socket.on('typing', async ({ roomId, isTyping }) => {
      const room = await getRoom(roomId, uid).catch(() => null);
      if (!room) return;
      room.participants.filter((p) => String(p) !== uid).forEach((p) => io.to(`user:${p}`).emit('typing', { roomId, userId: uid, isTyping: !!isTyping }));
    });

    // --- read receipts ---
    socket.on('mark_read', async ({ roomId }) => {
      const room = await getRoom(roomId, uid).catch(() => null);
      if (!room) return;
      await ChatMessage.updateMany({ room: roomId, sender: { $ne: uid }, readBy: { $ne: uid } }, { $addToSet: { readBy: uid } });
      room.participants.filter((p) => String(p) !== uid).forEach((p) => io.to(`user:${p}`).emit('messages_read', { roomId, userId: uid }));
    });

    socket.on('disconnect', async () => {
      const left = (online.get(uid) || 1) - 1;
      if (left <= 0) {
        online.delete(uid);
        await User.updateOne({ _id: uid }, { isOnline: false, lastSeen: new Date() }).catch((e) => console.error('presence:', e.message));
        io.emit('presence', { userId: uid, online: false });
      } else online.set(uid, left);
    });
  });
  return io;
};
