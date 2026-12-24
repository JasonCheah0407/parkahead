import 'package:app/core/api_client.dart';
import 'package:app/core/app_theme.dart';
import 'package:app/models/app_user.dart';
import 'package:app/providers/auth_provider.dart';
import 'package:app/screens/auth/forgot_password_screen.dart';
import 'package:app/screens/auth/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'helpers/preview.dart';

/// Stands in for the server so the screens can be tried without one
class FakeAuth extends AuthProvider {
  String? requestError; // what requestPasswordReset answers with (null = success)
  String? resetError;
  final requested = <String>[];
  final resets = <List<String>>[]; // [email, code, password]

  @override
  Future<String?> requestPasswordReset(String email) async {
    requested.add(email);
    return requestError;
  }

  @override
  Future<String?> resetPassword(String email, String code, String newPassword) async {
    resets.add([email, code, newPassword]);
    return resetError;
  }
}

final _shot = GlobalKey(); // for the test pictures

Future<FakeAuth> _openLogin(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 900) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final auth = FakeAuth();
  await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
    value: auth,
    child: RepaintBoundary(
      key: _shot,
      child: MaterialApp(theme: buildAppTheme(palette: AppPalette.cool), home: const LoginScreen()),
    ),
  ));
  await tester.pumpAndSettle();
  return auth;
}

Future<void> _goToForgot(WidgetTester tester, {String typedEmail = ''}) async {
  if (typedEmail.isNotEmpty) await tester.enterText(find.widgetWithText(TextFormField, 'Email'), typedEmail);
  await tester.tap(find.text('Forgot password?'));
  await tester.pumpAndSettle();
}

Future<void> _goToReset(WidgetTester tester, FakeAuth auth, {String email = 'jason@test.com'}) async {
  await _goToForgot(tester, typedEmail: email);
  await tester.tap(find.text('Send code'));
  await tester.pumpAndSettle();
  expect(auth.requested, [email]);
}

