import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/payment_flow.dart';
import '../models/summons_record.dart';

class MySummonsProvider extends ChangeNotifier {
  final _dio = ApiClient.instance.dio;

  List<SummonsRecord> summons = [];
  bool loading = false;
  String? error;

  int get unpaidCount => summons.where((s) => s.status == 'UNPAID').length;

  double get unpaidTotal =>
      summons.where((s) => s.status == 'UNPAID').fold(0.0, (sum, s) => sum + s.fineAmount);

  void clear() {
    summons = [];
    loading = false;
    error = null;
    notifyListeners();
  }

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      loading = true;
      error = null;
      notifyListeners();
    }
    try {
      final res = await _dio.get('/summons/mine');
      summons = (res.data['summons'] as List)
          .map((j) => SummonsRecord.fromJson(j as Map<String, dynamic>))
          .toList();
      error = null;
    } catch (e) {
      error = apiErrorMessage(e);
    }
    loading = false;
    notifyListeners();
  }

  /// Pays one summons with the chosen method (simulated). Returns the receipt, or the reason it failed.
  Future<PaymentOutcome> pay(int id, {String? paymentMethod, bool simulateFailure = false}) async {
    try {
      final res = await _dio.post('/summons/$id/pay', data: {
        'payment_method': ?paymentMethod,
        if (simulateFailure) 'simulate_failure': true,
      });
      await load(silent: true);
      return PaymentOutcome.success(receipt: PaymentReceipt.fromJson(res.data['payment'] as Map<String, dynamic>));
    } catch (e) {
      return PaymentOutcome.failure(
        apiErrorMessage(e),
        paymentFailed: e is DioException && e.response?.statusCode == 402,
      );
    }
  }
}