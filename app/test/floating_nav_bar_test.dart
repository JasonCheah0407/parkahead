import 'package:app/core/app_theme.dart';
import 'package:app/widgets/floating_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/preview.dart';

const _items = [
  NavItem(icon: Icons.home_rounded, label: 'Home'),
  NavItem(icon: Icons.local_parking_rounded, label: 'Parking'),
  NavItem(icon: Icons.gavel_rounded, label: 'Summons', badge: 2),
  NavItem(icon: Icons.receipt_long_rounded, label: 'History'),
];

// A bar wired to a real PageView, the way the app uses it
class _Harness extends StatefulWidget {
  final int initial;
  final void Function(int)? onTapped;
  const _Harness({super.key, this.initial = 0, this.onTapped});

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late final PageController controller = PageController(initialPage: widget.initial);
  late int tab = widget.initial;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: controller,
        onPageChanged: (i) => setState(() => tab = i),
        children: [for (final i in _items) Center(child: Text(i.label))],
      ),
      bottomNavigationBar: FloatingNavBar(
        controller: controller,
        currentIndex: tab,
        items: _items,
        onTap: (i) {
          widget.onTapped?.call(i);
          controller.animateToPage(i, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
        },
      ),
    );
  }
}

Future<void> _pump(WidgetTester tester, Widget child, {Size size = const Size(390, 300)}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), home: child));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  group('FloatingNavBar', () {
    testWidgets('only the chosen item shows its name', (tester) async {
      await _pump(tester, const _Harness());
      // the label text inside the bar (the page body also says "Home", so look inside the bar)
      final bar = find.byType(FloatingNavBar);
      expect(find.descendant(of: bar, matching: find.text('Home')), findsOneWidget);
      final homeOpacity = tester.widget<Opacity>(
          find.ancestor(of: find.descendant(of: bar, matching: find.text('Parking')), matching: find.byType(Opacity)));
      expect(homeOpacity.opacity, 0);
      final chosen = tester.widget<Opacity>(
          find.ancestor(of: find.descendant(of: bar, matching: find.text('Home')), matching: find.byType(Opacity)));
      expect(chosen.opacity, 1);
    });

    testWidgets('tapping an item reports it and the chip moves there', (tester) async {
      int? tapped;
      await _pump(tester, _Harness(onTapped: (i) => tapped = i));
      await tester.tap(find.byTooltip('Parking'));
      await tester.pumpAndSettle();
      expect(tapped, 1);
      final bar = find.byType(FloatingNavBar);
      final parking = tester.widget<Opacity>(
          find.ancestor(of: find.descendant(of: bar, matching: find.text('Parking')), matching: find.byType(Opacity)));
      expect(parking.opacity, 1);
      final home = tester.widget<Opacity>(
          find.ancestor(of: find.descendant(of: bar, matching: find.text('Home')), matching: find.byType(Opacity)));
      expect(home.opacity, 0);
    });

    testWidgets('while swiping, two neighbouring items are each partly chosen', (tester) async {
      await _pump(tester, const _Harness());
      final g = await tester.startGesture(const Offset(200, 100));
      await g.moveBy(const Offset(-150, 0)); // roughly 40% of the way to the next page
      await tester.pump();
      final bar = find.byType(FloatingNavBar);
      double opacityOf(String label) => tester
          .widget<Opacity>(find.ancestor(of: find.descendant(of: bar, matching: find.text(label)), matching: find.byType(Opacity)))
          .opacity;
      expect(opacityOf('Home'), inExclusiveRange(0.0, 1.0));
      expect(opacityOf('Parking'), inExclusiveRange(0.0, 1.0));
      expect(opacityOf('Summons'), 0);
      await g.up();
      await tester.pumpAndSettle();
    });

    testWidgets('shows the unread count on an item', (tester) async {
      await _pump(tester, const _Harness());
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('previews', (tester) async {
      final key = GlobalKey();
      Widget framed(int page) => RepaintBoundary(
            key: key,
            child: Container(
              color: AppColors.cream,
              padding: const EdgeInsets.only(top: 24),
              child: SizedBox(height: 110, child: _Harness(key: ValueKey(page), initial: page)),
            ),
          );
      for (final p in [0, 2]) {
        await _pump(tester, Scaffold(body: Align(alignment: Alignment.bottomCenter, child: framed(p))), size: const Size(390, 140));
        await savePreview(tester, key, 'nav_bar_page$p');
      }
    });
  });
}
