import 'package:flutter/foundation.dart';
import '../core/api_client.dart';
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

  /// Returns null on success, or an error message
  Future<String?> pay(int id, {bool simulateFailure = false}) async {
    try {
      await _dio.post('/summons/$id/pay', data: {
        if (simulateFailure) 'simulate_failure': true,
      });
      await load(silent: true);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }
}