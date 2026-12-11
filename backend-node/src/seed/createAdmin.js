require('dotenv').config();
const mongoose = require('mongoose');
const User = require('../models/User');
const Admin = require('../models/Admin');

(async () => {
  await mongoose.connect(process.env.MONGO_URI);
  if (await User.findOne({ email: process.env.ADMIN_EMAIL })) { console.log('Admin already exists'); return process.exit(0); }
  const u = await User.create({
    fullName: 'System Admin', email: process.env.ADMIN_EMAIL, phone: '0000000000', password: process.env.ADMIN_PASSWORD,
    gender: 'other', dateOfBirth: new Date('1990-01-01'), role: 'admin', approvalStatus: 'approved',
  });
  await Admin.create({ user: u._id });
  console.log('Admin created:', u.email);
  process.exit(0);
})();
