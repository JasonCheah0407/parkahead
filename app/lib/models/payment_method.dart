import 'package:flutter/material.dart';

enum PaymentGroup { ewallet, fpx, card }

/// One way to pay. Payments are simulated: nothing here is a real gateway, and no account
/// details are ever collected. Plain icons and names are used instead of company logos.
class PaymentMethod {
  final String code; // must match the API's list (api/src/config/paymentMethods.js)
  final String label;
  final PaymentGroup group;

  const PaymentMethod(this.code, this.label, this.group);

  IconData get icon => switch (group) {
        PaymentGroup.ewallet => Icons.account_balance_wallet_rounded,
        PaymentGroup.fpx => Icons.account_balance_rounded,
        PaymentGroup.card => Icons.credit_card_rounded,
      };
}

const kPaymentMethods = <PaymentMethod>[
  PaymentMethod('tng', "Touch 'n Go eWallet", PaymentGroup.ewallet),
  PaymentMethod('grabpay', 'GrabPay', PaymentGroup.ewallet),
  PaymentMethod('boost', 'Boost', PaymentGroup.ewallet),
  PaymentMethod('shopeepay', 'ShopeePay', PaymentGroup.ewallet),
  PaymentMethod('fpx_maybank2u', 'Maybank2u', PaymentGroup.fpx),
  PaymentMethod('fpx_cimb', 'CIMB Clicks', PaymentGroup.fpx),
  PaymentMethod('fpx_publicbank', 'Public Bank', PaymentGroup.fpx),
  PaymentMethod('fpx_rhb', 'RHB Now', PaymentGroup.fpx),
  PaymentMethod('fpx_hongleong', 'Hong Leong Connect', PaymentGroup.fpx),
  PaymentMethod('fpx_ambank', 'AmOnline', PaymentGroup.fpx),
  PaymentMethod('fpx_bankislam', 'Bank Islam', PaymentGroup.fpx),
  PaymentMethod('card', 'Debit or credit card', PaymentGroup.card),
];

PaymentMethod? paymentMethodByCode(String? code) {
  for (final m in kPaymentMethods) {
    if (m.code == code) return m;
  }
  return null;
}

/// "GrabPay", or null when the payment has no method recorded (older payments)
String? paymentMethodLabel(String? code) => paymentMethodByCode(code)?.label;

String paymentGroupTitle(PaymentGroup g) => switch (g) {
      PaymentGroup.ewallet => 'E-wallets',
      PaymentGroup.fpx => 'Online banking (FPX)',
      PaymentGroup.card => 'Card',
    };
