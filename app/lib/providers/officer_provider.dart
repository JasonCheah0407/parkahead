import 'package:flutter/foundation.dart';
import '../core/api_client.dart';
import '../models/lookup_result.dart';
import '../models/offence.dart';
import '../models/parking_zone.dart';
import '../models/payment_record.dart';
import '../models/summons_record.dart';

class IssueResult {
  final String? error;
  final bool driverNotified;
  const IssueResult({this.error, this.driverNotified = false});
}

class OfficerProvider extends ChangeNotifier {
  final _dio = ApiClient.instance.dio;

  // Setup data
  List<ParkingZone> zones = [];
  List<Offence> offences = [];
  int? selectedZoneId;
  bool setupLoading = false;
  String? setupError;

  // Plate lookup
  LookupResult? result;
  bool searching = false;
  String? searchError;

  // Plate typed on the Home page, handed over to the Check screen
  String plateQuery = '';

  // Summonses issued by this officer (Home page)
  List<SummonsRecord> mySummons = [];
  bool mineLoading = false;

  // Summons history
  List<SummonsRecord> summons = [];
  String summonsFilter = 'ALL'; // ALL, UNPAID, PAID
  bool summonsLoading = false;
  String? summonsError;

  // Payment records
  List<PaymentRecord> payments = [];
  String paymentsPlate = '';
  bool paymentsLoading = false;
  String? paymentsError;

  void clear() {
    zones = [];
    offences = [];
    selectedZoneId = null;
    setupLoading = false;
    setupError = null;
    result = null;
    searching = false;
    searchError = null;
    plateQuery = '';
    mySummons = [];
    mineLoading = false;
    summons = [];
    summonsFilter = 'ALL';
    summonsLoading = false;
    summonsError = null;
    payments = [];
    paymentsPlate = '';
    paymentsLoading = false;
    paymentsError = null;
    notifyListeners();
  }

  Future<void> loadSetup() async {
    setupLoading = true;
    setupError = null;
    notifyListeners();
    try {
      final res = await Future.wait([_dio.get('/zones'), _dio.get('/summons/offences')]);
      zones = (res[0].data['zones'] as List)
          .map((j) => ParkingZone.fromJson(j as Map<String, dynamic>))
          .toList();
      offences = (res[1].data['offences'] as List)
          .map((j) => Offence.fromJson(j as Map<String, dynamic>))
          .toList();
      selectedZoneId ??= zones.isNotEmpty ? zones.first.id : null;
    } catch (e) {
      setupError = apiErrorMessage(e);
    }
    setupLoading = false;
    notifyListeners();
  }

  void selectZone(int id) {
    selectedZoneId = id;
    result = null; // the old result belonged to a different zone
    searchError = null;
    notifyListeners();
  }

  Future<void> lookup(String plate) async {
    if (selectedZoneId == null) return;
    plateQuery = plate;
    searching = true;
    searchError = null;
    notifyListeners();
    try {
      final res = await _dio.get('/enforcement/lookup',
          queryParameters: {'plate': plate, 'zone_id': selectedZoneId});
      result = LookupResult.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      result = null;
      searchError = apiErrorMessage(e);
    }
    searching = false;
    notifyListeners();
  }

  Future<IssueResult> issue(String plate, int zoneId, String offenceCode) async {
    try {
      final res = await _dio.post('/summons', data: {
        'plate_number': plate,
        'zone_id': zoneId,
        'offence_code': offenceCode,
      });
      await lookup(plate); // refresh the unpaid-summons count on screen
      loadSummons(silent: true);
      loadMine(silent: true);
      return IssueResult(driverNotified: res.data['driver_notified'] == true);
    } catch (e) {
      return IssueResult(error: apiErrorMessage(e));
    }
  }

  /// The summonses this officer issued, newest first
  Future<void> loadMine({bool silent = false}) async {
    if (!silent) {
      mineLoading = true;
      notifyListeners();
    }
    try {
      final res = await _dio.get('/summons', queryParameters: {'mine': 'true'});
      mySummons = (res.data['summons'] as List)
          .map((j) => SummonsRecord.fromJson(j as Map<String, dynamic>))
          .toList();
    } catch (_) {
      // Home still works without these numbers
    }
    mineLoading = false;
    notifyListeners();
  }

  Future<void> loadSummons({String? status, bool silent = false}) async {
    if (status != null) summonsFilter = status;
    if (!silent) {
      summonsLoading = true;
      summonsError = null;
      notifyListeners();
    }
    try {
      final res = await _dio.get('/summons', queryParameters: {
        if (summonsFilter != 'ALL') 'status': summonsFilter,
      });
      summons = (res.data['summons'] as List)
          .map((j) => SummonsRecord.fromJson(j as Map<String, dynamic>))
          .toList();
      summonsError = null;
    } catch (e) {
      summonsError = apiErrorMessage(e);
    }
    summonsLoading = false;
    notifyListeners();
  }

  Future<void> loadPayments({String? plate, bool silent = false}) async {
    if (plate != null) paymentsPlate = plate;
    if (!silent) {
      paymentsLoading = true;
      paymentsError = null;
      notifyListeners();
    }
    try {
      final res = await _dio.get('/enforcement/payments', queryParameters: {
        if (paymentsPlate.isNotEmpty) 'plate': paymentsPlate,
      });
      payments = (res.data['payments'] as List)
          .map((j) => PaymentRecord.fromJson(j as Map<String, dynamic>))
          .toList();
      paymentsError = null;
    } catch (e) {
      paymentsError = apiErrorMessage(e);
    }
    paymentsLoading = false;
    notifyListeners();
  }
}