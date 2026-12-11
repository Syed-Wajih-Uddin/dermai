require('dotenv').config();
const http = require('http');
const app = require('./app');
const connectDB = require('./config/db');
const initSocket = require('./socket');
const reminders = require('./services/reminders');

// A single failed async handler must never take the whole API down
process.on('unhandledRejection', (e) => console.error('Unhandled rejection:', e?.message || e));
process.on('uncaughtException', (e) => console.error('Uncaught exception:', e?.message || e));

(async () => {
  await connectDB();
  const server = http.createServer(app);
  initSocket(server);          // Socket.IO: chat, notifications, online status
  reminders.start();           // follow-up reminders
  const port = process.env.PORT || 5000;
  server.listen(port, () => console.log(`API + Socket.IO running on port ${port}`));
})();
