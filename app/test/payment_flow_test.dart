import 'package:app/core/app_theme.dart';
import 'package:app/models/payment_flow.dart';
import 'package:app/models/payment_method.dart';
import 'package:app/providers/demo_provider.dart';
import 'package:app/providers/settings_provider.dart';
import 'package:app/screens/driver/payment_confirmation_screen.dart';
import 'package:app/screens/driver/payment_method_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'helpers/preview.dart';

final _shot = GlobalKey();

class _Calls {
  final methods = <String>[];
  final failFlags = <bool>[];
}

/// A request that records how it was called and answers with [answers] in turn (the last repeats)
PaymentRequest _request(_Calls calls, List<PaymentOutcome> answers) {
  var i = 0;
  return PaymentRequest(
    title: 'Parking payment',
    amount: 2.0,
    summary: const [('Vehicle', 'WNS3399'), ('Zone', 'Bandar Sunway - Jalan PJS 11/15'), ('Duration', '2 hours')],
    pay: (method, {required simulateFailure}) async {
      calls.methods.add(method.code);
      calls.failFlags.add(simulateFailure);
      return answers[i < answers.length - 1 ? i++ : i];
    },
  );
}

PaymentOutcome _ok() => PaymentOutcome.success(
      receipt: PaymentReceipt(methodCode: 'boost', reference: 'PA-20261118-000123', paidAt: DateTime.utc(2026, 11, 18, 4, 30)),
      message: 'Your session is active now.',
      details: const [('Vehicle', 'WNS3399'), ('Zone', 'Bandar Sunway - Jalan PJS 11/15'), ('Ends', 'Wed, 18 Nov, 4:30 PM')],
    );

