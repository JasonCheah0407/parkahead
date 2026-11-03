class Offence {
  final String code;
  final String label;
  final double fine;
  final bool requiresNoPayment;

  const Offence({
    required this.code,
    required this.label,
    required this.fine,
    required this.requiresNoPayment,
  });

  factory Offence.fromJson(Map<String, dynamic> j) => Offence(
        code: j['code'] as String,
        label: j['label'] as String,
        fine: (j['fine'] as num).toDouble(),
        requiresNoPayment: j['requires_no_payment'] as bool,
      );
}