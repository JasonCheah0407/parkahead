import 'package:app/core/app_theme.dart';
import 'package:app/models/lookup_result.dart';
import 'package:app/providers/auth_provider.dart';
import 'package:app/screens/auth/login_screen.dart';
import 'package:app/screens/officer/check_screen.dart';
import 'package:app/widgets/app_logo.dart';
import 'package:app/widgets/skeleton.dart';
import 'package:app/widgets/weather_glyph.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'helpers/preview.dart';

LookupResult _result(String status) => LookupResult(
      plateNumber: 'WNS3399',
      zoneId: 1,
      zoneName: 'Bandar Sunway - Jalan PJS 11/15',
      zoneStart: '08:00',
      zoneEnd: '18:30',
      registered: true,
      vehicleType: 'Car',
      chargingNow: status != 'FREE_PERIOD',
      status: status,
      activeSession: status == 'VALID'
          ? SessionInfo(
              id: 1,
              status: 'ACTIVE',
              startsAt: DateTime.now().subtract(const Duration(minutes: 20)),
              endsAt: DateTime.now().add(const Duration(minutes: 40)))
          : null,
      upcomingSession: null,
      lastExpiredSession: null,
      unpaidSummonsCount: status == 'NOT_PAID' ? 1 : 0,
    );

Future<void> _pump(WidgetTester tester, Widget home, {Size size = const Size(390, 800)}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    home: home,
  ));
}

void main() {
  setUpAll(loadAppFonts);

  group('Login screen', () {
    Widget screen() => ChangeNotifierProvider(create: (_) => AuthProvider(), child: const LoginScreen());

    testWidgets('shows the logo, the name and both fields', (tester) async {
      await _pump(tester, screen());
      await tester.pumpAndSettle();
      expect(find.byType(AppLogo), findsOneWidget);
      expect(find.text('ParkAhead'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Email'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Password'), findsOneWidget);
      expect(find.text('Log in'), findsOneWidget);
    });

    testWidgets('empty submit shows the validation messages', (tester) async {
      await _pump(tester, screen());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);
    });

    testWidgets('picture', (tester) async {
      final key = GlobalKey();
      await _pump(tester, RepaintBoundary(key: key, child: screen()));
      await tester.pumpAndSettle();
      await savePreview(tester, key, 'login');
    });
  });

  group('Officer result card', () {
    Widget card(String s) => Scaffold(
          body: ListView(padding: const EdgeInsets.all(16), children: [
            LookupResultCard(result: _result(s), issuing: false, onIssue: () {}),
          ]),
        );

    for (final c in const [
      ('VALID', 'Valid payment'),
      ('NOT_PAID', 'No valid payment'),
      ('FREE_PERIOD', 'Not chargeable right now'),
    ]) {
      testWidgets('${c.$1} says "${c.$2}"', (tester) async {
        await _pump(tester, card(c.$1));
        await tester.pumpAndSettle();
        expect(find.text(c.$2), findsOneWidget);
        expect(find.text('Issue summons'), findsOneWidget);
      });
    }

    testWidgets('pictures', (tester) async {
      final key = GlobalKey();
      await _pump(
        tester,
        RepaintBoundary(
          key: key,
          child: Scaffold(
            body: ListView(
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                for (final s in ['VALID', 'NOT_PAID', 'FREE_PERIOD'])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: LookupResultCard(result: _result(s), issuing: false, onIssue: () {}),
                  ),
              ],
            ),
          ),
        ),
        size: const Size(390, 1250),
      );
      await tester.pumpAndSettle();
      await savePreview(tester, key, 'check_results');
    });
  });

  group('Loading placeholders and weather icons', () {
    testWidgets('skeletons build and keep shimmering', (tester) async {
      await _pump(tester, const Scaffold(body: Column(children: [SkeletonCard(), SkeletonRows(count: 2)])));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SkeletonCard), findsOneWidget);
      expect(find.byType(SkeletonRows), findsOneWidget);
      await tester.pumpWidget(const SizedBox()); // stop the repeating animation
    });

    testWidgets('every weather group draws without errors', (tester) async {
      for (final code in [211, 500, 600, 701, 800, 803]) {
        await _pump(tester, Scaffold(body: Center(child: WeatherGlyph(code: code, size: 60, color: Colors.black))));
        await tester.pump(const Duration(milliseconds: 700));
        expect(find.byType(WeatherGlyph), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('pictures', (tester) async {
      final key = GlobalKey();
      await _pump(
        tester,
        RepaintBoundary(
          key: key,
          child: Scaffold(
            body: Center(
              child: Wrap(spacing: 24, runSpacing: 24, children: [
                for (final code in [800, 803, 501, 211, 600, 701])
                  WeatherGlyph(code: code, size: 56, color: AppColors.ink),
              ]),
            ),
          ),
        ),
        size: const Size(390, 200),
      );
      await tester.pump(const Duration(milliseconds: 1500));
      await savePreview(tester, key, 'weather_glyphs');
      await tester.pumpWidget(const SizedBox());
    });
  });
}
