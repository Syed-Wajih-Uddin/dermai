const Joi = require('joi');
const id = Joi.string().hex().length(24);

exports.profile = Joi.object({
  fullName: Joi.string().min(3).max(80), phone: Joi.string().pattern(/^[0-9+\-\s]{7,16}$/),
  gender: Joi.string().valid('male', 'female', 'other'), dateOfBirth: Joi.date().max('now'),
  medicalHistory: Joi.array().items(Joi.string().max(200)).max(50), allergies: Joi.array().items(Joi.string().max(200)).max(50),
});
exports.slot = Joi.object({ date: Joi.date().iso().required(), startTime: Joi.string().pattern(/^\d{2}:\d{2}$/).required(), endTime: Joi.string().pattern(/^\d{2}:\d{2}$/).required() });
exports.book = Joi.object({ slotId: id.required(), reason: Joi.string().allow('').max(500), predictionId: id.allow('', null) });
exports.apptStatus = Joi.object({ status: Joi.string().valid('accepted', 'rejected', 'completed', 'cancelled', 'rescheduled').required(), newSlotId: id });
exports.prediction = Joi.object({
  symptoms: Joi.string().allow('').max(1000), duration: Joi.string().allow('').max(100), bodyLocation: Joi.string().allow('').max(100),
  painLevel: Joi.number().min(0).max(10), itching: Joi.boolean(), previousHistory: Joi.string().allow('').max(1000),
});
exports.review = Joi.object({
  action: Joi.string().valid('confirmed', 'modified', 'rejected', 'request_image', 'lab_test').required(),
  finalDiagnosis: Joi.string().allow('').max(120), notes: Joi.string().allow('').max(2000), labTest: Joi.string().allow('').max(300), followUpDate: Joi.date().iso().allow(null, ''),
});
exports.assist = Joi.object({ task: Joi.string().valid('explain', 'faq', 'terms', 'lifestyle', 'precautions', 'summary', 'notes', 'soap', 'differential', 'report').required(), question: Joi.string().max(500).allow('') });
exports.prescription = Joi.object({
  predictionId: id.required(), followUpDate: Joi.date().iso().allow(null, ''), notes: Joi.string().allow('').max(1000),
  medicines: Joi.array().min(1).max(20).items(Joi.object({ name: Joi.string().required(), dosage: Joi.string().required(), frequency: Joi.string().required(), duration: Joi.string().required(), instructions: Joi.string().allow('').max(300) })).required(),
});
exports.contribute = Joi.object({ name: Joi.string().min(2).max(100).required(), description: Joi.string().allow('').max(2000), notes: Joi.string().allow('').max(2000), comments: Joi.string().allow('').max(2000) });
exports.verify = Joi.object({
  status: Joi.string().valid('approved', 'rejected', 'modified').required(), name: Joi.string().min(2).max(100), description: Joi.string().allow('').max(2000),
  riskLevel: Joi.string().valid('low', 'medium', 'high'),
});
exports.report = Joi.object({ subject: Joi.string().min(3).max(120).required(), message: Joi.string().min(5).max(2000).required(), targetUserId: id.allow('', null) });
exports.doctorProfile = Joi.object({ bio: Joi.string().allow('').max(1000), consultationFee: Joi.number().min(0).max(1000000) });
exports.openRoom = Joi.object({ userId: id.required() });
