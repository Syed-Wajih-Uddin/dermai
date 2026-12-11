const axios = require('axios');
const FormData = require('form-data');
const fs = require('fs');

const base = () => process.env.AI_URL || 'http://localhost:8000';
const headers = () => ({ 'x-api-key': process.env.AI_API_KEY || '' });

exports.predict = async (filePath, meta = {}) => {
  const fd = new FormData();
  fd.append('file', fs.createReadStream(filePath));
  fd.append('meta', JSON.stringify(meta));
  const { data } = await axios.post(`${base()}/predict`, fd, { headers: { ...fd.getHeaders(), ...headers() }, timeout: 120000, maxBodyLength: Infinity });
  return data;
};
exports.qwen = async (task, payload) => (await axios.post(`${base()}/qwen/${task}`, payload, { headers: headers(), timeout: 120000 })).data;
exports.health = async () => { try { return (await axios.get(`${base()}/health`, { timeout: 3000 })).data; } catch { return null; } };
exports.retrain = async () => (await axios.post(`${base()}/admin/retrain`, {}, { headers: headers() })).data;
exports.retrainStatus = async () => (await axios.get(`${base()}/admin/retrain/status`, { headers: headers() })).data;
exports.reload = async (modelPath) => (await axios.post(`${base()}/admin/reload-model`, { model_path: modelPath }, { headers: headers() })).data;
