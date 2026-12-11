// Standard list response: { success, data, page, pages, total }
module.exports = async (Model, filter, req, { populate, sort = '-createdAt', select } = {}) => {
  const page = Math.max(+req.query.page || 1, 1);
  const limit = Math.min(+req.query.limit || 10, 100);
  let q = Model.find(filter).sort(sort).skip((page - 1) * limit).limit(limit);
  if (populate) q = q.populate(populate);
  if (select) q = q.select(select);
  const [data, total] = await Promise.all([q, Model.countDocuments(filter)]);
  return { success: true, data, page, pages: Math.max(Math.ceil(total / limit), 1), total };
};
