import 'package:app/core/app_theme.dart';
import 'package:app/widgets/hero_card.dart';
import 'package:app/widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/preview.dart';

void main() {
  setUpAll(loadAppFonts);

  group('palettes', () {
    test('the driver palette uses the cool background #E8EFEF everywhere a page is painted', () {
      final t = buildAppTheme(palette: AppPalette.cool);
      expect(t.scaffoldBackgroundColor, const Color(0xFFE8EFEF));
      expect(t.canvasColor, const Color(0xFFE8EFEF));
      expect(t.appBarTheme.backgroundColor, const Color(0xFFE8EFEF));
      expect(t.colorScheme.surface, const Color(0xFFE8EFEF));
    });

    test('the officer palette keeps the warm cream', () {
      final t = buildAppTheme(palette: AppPalette.warm);
      expect(t.scaffoldBackgroundColor, AppColors.cream);
      expect(t.appBarTheme.backgroundColor, AppColors.cream);
    });

    test('the default theme is the warm one', () {
      expect(buildAppTheme().scaffoldBackgroundColor, AppColors.cream);
    });

    test('cards stay lighter than the page, so they still stand out', () {
      for (final p in [AppPalette.cool, AppPalette.warm]) {
        expect(p.card.computeLuminance(), greaterThan(p.background.computeLuminance()));
        expect(p.line.computeLuminance(), lessThan(p.background.computeLuminance()));
      }
    });

    test('navy text stays readable on the cool background and its cards', () {
      double ratio(Color a, Color b) {
        final l1 = a.computeLuminance() + 0.05, l2 = b.computeLuminance() + 0.05;
        return l1 > l2 ? l1 / l2 : l2 / l1;
      }

      expect(ratio(AppColors.ink, AppPalette.cool.background), greaterThan(7));
      expect(ratio(AppColors.ink, AppPalette.cool.card), greaterThan(7));
      expect(ratio(AppColors.muted, AppPalette.cool.background), greaterThan(4.5));
    });

    testWidgets('cards and skeletons take their colour from the theme', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(palette: AppPalette.cool),
        home: const Scaffold(body: Column(children: [Card(child: SizedBox(height: 20, width: 20)), SkeletonCard()])),
      ));
      final card = tester.widget<Card>(find.byType(Card));
      expect(card.color ?? Theme.of(tester.element(find.byType(Card))).cardTheme.color, AppPalette.cool.card);
      await tester.pumpWidget(const SizedBox());
    });

    test('the floating action button ("Pay parking") is the action blue with readable navy text', () {
      final fab = buildAppTheme(palette: AppPalette.cool).floatingActionButtonTheme;
      expect(fab.backgroundColor, AppColors.action);
      expect(fab.foregroundColor, AppColors.ink);
      double lum(Color c) => c.computeLuminance() + 0.05;
      final ratio = lum(AppColors.action) / lum(AppColors.ink);
      expect(ratio, greaterThan(4.5));
    });

    testWidgets('picture of the Pay parking button on the driver background', (tester) async {
      tester.view.physicalSize = const Size(390, 260) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(palette: AppPalette.cool),
        home: RepaintBoundary(
          key: key,
          child: Scaffold(
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () {},
              icon: const Icon(Icons.add),
              label: const Text('Pay parking'),
            ),
            body: const Align(
              alignment: Alignment.topLeft,
              child: Padding(padding: EdgeInsets.all(16), child: Card(child: Padding(padding: EdgeInsets.all(20), child: Text('Parking card')))),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await savePreview(tester, key, 'pay_parking_button');
    });

    testWidgets('picture of the driver look', (tester) async {
      tester.view.physicalSize = const Size(390, 520) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(palette: AppPalette.cool),
        home: RepaintBoundary(
          key: key,
          child: Scaffold(
            appBar: AppBar(title: const Text('Parking')),
            body: ListView(
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                const HeroCard(
                  child: Text('Parked at Bandar Sunway', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                ),
                const Card(
                  child: Padding(padding: EdgeInsets.all(18), child: Text('Not parked')),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  ChoiceChip(label: const Text('Active'), selected: true, onSelected: (_) {}),
                  ChoiceChip(label: const Text('Scheduled'), selected: false, onSelected: (_) {}),
                ]),
                const SizedBox(height: 8),
                SwitchListTile(value: false, onChanged: (_) {}, title: const Text('Weather alerts')),
                const TextField(decoration: InputDecoration(labelText: 'Plate number')),
                const SizedBox(height: 12),
                FilledButton(onPressed: () {}, child: const Text('Pay RM 2.00')),
              ],
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await savePreview(tester, key, 'driver_palette');
    });
  });
}
