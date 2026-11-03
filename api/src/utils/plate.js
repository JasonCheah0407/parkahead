const normalizePlate = (s) => String(s || '').toUpperCase().replace(/[\s-]+/g, '');
const isValidPlate = (s) => /^[A-Z0-9]{2,10}$/.test(s);

module.exports = { normalizePlate, isValidPlate };