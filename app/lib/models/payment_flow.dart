import 'payment_method.dart';

/// What the server returns for a successful payment
class PaymentReceipt {
  final String? methodCode;
  final String reference; // e.g. PA-20261118-000123
  final DateTime paidAt;

  const PaymentReceipt({required this.methodCode, required this.reference, required this.paidAt});

  String? get methodLabel => paymentMethodLabel(methodCode);

  factory PaymentReceipt.fromJson(Map<String, dynamic> j) => PaymentReceipt(
        methodCode: j['method'] as String?,
        reference: j['reference'] as String,
        paidAt: DateTime.parse(j['paid_at'] as String),
      );
}

/// How a payment attempt ended
class PaymentOutcome {
  final PaymentReceipt? receipt; // set on success
  final String? error; // set on failure
  final bool paymentFailed; // true: the (simulated) payment itself failed, so trying again can help
  final String? message; // a line for the confirmation page
  final List<(String, String)> details; // label/value rows for the confirmation page

  const PaymentOutcome.success({required PaymentReceipt this.receipt, this.message, this.details = const []})
      : error = null,
        paymentFailed = false;

  const PaymentOutcome.failure(String this.error, {this.paymentFailed = false})
      : receipt = null,
        message = null,
        details = const [];

  bool get ok => receipt != null;
}

/// Everything the payment pages need: what is being paid for, how much, and how to pay it.
/// [pay] runs the real request; [simulateFailure] forces a failed payment (testing and demos).
class PaymentRequest {
  final String title; // e.g. "Parking payment"
  final double amount;
  final List<(String, String)> summary; // label/value rows shown above the methods
  final Future<PaymentOutcome> Function(PaymentMethod method, {required bool simulateFailure}) pay;

  const PaymentRequest({
    required this.title,
    required this.amount,
    required this.summary,
    required this.pay,
  });
}
