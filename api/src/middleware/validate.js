module.exports = (schema) => (req, res, next) => {
  const result = schema.safeParse(req.body);
  if (!result.success) {
    return res.status(400).json({
      error: 'Validation failed',
      details: result.error.issues.map((i) => i.message)
    });
  }
  req.body = result.data; // cleaned values (trimmed, lowercased email)
  next();
};