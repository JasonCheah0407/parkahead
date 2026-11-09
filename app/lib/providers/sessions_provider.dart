import 'package:flutter/foundation.dart';
import '../core/api_client.dart';
import '../models/parking_session.dart';

class CreateSessionResult {
  final ParkingSession? session;
  final String? error;
  const CreateSessionResult({this.session, this.error});
}

class SessionsProvider extends ChangeNotifier {
  final _dio = ApiClient.instance.dio;

  List<ParkingSession> sessions = [];
  bool loading = false;
  String? error;

  /// Active first, then upcoming (soonest first), then past (newest first)
  List<ParkingSession> get sorted {
    int rank(ParkingSession s) => s.status == 'ACTIVE' ? 0 : (s.status == 'SCHEDULED' ? 1 : 2);
    final list = [...sessions];
    list.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      if (r != 0) return r;
      return rank(a) == 2 ? b.activationAt.compareTo(a.activationAt) : a.activationAt.compareTo(b.activationAt);
    });
    return list;
  }

  /// What the Parking tab shows: running and upcoming sessions only.
  /// Expired and cancelled ones live in the History tab.
  List<ParkingSession> get current =>
      sorted.where((s) => s.status == 'ACTIVE' || s.status == 'SCHEDULED').toList();

  void clear() {
    sessions = [];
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
      final res = await _dio.get('/sessions');
      sessions = (res.data['sessions'] as List)
          .map((j) => ParkingSession.fromJson(j as Map<String, dynamic>))
          .toList();
      error = null;
    } catch (e) {
      error = apiErrorMessage(e);
    }
    loading = false;
    notifyListeners();
  }

  Future<CreateSessionResult> create({
    required int vehicleId,
    required int zoneId,
    required int durationMinutes,
    String? date,     // YYYY-MM-DD, leave null for today
    String? startAt,  // HH:mm, leave null for the default start
    bool simulateFailure = false,
  }) async {
    try {
      final res = await _dio.post('/sessions', data: {
        'vehicle_id': vehicleId,
        'zone_id': zoneId,
        'duration_minutes': durationMinutes,
        'date': ?date,
        'start_at': ?startAt,
        if (simulateFailure) 'simulate_failure': true,
      });
      final session = ParkingSession.fromJson(res.data['session'] as Map<String, dynamic>);
      load(silent: true); // refresh the list in the background
      return CreateSessionResult(session: session);
    } catch (e) {
      return CreateSessionResult(error: apiErrorMessage(e));
    }
  }
}