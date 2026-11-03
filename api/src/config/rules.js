module.exports = {
  NO_CHARGE_DAYS: [0], // 0 = Sunday
  DUPLICATE_SUMMONS_MINUTES: 30,
  OFFENCES: {
    NO_PAYMENT: { label: 'Parking without valid payment', fine: 30, requiresNoPayment: true },
    PROHIBITED_AREA: { label: 'Parking in a prohibited area', fine: 50, requiresNoPayment: false },
    OBSTRUCTION: { label: 'Obstructing traffic', fine: 80, requiresNoPayment: false }
  }
};