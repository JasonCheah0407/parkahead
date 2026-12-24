// Ways a driver can say they paid. Payments are simulated: no money moves and no account
// details are ever collected. The app shows the labels; the server only checks the code.
const METHODS = [
  { code: 'tng', label: "Touch 'n Go eWallet", group: 'ewallet' },
  { code: 'grabpay', label: 'GrabPay', group: 'ewallet' },
  { code: 'boost', label: 'Boost', group: 'ewallet' },
  { code: 'shopeepay', label: 'ShopeePay', group: 'ewallet' },
  { code: 'fpx_maybank2u', label: 'Maybank2u', group: 'fpx' },
  { code: 'fpx_cimb', label: 'CIMB Clicks', group: 'fpx' },
  { code: 'fpx_publicbank', label: 'Public Bank', group: 'fpx' },
  { code: 'fpx_rhb', label: 'RHB Now', group: 'fpx' },
  { code: 'fpx_hongleong', label: 'Hong Leong Connect', group: 'fpx' },
  { code: 'fpx_ambank', label: 'AmOnline', group: 'fpx' },
  { code: 'fpx_bankislam', label: 'Bank Islam', group: 'fpx' },
  { code: 'card', label: 'Debit or credit card', group: 'card' }
];

const CODES = METHODS.map((m) => m.code);
const labelOf = (code) => (METHODS.find((m) => m.code === code) || {}).label || null;

module.exports = { METHODS, CODES, labelOf };
