import 'package:app/core/app_theme.dart';
import 'package:app/core/format.dart';
import 'package:app/widgets/countdown.dart';
import 'package:app/widgets/motion.dart';
import 'package:app/widgets/press_scale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child, {bool reduceMotion = false}) => MaterialApp(
      theme: buildAppTheme(),
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: c!,
      ),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  group('RiseIn', () {
    testWidgets('starts hidden, then is fully visible and in place', (tester) async {
      await tester.pumpWidget(_app(const RiseIn(index: 3, child: Text('hello'))));
      final start = tester.widget<Opacity>(find.ancestor(of: find.text('hello'), matching: find.byType(Opacity)).first);
      expect(start.opacity, 0);

      await tester.pumpAndSettle();
      final end = tester.widget<Opacity>(find.ancestor(of: find.text('hello'), matching: find.byType(Opacity)).first);
      expect(end.opacity, 1);
    });

    testWidgets('later items start later than earlier ones', (tester) async {
      await tester.pumpWidget(_app(const Column(
        mainAxisSize: MainAxisSize.min,
        children: [RiseIn(index: 0, child: Text('first')), RiseIn(index: 5, child: Text('later'))],
      )));
      await tester.pump(const Duration(milliseconds: 300));
      double opacityOf(String t) =>
          tester.widget<Opacity>(find.ancestor(of: find.text(t), matching: find.byType(Opacity)).first).opacity;
      expect(opacityOf('first'), greaterThan(opacityOf('later')));
      await tester.pumpAndSettle();
    });

    testWidgets('with "reduce animations" on, it is just the child', (tester) async {
      await tester.pumpWidget(_app(const RiseIn(index: 5, child: Text('hello')), reduceMotion: true));
      expect(find.text('hello'), findsOneWidget);
      expect(find.ancestor(of: find.text('hello'), matching: find.byType(Opacity)), findsNothing);
    });
  });

  group('AnimatedNumber', () {
    testWidgets('counts up to its value', (tester) async {
      await tester.pumpWidget(_app(AnimatedNumber(value: 42, format: (v) => v.round().toString())));
      await tester.pump();
      expect(find.text('0'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('42'), findsOneWidget);
    });

    testWidgets('shows the final number straight away when animations are off', (tester) async {
      await tester.pumpWidget(
          _app(AnimatedNumber(value: 42, format: (v) => v.round().toString()), reduceMotion: true));
      await tester.pump();
      expect(find.text('42'), findsOneWidget);
    });
  });

  group('AnimatedProgressBar', () {
    testWidgets('fills to the value', (tester) async {
      await tester.pumpWidget(_app(const SizedBox(width: 200, child: AnimatedProgressBar(value: 0.6, color: AppColors.ink))));
      await tester.pumpAndSettle();
      final bar = tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
      expect(bar.value, closeTo(0.6, 0.001));
    });
  });

  group('PressScale', () {
    testWidgets('squishes while pressed and returns, without stealing the tap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_app(PressScale(
        child: ElevatedButton(onPressed: () => taps++, child: const Text('go')),
      )));
      double scale() => tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;
      expect(scale(), 1);

      final g = await tester.startGesture(tester.getCenter(find.text('go')));
      await tester.pump();
      expect(scale(), lessThan(1));
      await g.up();
      await tester.pumpAndSettle();
      expect(scale(), 1);
      expect(taps, 1); // the button still got its tap
    });
  });

  group('Countdown', () {
    setUp(() => demoClockOffset = Duration.zero);

    testWidgets('pulses when little time is left, and not otherwise', (tester) async {
      await tester.pumpWidget(_app(Countdown(
        end: DateTime.now().add(const Duration(minutes: 3)),
        pulseBelow: const Duration(minutes: 10),
      )));
      await tester.pump(const Duration(milliseconds: 450));
      final scaling = tester.widget<ScaleTransition>(find.descendant(of: find.byType(Countdown), matching: find.byType(ScaleTransition))).scale.value;
      expect(scaling, greaterThan(1));

      await tester.pumpWidget(_app(Countdown(
        end: DateTime.now().add(const Duration(minutes: 30)),
        pulseBelow: const Duration(minutes: 10),
      )));
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.widget<ScaleTransition>(find.descendant(of: find.byType(Countdown), matching: find.byType(ScaleTransition))).scale.value, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('follows the demo clock offset', (tester) async {
      demoClockOffset = const Duration(minutes: 55); // an hour left becomes five minutes
      await tester.pumpWidget(_app(Countdown(end: DateTime.now().add(const Duration(minutes: 60)))));
      expect(find.textContaining('00:04:'), findsOneWidget);
      demoClockOffset = Duration.zero;
      await tester.pumpWidget(const SizedBox());
    });
  });
}