Future<({SettingsProvider settings, DemoProvider demo})> _open(
  WidgetTester tester,
  PaymentRequest request, {
  String? lastMethod,
  Size size = const Size(390, 1700),
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final settings = SettingsProvider();
  if (lastMethod != null) settings.lastPaymentMethod = lastMethod;
  final demo = DemoProvider();
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ChangeNotifierProvider<DemoProvider>.value(value: demo),
    ],
    child: RepaintBoundary(
      key: _shot,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(palette: AppPalette.cool),
        home: PaymentMethodScreen(request: request),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return (settings: settings, demo: demo);
}

Future<void> _choose(WidgetTester tester, String code) async {
  await tester.tap(find.byKey(ValueKey('method-$code')));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  group('the list of methods', () {
    test('matches the server: unique codes, three groups', () {
      final codes = kPaymentMethods.map((m) => m.code).toList();
      expect(codes.toSet().length, codes.length);
      expect(kPaymentMethods.map((m) => m.group).toSet(), PaymentGroup.values.toSet());
      expect(paymentMethodLabel('tng'), "Touch 'n Go eWallet");
      expect(paymentMethodLabel('nonsense'), isNull);
      expect(paymentMethodLabel(null), isNull);
    });
  });

  group('choosing a method', () {
    testWidgets('shows the summary, the demo notice and every method in its group', (tester) async {
      await _open(tester, _request(_Calls(), [_ok()]));
      expect(find.text('Parking payment'), findsOneWidget);
      expect(find.text('WNS3399'), findsOneWidget);
      expect(find.text('RM 2.00'), findsOneWidget);
      expect(find.textContaining('No real money is charged'), findsOneWidget);
      for (final g in PaymentGroup.values) {
        expect(find.text(paymentGroupTitle(g)), findsOneWidget);
      }
      for (final m in kPaymentMethods) {
        expect(find.byKey(ValueKey('method-${m.code}')), findsOneWidget, reason: m.label);
      }
    });

    testWidgets('nothing is chosen at first, so the button asks for a choice and is off', (tester) async {
      await _open(tester, _request(_Calls(), [_ok()]));
      final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Choose a payment method'));
      expect(button.onPressed, isNull);
    });

    testWidgets('choosing one turns the button on and names the method and amount', (tester) async {
      await _open(tester, _request(_Calls(), [_ok()]));
      await _choose(tester, 'grabpay');
      expect(find.text('Pay RM 2.00 with GrabPay'), findsOneWidget);
      await _choose(tester, 'fpx_cimb');
      expect(find.text('Pay RM 2.00 with CIMB Clicks'), findsOneWidget);
      expect(find.text('Pay RM 2.00 with GrabPay'), findsNothing);
    });

    testWidgets('the method used last time is already chosen', (tester) async {
      await _open(tester, _request(_Calls(), [_ok()]), lastMethod: 'tng');
      expect(find.text("Pay RM 2.00 with Touch 'n Go eWallet"), findsOneWidget);
    });

    testWidgets('picture of the method page', (tester) async {
      await _open(tester, _request(_Calls(), [_ok()]), lastMethod: 'grabpay');
      await savePreview(tester, _shot, 'payment_methods');
    });
  });

  group('paying', () {
    testWidgets('shows a processing step, then the confirmation with method, reference and amount', (tester) async {
      final calls = _Calls();
      final env = await _open(tester, _request(calls, [_ok()]), size: const Size(390, 1000));
      await _choose(tester, 'boost');
      await tester.tap(find.text('Pay RM 2.00 with Boost'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Contacting Boost…'), findsOneWidget); // the processing step
      expect(find.text('Choose a payment method'), findsNothing);
      await savePreview(tester, _shot, 'payment_processing');

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.byType(PaymentConfirmationScreen), findsOneWidget);
      expect(find.text('Payment successful'), findsOneWidget);
      expect(find.text('Boost'), findsOneWidget);
      expect(find.text('PA-20261118-000123'), findsOneWidget);
      expect(find.text('RM 2.00'), findsWidgets);
      expect(find.text('Your session is active now.'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.textContaining('no real money was charged'), findsOneWidget);

      expect(calls.methods, ['boost']);
      expect(calls.failFlags, [false]);
      expect(env.settings.lastPaymentMethod, 'boost'); // remembered for next time
      await savePreview(tester, _shot, 'payment_confirmation');
    });

    testWidgets('the reference can be copied', (tester) async {
      await _open(tester, _request(_Calls(), [_ok()]), size: const Size(390, 1000));
      await _choose(tester, 'boost');
      await tester.tap(find.text('Pay RM 2.00 with Boost'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Copy reference'));
      await tester.pump();
      expect(find.text('Reference copied'), findsOneWidget);
    });

    testWidgets('a failed payment shows why, and "Try again" uses the same method', (tester) async {
      final calls = _Calls();
      await _open(
        tester,
        _request(calls, [const PaymentOutcome.failure('Payment failed. Please try again.', paymentFailed: true), _ok()]),
        size: const Size(390, 1000),
      );
      await _choose(tester, 'tng');
      await tester.tap(find.text("Pay RM 2.00 with Touch 'n Go eWallet"));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.text('Payment failed'), findsOneWidget);
      expect(find.text('Payment failed. Please try again.'), findsOneWidget);
      expect(find.text('Choose another method'), findsOneWidget);
      await savePreview(tester, _shot, 'payment_failed');

      await tester.tap(find.textContaining('Try again with'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(calls.methods, ['tng', 'tng']);
      expect(find.text('Payment successful'), findsOneWidget);
    });

    testWidgets('"Choose another method" goes back to the list with the old choice still marked', (tester) async {
      final calls = _Calls();
      await _open(tester, _request(calls, [const PaymentOutcome.failure('Payment failed. Please try again.', paymentFailed: true)]),
          size: const Size(390, 1700));
      await _choose(tester, 'shopeepay');
      await tester.tap(find.text('Pay RM 2.00 with ShopeePay'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose another method'));
      await tester.pumpAndSettle();
      expect(find.text('Pay RM 2.00 with ShopeePay'), findsOneWidget);
      await _choose(tester, 'card');
      expect(find.text('Pay RM 2.00 with Debit or credit card'), findsOneWidget);
    });

    testWidgets('a problem that is not about payment offers going back to change the booking, not retrying', (tester) async {
      await _open(
        tester,
        _request(_Calls(), [const PaymentOutcome.failure('This vehicle already has a session that overlaps that time')]),
        size: const Size(390, 1000),
      );
      await _choose(tester, 'boost');
      await tester.tap(find.text('Pay RM 2.00 with Boost'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('This vehicle already has a session that overlaps that time'), findsOneWidget);
      expect(find.textContaining('Try again with'), findsNothing);
      expect(find.text('Back to change it'), findsOneWidget);
    });

    testWidgets('"Make the next payment fail" from the demo tools is used for one payment only', (tester) async {
      final calls = _Calls();
      final env = await _open(
        tester,
        _request(calls, [const PaymentOutcome.failure('Payment failed. Please try again.', paymentFailed: true), _ok()]),
        size: const Size(390, 1000),
      );
      env.demo.setFailNextPayment(true);
      await _choose(tester, 'boost');
      await tester.tap(find.text('Pay RM 2.00 with Boost'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(calls.failFlags, [true]);
      expect(env.demo.failNextPayment, isFalse); // used up

      await tester.tap(find.textContaining('Try again with'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(calls.failFlags, [true, false]);
    });
  });

  group('confirmation page', () {
    testWidgets('says "Not recorded" for a payment with no method', (tester) async {
      tester.view.physicalSize = const Size(390, 900) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(palette: AppPalette.cool),
        home: PaymentConfirmationScreen(
          receipt: PaymentReceipt(methodCode: null, reference: 'PA-20261118-000999', paidAt: DateTime.utc(2026, 11, 18, 4, 30)),
          amount: 50,
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Not recorded'), findsOneWidget);
      expect(find.text('RM 50.00'), findsWidgets);
    });
  });
}
