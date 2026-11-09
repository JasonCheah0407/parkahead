import 'package:flutter/foundation.dart';
import '../core/api_client.dart';
import '../models/vehicle.dart';

class VehiclesProvider extends ChangeNotifier {
  final _dio = ApiClient.instance.dio;

  List<Vehicle> vehicles = [];
  bool loading = false;
  String? error;

  void clear() {
    vehicles = [];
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
      final res = await _dio.get('/vehicles');
      vehicles = (res.data['vehicles'] as List)
          .map((j) => Vehicle.fromJson(j as Map<String, dynamic>))
          .toList();
      error = null;
    } catch (e) {
      error = apiErrorMessage(e);
    }
    loading = false;
    notifyListeners();
  }

  // Each write returns null on success, or an error message
  Future<String?> add(String plate, String? type, {String? color}) =>
      _write(() => _dio.post('/vehicles', data: _body(plate, type, color)));

  Future<String?> update(int id, String plate, String? type, {String? color}) =>
      _write(() => _dio.put('/vehicles/$id', data: _body(plate, type, color)));

  Future<String?> delete(int id) => _write(() => _dio.delete('/vehicles/$id'));

  // The server rejects null for optional fields, so leave the key out instead
  // (no colour key means "no colour": the server clears it)
  Map<String, dynamic> _body(String plate, String? type, String? color) => {
        'plate_number': plate,
        if (type != null && type.isNotEmpty) 'vehicle_type': type,
        'color': ?color,
      };

  Future<String?> _write(Future<dynamic> Function() request) async {
    try {
      await request();
      await load(silent: true);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }
}