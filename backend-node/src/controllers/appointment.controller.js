const Slot = require('../models/AvailabilitySlot');
const Appointment = require('../models/Appointment');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const paginate = require('../utils/paginate');
const { notify } = require('../services/notify');
const { logAudit } = require('../middleware/audit');

const todayUTC = () => { const d = new Date(); return new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate())); };

// ---------- availability slots ----------
exports.createSlot = asyncHandler(async (req, res) => {
  const { date, startTime, endTime } = req.body;
  if (endTime <= startTime) throw new ApiError(400, 'End time must be after start time');
  if (new Date(date) < todayUTC()) throw new ApiError(400, 'Cannot create slots in the past');
  const clash = await Slot.findOne({ doctor: req.user._id, date, startTime: { $lt: endTime }, endTime: { $gt: startTime } });
  if (clash) throw new ApiError(409, 'This overlaps with an existing slot');
  const slot = await Slot.create({ doctor: req.user._id, date, startTime, endTime });
  await logAudit(req, 'Availability slot created', null, slot);
  res.status(201).json({ success: true, data: slot });
});
exports.mySlots = asyncHandler(async (req, res) => {
  res.json(await paginate(Slot, { doctor: req.user._id, date: { $gte: todayUTC() } }, req, { sort: 'date startTime' }));
});
exports.doctorSlots = asyncHandler(async (req, res) => {
  const data = await Slot.find({ doctor: req.params.id, isBooked: false, date: { $gte: todayUTC() } }).sort('date startTime').limit(100);
  res.json({ success: true, data });
});
exports.removeSlot = asyncHandler(async (req, res) => {
  const slot = await Slot.findOneAndDelete({ _id: req.params.id, doctor: req.user._id, isBooked: false });
  if (!slot) throw new ApiError(404, 'Slot not found or already booked');
  await logAudit(req, 'Availability slot deleted', slot, null);
  res.json({ success: true });
});

// ---------- appointments ----------
exports.book = asyncHandler(async (req, res) => {
  const slot = await Slot.findOneAndUpdate({ _id: req.body.slotId, isBooked: false }, { isBooked: true }, { new: true }); // atomic: prevents double booking
  if (!slot) throw new ApiError(409, 'This slot is no longer available');
  const appt = await Appointment.create({
    patient: req.user._id, doctor: slot.doctor, slot: slot._id, date: slot.date, reason: req.body.reason,
    prediction: req.body.predictionId || undefined,
  });
  await notify(slot.doctor, 'New appointment request', `${req.user.fullName} requested ${slot.startTime}-${slot.endTime}`, 'appointment', '/doctor/appointments');
  await logAudit(req, 'Appointment booked', null, { id: appt._id, slot: slot._id });
  res.status(201).json({ success: true, data: appt });
});

exports.list = asyncHandler(async (req, res) => {
  const filter = {};
  if (req.user.role === 'patient') filter.patient = req.user._id;
  if (req.user.role === 'doctor') filter.doctor = req.user._id;
  if (req.query.status) filter.status = req.query.status;
  res.json(await paginate(Appointment, filter, req, {
    sort: '-date', populate: [{ path: 'patient', select: 'fullName profilePicture' }, { path: 'doctor', select: 'fullName profilePicture' }, { path: 'slot' }],
  }));
});

const FLOW = {
  doctor: { accepted: ['pending', 'rescheduled'], rejected: ['pending', 'rescheduled'], completed: ['accepted'], rescheduled: ['pending', 'accepted', 'rescheduled'] },
  patient: { cancelled: ['pending', 'accepted', 'rescheduled'], rescheduled: ['pending', 'accepted', 'rescheduled'] },
};
exports.setStatus = asyncHandler(async (req, res) => {
  const { status, newSlotId } = req.body;
  const appt = await Appointment.findById(req.params.id);
  if (!appt) throw new ApiError(404, 'Appointment not found');
  const isDoctor = req.user.role === 'doctor' && appt.doctor.equals(req.user._id);
  const isPatient = req.user.role === 'patient' && appt.patient.equals(req.user._id);
  if (!isDoctor && !isPatient) throw new ApiError(403, 'Not your appointment');
  const allowedFrom = FLOW[isDoctor ? 'doctor' : 'patient'][status];
  if (!allowedFrom || !allowedFrom.includes(appt.status)) throw new ApiError(400, `Cannot change from ${appt.status} to ${status}`);

  const prev = { status: appt.status, slot: appt.slot };
  if (status === 'rescheduled') {
    if (!newSlotId) throw new ApiError(400, 'newSlotId required');
    const slot = await Slot.findOneAndUpdate({ _id: newSlotId, doctor: appt.doctor, isBooked: false }, { isBooked: true }, { new: true });
    if (!slot) throw new ApiError(409, 'New slot is not available');
    await Slot.findByIdAndUpdate(appt.slot, { isBooked: false });
    appt.slot = slot._id; appt.date = slot.date;
  }
  if (['rejected', 'cancelled'].includes(status)) await Slot.findByIdAndUpdate(appt.slot, { isBooked: false });
  appt.status = status;
  await appt.save();

  const other = isDoctor ? appt.patient : appt.doctor;
  await notify(other, `Appointment ${status}`, `${req.user.fullName} marked your appointment as ${status}.`, 'appointment', isDoctor ? '/patient/appointments' : '/doctor/appointments');
  await logAudit(req, 'Appointment updated', prev, { status, slot: appt.slot });
  res.json({ success: true, data: appt });
});
