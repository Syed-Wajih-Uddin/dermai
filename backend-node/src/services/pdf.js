const PDFDocument = require('pdfkit');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

// build(doc) draws the content. Returns the public URL of the saved file.
exports.makePdf = (folder, build) => new Promise((resolve, reject) => {
  const dir = path.join('uploads', folder);
  fs.mkdirSync(dir, { recursive: true });
  const name = crypto.randomBytes(16).toString('hex') + '.pdf';
  const doc = new PDFDocument({ margin: 50, size: 'A4' });
  const out = fs.createWriteStream(path.join(dir, name));
  doc.pipe(out);
  build(doc);
  doc.end();
  out.on('finish', () => resolve(`/uploads/${folder}/${name}`));
  out.on('error', reject);
});
exports.header = (doc, title) => {
  doc.fontSize(20).fillColor('#0d6e6e').text('DermAI', { continued: true }).fillColor('#444').fontSize(12).text('   AI-Assisted Dermatology Platform');
  doc.moveDown(0.5).fontSize(16).fillColor('#000').text(title);
  doc.moveTo(50, doc.y + 4).lineTo(545, doc.y + 4).strokeColor('#0d6e6e').stroke();
  doc.moveDown();
};
exports.DISCLAIMER = 'AI-generated information is for assistance only and does not replace professional medical advice.';
