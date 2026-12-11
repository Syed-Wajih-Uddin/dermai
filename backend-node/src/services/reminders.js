const DoctorReview = require('../models/DoctorReview');
const { notify } = require('./notify');

// Hourly job: remind patients about follow-ups happening within the next 24 hours
exports.start = () => setInterval(async () => {
  try {
    const soon = new Date(Date.now() + 24 * 3600 * 1000);
    const due = await DoctorReview.find({ followUpDate: { $lte: soon, $gte: new Date() }, reminderSent: false });
    for (const r of due) {
      await notify(r.patient, 'Follow-up reminder', 'You have a follow-up due within 24 hours.', 'followup', `/prediction/${r.prediction}`);
      r.reminderSent = true; await r.save();
    }
  } catch (e) { console.error('Reminder job failed:', e.message); }
}, 60 * 60 * 1000);
