import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../core/api_client.dart';
import '../core/format.dart';

/// Demo tools for presentations: fake the clock and the weather live.
/// Only does anything when the API server is started with DEMO_MODE=true.
class DemoProvider extends ChangeNotifier {
  final _dio = ApiClient.instance.dio;

  /// null: not checked yet. false: this server has no demo mode, so the tools stay hidden.
  bool? enabled;
  int offsetMinutes = 0;
  String? weatherScenario; // null = the real forecast
  DateTime? serverNow;

  /// "Make the next payment fail" (this phone only): used up by the next payment
  bool failNextPayment = false;

  void setFailNextPayment(bool v) {
    failNextPayment = v;
    notifyListeners();
  }

  /// True once, if the switch was on
  bool consumeFailNextPayment() {
    final v = failNextPayment;
    if (v) {
      failNextPayment = false;
      notifyListeners();
    }
    return v;
  }

  void _apply(Map<String, dynamic> s) {
    enabled = true;
    offsetMinutes = (s['offset_minutes'] as num).toInt();
    weatherScenario = s['weather_scenario'] as String?;
    serverNow = DateTime.tryParse(s['now'] as String? ?? '');
    demoClockOffset = Duration(minutes: offsetMinutes); // the whole app now follows the demo clock
  }

  /// Quietly reads the server's demo state. Cheap: once a server has said "no demo mode" it stops asking.
  Future<void> refresh() async {
    if (enabled == false) return;
    try {
      final res = await _dio.get('/demo/state');
      _apply(res.data as Map<String, dynamic>);
      notifyListeners();
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        enabled = false;
        demoClockOffset = Duration.zero;
        notifyListeners();
      } // any other error (offline, 401): keep what we know
    } catch (_) {}
  }

  /// Back to normal after logout
  void clear() {
    enabled = null;
    offsetMinutes = 0;
    weatherScenario = null;
    failNextPayment = false;
    demoClockOffset = Duration.zero;
    notifyListeners();
  }

  // Each action returns a message for the user (success) or an error message. [ok] says which.
  Future<(bool ok, String message)> _call(String path, Map<String, dynamic> body, String okMessage) async {
    try {
      final res = await _dio.post(path, data: body);
      final data = res.data as Map<String, dynamic>;
      if (data.containsKey('offset_minutes')) _apply(data);
      notifyListeners();
      return (true, (data['message'] as String?) ?? okMessage);
    } catch (e) {
      return (false, apiErrorMessage(e));
    }
  }

  Future<(bool, String)> resetClock() => _call('/demo/clock', {'reset': true}, 'Clock is back to real time.');

  Future<(bool, String)> advanceClock(int minutes) =>
      _call('/demo/clock', {'advance_minutes': minutes}, 'Clock moved forward.');

  /// [localMy] is a Malaysia-time moment
  Future<(bool, String)> setClock(DateTime localMy) {
    String two(int n) => n.toString().padLeft(2, '0');
    final text = '${localMy.year}-${two(localMy.month)}-${two(localMy.day)} ${two(localMy.hour)}:${two(localMy.minute)}';
    return _call('/demo/clock', {'set_to': text}, 'Clock set.');
  }

  Future<(bool, String)> setWeather(String scenario, {bool sendAlert = false}) => _call(
      '/demo/weather',
      {'scenario': scenario, if (sendAlert) 'send_alert': true},
      sendAlert ? 'Weather set and the alert was sent.' : 'Weather set.');

  Future<(bool, String)> runJobs() => _call('/demo/tick', {}, 'Background jobs ran.');

  Future<(bool, String)> scenario(String name, {int? minutes}) =>
      _call('/demo/scenario', {'name': name, 'minutes': ?minutes}, 'Done.');
}
