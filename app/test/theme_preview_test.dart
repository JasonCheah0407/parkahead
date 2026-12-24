import 'package:app/core/app_theme.dart';
import 'package:app/widgets/countdown.dart';
import 'package:app/widgets/hero_card.dart';
import 'package:app/widgets/motion.dart';
import 'package:app/widgets/plate_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/preview.dart';

// Draws a few screens' worth of the new theme and saves a picture to build/preview/ so the look can be checked.
void main() {
  setUpAll(loadAppFonts);

  testWidgets('theme sampler', (tester) async {
    tester.view.physicalSize = const Size(390, 900) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final key = GlobalKey();

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: RepaintBoundary(
        key: key,
        child: Builder(builder: (ctx) => Scaffold(
          appBar: AppBar(title: const Text('Parking'), actions: const [Icon(Icons.notifications_outlined), SizedBox(width: 12)]),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () {},
            icon: const Icon(Icons.add),
            label: const Text('Pay parking'),
          ),
          body: ListView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              HeroCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(children: [
                      PlateBadge(plate: 'WNS3399', color: 'blue'),
                      SizedBox(width: 10),
                      Text('Car'),
                    ]),
                    const SizedBox(height: 10),
                    Text('Parked at Bandar Sunway', style: Theme.of(ctx).textTheme.titleMedium),
                    Countdown(
                      end: DateTime.now().add(const Duration(minutes: 42, seconds: 10)),
                      style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    const AnimatedProgressBar(value: 0.58, color: AppColors.ink),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(onPressed: () {}, icon: const Icon(Icons.more_time), label: const Text('Park again after this')),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(children: [PlateBadge(plate: 'VBA1204', color: 'orange'), SizedBox(width: 10), Text('Motorcycle')]),
                      const SizedBox(height: 10),
                      Row(children: [
                        const Expanded(child: Text('Not parked')),
                        FilledButton.tonal(onPressed: () {}, child: const Text('Park')),
                      ]),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(children: [
                FilledButton(onPressed: () {}, child: const Text('Pay RM 2.00')),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: () {}, child: const Text('Cancel')),
                const SizedBox(width: 8),
                TextButton(onPressed: () {}, child: const Text('Later')),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                ChoiceChip(label: const Text('Active'), selected: true, onSelected: (_) {}),
                ChoiceChip(label: const Text('Scheduled'), selected: false, onSelected: (_) {}),
                ChoiceChip(label: const Text('Expired'), selected: false, onSelected: (_) {}),
              ]),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'ALL', label: Text('All')),
                  ButtonSegment(value: 'P', label: Text('Parking')),
                  ButtonSegment(value: 'S', label: Text('Summons')),
                ],
                selected: const {'P'},
                onSelectionChanged: (_) {},
              ),
              const SizedBox(height: 12),
              SwitchListTile(value: true, onChanged: (_) {}, title: const Text('Parking started'), subtitle: const Text('When your parking session begins')),
              SwitchListTile(value: false, onChanged: (_) {}, title: const Text('Weather alerts')),
              const SizedBox(height: 8),
              const TextField(decoration: InputDecoration(labelText: 'Plate number')),
              const SizedBox(height: 12),
              Card(
                color: Theme.of(ctx).colorScheme.tertiaryContainer,
                child: const ListTile(leading: Icon(Icons.thunderstorm_outlined), title: Text('Rain likely around 4 PM')),
              ),
              const SizedBox(height: 8),
              Card(
                color: Theme.of(ctx).colorScheme.errorContainer,
                child: const ListTile(leading: Icon(Icons.gavel), title: Text('1 unpaid summons · RM 50.00')),
              ),
            ],
          ),
        )),
      ),
    ));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await savePreview(tester, key, 'theme_sampler');
    await tester.pumpWidget(const SizedBox()); // stop the countdown's timer
  });
}
