import 'package:flutter/foundation.dart';
import '../core/api_client.dart';
import '../models/my_payment.dart';

class MyPaymentsProvider extends ChangeNotifier {
  final _dio = ApiClient.instance.dio;

  List<MyPayment> payments = [];
  bool loading = false;
  String? error;

  void clear() {
    payments = [];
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
      final res = await _dio.get('/payments');
      payments = (res.data['payments'] as List)
          .map((j) => MyPayment.fromJson(j as Map<String, dynamic>))
          .toList();
      error = null;
    } catch (e) {
      error = apiErrorMessage(e);
    }
    loading = false;
    notifyListeners();
  }
}