void main() {
  setUpAll(loadAppFonts);

  group('Forgot password', () {
    testWidgets('the login screen has the link, and it carries the typed email over', (tester) async {
      await _openLogin(tester);
      await _goToForgot(tester, typedEmail: 'jason@test.com');
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      final field = tester.widget<TextFormField>(find.widgetWithText(TextFormField, 'Email'));
      expect(field.controller!.text, 'jason@test.com');
    });

    testWidgets('an invalid email is stopped before anything is sent', (tester) async {
      final auth = await _openLogin(tester);
      await _goToForgot(tester, typedEmail: 'nope');
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email'), findsOneWidget);
      expect(auth.requested, isEmpty);
    });

    testWidgets('a server error is shown and the user stays on the page', (tester) async {
      final auth = await _openLogin(tester);
      auth.requestError = 'Too many reset requests. Try again in an hour.';
      await _goToForgot(tester, typedEmail: 'jason@test.com');
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();
      expect(find.text('Too many reset requests. Try again in an hour.'), findsOneWidget);
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    });

    testWidgets('sending moves on to the code screen, which names the email', (tester) async {
      final auth = await _openLogin(tester);
      await _goToReset(tester, auth);
      expect(find.text('Set a new password'), findsOneWidget);
      expect(find.textContaining('jason@test.com'), findsOneWidget);
    });

    testWidgets('"I already have a code" skips sending', (tester) async {
      final auth = await _openLogin(tester);
      await _goToForgot(tester, typedEmail: 'jason@test.com');
      await tester.tap(find.text('I already have a code'));
      await tester.pumpAndSettle();
      expect(find.text('Set a new password'), findsOneWidget);
      expect(auth.requested, isEmpty);
    });
  });

  group('Set a new password', () {
    testWidgets('the code box takes digits only, at most six', (tester) async {
      final auth = await _openLogin(tester);
      await _goToReset(tester, auth);
      await tester.enterText(find.widgetWithText(TextFormField, '6-digit code'), '12ab34567890');
      final field = tester.widget<TextFormField>(find.widgetWithText(TextFormField, '6-digit code'));
      expect(field.controller!.text, '123456');
    });

    testWidgets('missing or mismatched input is stopped with a message', (tester) async {
      final auth = await _openLogin(tester);
      await _goToReset(tester, auth);
      await tester.tap(find.text('Reset password'));
      await tester.pumpAndSettle();
      expect(find.text('Enter the 6-digit code'), findsOneWidget);
      expect(find.text('Password must be at least 8 characters'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, '6-digit code'), '123456');
      await tester.enterText(find.widgetWithText(TextFormField, 'New password'), 'Brand-New-1');
      await tester.enterText(find.widgetWithText(TextFormField, 'Confirm new password'), 'different');
      await tester.tap(find.text('Reset password'));
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match'), findsOneWidget);
      expect(auth.resets, isEmpty);
    });

    testWidgets('a wrong code shows the server message and nothing changes screen', (tester) async {
      final auth = await _openLogin(tester);
      auth.resetError = 'That code is not valid or has expired. Request a new one.';
      await _goToReset(tester, auth);
      await tester.enterText(find.widgetWithText(TextFormField, '6-digit code'), '123456');
      await tester.enterText(find.widgetWithText(TextFormField, 'New password'), 'Brand-New-1');
      await tester.enterText(find.widgetWithText(TextFormField, 'Confirm new password'), 'Brand-New-1');
      await tester.tap(find.text('Reset password'));
      await tester.pumpAndSettle();
      expect(find.text('That code is not valid or has expired. Request a new one.'), findsOneWidget);
      expect(find.text('Set a new password'), findsOneWidget);
    });

    testWidgets('success sends the right values, goes back to login and says so', (tester) async {
      final auth = await _openLogin(tester);
      await _goToReset(tester, auth);
      await tester.enterText(find.widgetWithText(TextFormField, '6-digit code'), '482913');
      await tester.enterText(find.widgetWithText(TextFormField, 'New password'), 'Brand-New-1');
      await tester.enterText(find.widgetWithText(TextFormField, 'Confirm new password'), 'Brand-New-1');
      await tester.tap(find.text('Reset password'));
      await tester.pumpAndSettle();

      expect(auth.resets, [
        ['jason@test.com', '482913', 'Brand-New-1']
      ]);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Password changed. Please log in with your new password.'), findsOneWidget);
    });

    testWidgets('"send a new code" waits a minute, then works', (tester) async {
      final auth = await _openLogin(tester);
      await _goToReset(tester, auth);
      expect(find.textContaining('Send a new code in'), findsOneWidget);
      // still counting: pressing it does nothing
      await tester.tap(find.textContaining('Send a new code in'), warnIfMissed: false);
      await tester.pump();
      expect(auth.requested, hasLength(1));

      await tester.pump(const Duration(seconds: 61));
      expect(find.text('Send a new code'), findsOneWidget);
      await tester.tap(find.text('Send a new code'));
      await tester.pump();
      expect(auth.requested, hasLength(2));
      expect(find.textContaining('A new code is on its way'), findsOneWidget);
      await tester.pump(const Duration(seconds: 61)); // let the restarted countdown finish
    });

    testWidgets('picture', (tester) async {
      final auth = await _openLogin(tester);
      await _goToReset(tester, auth);
      await tester.enterText(find.widgetWithText(TextFormField, '6-digit code'), '482913');
      await tester.pump(const Duration(seconds: 3));
      await savePreview(tester, _shot, 'reset_password');
    });
  });

  group('Login that is no longer valid', () {
    test('the server rejecting our saved login sends the user back to login', () {
      final auth = AuthProvider();
      auth.user = AppUser(id: 1, name: 'Jason', email: 'j@test.com', role: 'driver');
      var notified = 0;
      auth.addListener(() => notified++);
      ApiClient.instance.onUnauthorized!();
      expect(auth.user, isNull);
      expect(notified, 1);
    });

    test('nothing happens if nobody is logged in', () {
      final auth = AuthProvider();
      var notified = 0;
      auth.addListener(() => notified++);
      ApiClient.instance.onUnauthorized!();
      expect(notified, 0);
    });
  });
}

