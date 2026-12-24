import 'dart:convert';
import 'dart:typed_data';

import 'package:app/core/api_client.dart';
import 'package:app/core/app_theme.dart';
import 'package:app/core/format.dart';
import 'package:app/models/vehicle.dart';
import 'package:app/providers/demo_provider.dart';
import 'package:app/providers/sessions_provider.dart';
import 'package:app/providers/settings_provider.dart';
import 'package:app/providers/vehicles_provider.dart';
import 'package:app/screens/driver/payment_method_screen.dart';
import 'package:app/screens/driver/schedule_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers GET /zones with one zone (08:00 to 18:30, RM 2 an hour) and nothing else
class _FakeApi implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final body = jsonEncode({
      'zones': [
        {
          'id': 1,
          'name': 'Jalan PJS 11/15',
          'latitude': 3.07,
          'longitude': 101.6,
          'rate_per_hour': 2,
          'start_time': '08:00',
          'end_time': '18:30',
        }
      ]
    });
    return ResponseBody.fromString(body, 200, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

/// Makes "now" read as [hh]:[mm] Malaysia time on Monday 14 Dec 2026
void _setClock(int hh, int mm) {
  final target = DateTime.utc(2026, 12, 14, hh, mm).subtract(const Duration(hours: 8));
  demoClockOffset = target.difference(DateTime.now().toUtc());
}

Future<void> _open(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 1100) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final vehicles = VehiclesProvider()..vehicles = const [Vehicle(id: 1, plateNumber: 'WNS3399', vehicleType: 'Car')];
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<VehiclesProvider>.value(value: vehicles),
      ChangeNotifierProvider(create: (_) => SessionsProvider()),
      ChangeNotifierProvider(create: (_) => SettingsProvider()),
      ChangeNotifierProvider(create: (_) => DemoProvider()),
    ],
    child: MaterialApp(theme: buildAppTheme(), home: const ScheduleScreen(initialZoneId: 1)),
  ));
  await tester.pumpAndSettle();
}

Future<void> _plus(WidgetTester tester, int times) async {
  for (var i = 0; i < times; i++) {
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
  }
}

void main() {
  setUp(() {
    final dio = ApiClient.instance.dio;
    dio.interceptors.clear(); // the token lookup needs the phone's secure storage
    dio.httpClientAdapter = _FakeApi();
  });
  tearDown(() => demoClockOffset = Duration.zero);

  testWidgets('a normal booking shows no error and can go to payment', (tester) async {
    _setClock(10, 0);
    await _open(tester);
    expect(find.byKey(const Key('time-error')), findsNothing);
    expect(find.text('Pay RM 2.00'), findsOneWidget);

    await tester.tap(find.text('Pay RM 2.00'));
    await tester.pumpAndSettle();
    expect(find.byType(PaymentMethodScreen), findsOneWidget);
  });

  testWidgets('a duration that runs past closing is explained here, before any payment page', (tester) async {
    _setClock(10, 0);
    await _open(tester);
    await _plus(tester, 16); // 60 min + 8 hours = 9 hours, ending at 19:00

    expect(find.byKey(const Key('time-error')), findsOneWidget);
    expect(find.textContaining('run past closing time (18:30)'), findsOneWidget);
    expect(find.textContaining('8h 30min'), findsOneWidget);
    expect(find.text('Choose a valid time to continue'), findsOneWidget);

    // The button is switched off, so the payment methods page cannot be reached
    await tester.tap(find.text('Choose a valid time to continue'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(PaymentMethodScreen), findsNothing);

    // Shortening to what fits clears the message and turns the button back on
    await tester.tap(find.byIcon(Icons.remove));
    await tester.pump();
    expect(find.byKey(const Key('time-error')), findsNothing);
    expect(find.textContaining('Pay RM'), findsOneWidget);
  });

  testWidgets('very close to closing time says so', (tester) async {
    _setClock(18, 20);
    await _open(tester);
    expect(find.textContaining('Too close to closing time (18:30)'), findsOneWidget);
    expect(find.text('Choose a valid time to continue'), findsOneWidget);
  });

  testWidgets('shortly before closing, the longest booking that fits is suggested', (tester) async {
    _setClock(18, 0);
    await _open(tester); // 60 minutes from 18:00 would end at 19:00
    expect(find.textContaining('The most you can book from this start is 30 min'), findsOneWidget);
  });
}
