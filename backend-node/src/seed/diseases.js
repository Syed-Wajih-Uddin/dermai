require('dotenv').config();
const mongoose = require('mongoose');
const DiseaseInfo = require('../models/DiseaseInfo');

// Names must match backend-ai/models/active/class_map.json
const DISEASES = [
  { name: 'Melanoma', modelClassCode: 'mel', riskLevel: 'high',
    description: 'Melanoma is a serious type of skin cancer that develops from pigment-producing cells (melanocytes). It can spread to other organs if not found early.',
    symptoms: ['New or changing mole', 'Irregular borders', 'Uneven colour (brown, black, red, blue)', 'Diameter larger than ~6 mm', 'Itching, bleeding or crusting'],
    causes: ['Intense or repeated UV exposure and sunburns', 'Many moles or atypical moles', 'Fair skin', 'Family history of melanoma', 'Weakened immune system'],
    treatmentInfo: 'Usually surgical removal; further treatment depends on stage and is decided by a dermatologist or oncologist.',
    careAdvice: ['See a dermatologist as soon as possible', 'Do not scratch or pick the lesion', 'Protect the area from sun', 'Photograph the lesion to track changes'],
    faqs: [{ question: 'Is melanoma curable?', answer: 'When found early it is often highly treatable, which is why prompt professional review matters.' }] },
  { name: 'Basal Cell Carcinoma', modelClassCode: 'bcc', riskLevel: 'high',
    description: 'The most common skin cancer. It grows slowly and rarely spreads, but can damage surrounding tissue if untreated.',
    symptoms: ['Pearly or waxy bump', 'Flat flesh-coloured or brown scar-like patch', 'Sore that bleeds and heals then returns'],
    causes: ['Long-term sun exposure', 'Fair skin', 'Previous radiation', 'Age'],
    treatmentInfo: 'Surgical excision, Mohs surgery, curettage, or topical therapies as decided by a doctor.',
    careAdvice: ['Book a dermatology appointment', 'Use sunscreen SPF 30+', 'Avoid picking at the lesion'],
    faqs: [{ question: 'Is it dangerous?', answer: 'It seldom spreads, but it should still be treated to avoid local damage.' }] },
  { name: 'Actinic Keratosis', modelClassCode: 'akiec', riskLevel: 'medium',
    description: 'Rough, scaly patches caused by years of sun exposure. Some can progress to squamous cell carcinoma, so they are monitored or treated.',
    symptoms: ['Rough, dry, scaly patch', 'Pink, red or brown colour', 'Itching or burning'],
    causes: ['Cumulative UV exposure', 'Fair skin', 'Older age'],
    treatmentInfo: 'Cryotherapy, topical creams or light-based therapy, chosen by a doctor.',
    careAdvice: ['Have it examined by a dermatologist', 'Daily sunscreen and protective clothing', 'Check your skin regularly'],
    faqs: [{ question: 'Can it turn into cancer?', answer: 'A small share can, so medical follow-up is recommended.' }] },
  { name: 'Benign Keratosis', modelClassCode: 'bkl', riskLevel: 'low',
    description: 'Non-cancerous growths such as seborrheic keratoses or solar lentigines that look waxy, stuck-on or brown.',
    symptoms: ['Waxy, stuck-on appearance', 'Brown, black or tan colour', 'Usually painless'],
    causes: ['Ageing', 'Genetics', 'Sun exposure'],
    treatmentInfo: 'Usually no treatment is required; removal is cosmetic or if irritated.',
    careAdvice: ['Avoid scratching', 'Show a doctor if it changes quickly or bleeds'],
    faqs: [{ question: 'Is it contagious?', answer: 'No, it is not contagious.' }] },
  { name: 'Dermatofibroma', modelClassCode: 'df', riskLevel: 'low',
    description: 'A common, harmless firm skin nodule, often on the legs, that may dimple when pinched.',
    symptoms: ['Small firm bump', 'Brown to pink colour', 'Occasionally itchy or tender'],
    causes: ['Often follows minor skin injury or insect bite; exact cause unclear'],
    treatmentInfo: 'Typically none; excision if symptomatic.',
    careAdvice: ['Avoid shaving over it', 'Seek review if it grows or changes'],
    faqs: [{ question: 'Will it go away?', answer: 'Usually it persists but is harmless.' }] },
  { name: 'Melanocytic Nevus', modelClassCode: 'nv', riskLevel: 'low',
    description: 'A common mole formed by clusters of pigment cells. Most are harmless, but changes should be checked.',
    symptoms: ['Even-coloured round or oval spot', 'Smooth edges', 'Stable size'],
    causes: ['Genetics', 'Sun exposure in childhood'],
    treatmentInfo: 'No treatment needed unless suspicious changes occur.',
    careAdvice: ['Monitor using the ABCDE rule', 'Use sun protection', 'See a doctor about changes in size, shape or colour'],
    faqs: [{ question: 'When should I worry?', answer: 'If a mole changes, bleeds, itches or looks different from your others.' }] },
  { name: 'Vascular Lesion', modelClassCode: 'vasc', riskLevel: 'low',
    description: 'Lesions made of blood vessels, such as cherry angiomas, angiokeratomas or pyogenic granulomas. Most are benign.',
    symptoms: ['Red, purple or blue spot or bump', 'May bleed easily if injured'],
    causes: ['Ageing', 'Hormonal changes', 'Minor injury', 'Genetics'],
    treatmentInfo: 'Often none; laser or other removal if bothersome or bleeding.',
    careAdvice: ['Avoid trauma to the area', 'Apply gentle pressure if it bleeds and seek care if it persists'],
    faqs: [{ question: 'Are they cancerous?', answer: 'Typically not, though a doctor should confirm.' }] },
];

(async () => {
  await mongoose.connect(process.env.MONGO_URI);
  for (const d of DISEASES) await DiseaseInfo.updateOne({ name: d.name }, { $set: d }, { upsert: true });
  console.log(`Seeded ${DISEASES.length} diseases`);
  process.exit(0);
})();
