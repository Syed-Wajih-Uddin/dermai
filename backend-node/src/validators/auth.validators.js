const Joi = require('joi');

const password = Joi.string().min(8).max(64)
  .pattern(/[A-Z]/, 'uppercase').pattern(/[a-z]/, 'lowercase').pattern(/[0-9]/, 'number')
  .messages({ 'string.pattern.name': 'Password needs an {#name} character' });

exports.register = Joi.object({
  fullName: Joi.string().min(3).max(80).required(),
  email: Joi.string().email().required(),
  phone: Joi.string().pattern(/^[0-9+\-\s]{7,16}$/).required(),
  password: password.required(),
  gender: Joi.string().valid('male', 'female', 'other').required(),
  dateOfBirth: Joi.date().max('now').required(),
  role: Joi.string().valid('patient', 'doctor').default('patient'), // admin can never self-register
  // required only for doctors
  licenseNumber: Joi.when('role', { is: 'doctor', then: Joi.string().required(), otherwise: Joi.forbidden() }),
  qualification: Joi.when('role', { is: 'doctor', then: Joi.string().required(), otherwise: Joi.forbidden() }),
  experienceYears: Joi.when('role', { is: 'doctor', then: Joi.number().min(0).required(), otherwise: Joi.forbidden() }),
  specialization: Joi.when('role', { is: 'doctor', then: Joi.string().required(), otherwise: Joi.forbidden() }),
});
exports.login = Joi.object({ email: Joi.string().email().required(), password: Joi.string().required() });
exports.forgot = Joi.object({ email: Joi.string().email().required() });
exports.reset = Joi.object({ token: Joi.string().required(), password: password.required() });
exports.refresh = Joi.object({ refreshToken: Joi.string().required() });
exports.changePassword = Joi.object({ currentPassword: Joi.string().required(), newPassword: password.required() });
