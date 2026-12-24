import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../models/my_payment.dart';
import '../../models/parking_session.dart';
import '../../providers/auth_provider.dart';
import '../../providers/my_payments_provider.dart';
import '../../providers/my_summons_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/sessions_provider.dart';
import '../../widgets/clock_header.dart';
import '../../core/app_theme.dart';
import '../../widgets/countdown.dart';
import '../../widgets/hero_card.dart';
import '../../widgets/motion.dart';
import '../../widgets/press_scale.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/plate_badge.dart';
import '../../widgets/zone_weather_card.dart';
import 'schedule_screen.dart';

/// Tab indexes in DriverHome, so shortcuts here can switch tabs
class DriverTab {
  static const home = 0;
  static const parking = 1; // vehicles and their parking, together
  static const summons = 2;
  static const history = 3;
  static const alerts = 4; // opened from the bell, not a bottom-bar tab
}

class HomeScreen extends StatefulWidget {
  final void Function(int tab) onNavigate;
  const HomeScreen({super.key, required this.onNavigate});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _warnMinutes = 10;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Keep the active-parking card and its colour fresh
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      context.read<SessionsProvider>().load(silent: true);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    await Future.wait([
      context.read<SessionsProvider>().load(silent: true),
      context.read<MySummonsProvider>().load(silent: true),
      context.read<MyPaymentsProvider>().load(silent: true),
      context.read<NotificationsProvider>().load(silent: true),
    ]);
  }

  void _open(Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  String _greeting() {
    final h = nowMy().hour;
    return h < 12 ? 'Good morning' : (h < 18 ? 'Good afternoon' : 'Good evening');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = context.watch<AuthProvider>().user;
    final sessions = context.watch<SessionsProvider>();
    final summons = context.watch<MySummonsProvider>();
    final notes = context.watch<NotificationsProvider>();
    final payments = context.watch<MyPaymentsProvider>();

    final current = sessions.current;
    final active = current.where((s) => s.status == 'ACTIVE').firstOrNull;
    final upcoming = current.where((s) => s.status == 'SCHEDULED').firstOrNull;
    final firstName = (user?.name ?? '').split(' ').first;

    // Unread rain/storm alert from the last 3 hours
    final weather = notes.items
        .where((n) =>
            (n.type == 'weather_alert' || n.type == 'weather') &&
            !n.isRead &&
            DateTime.now().difference(n.createdAt).inHours < 3)
        .firstOrNull;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          RiseIn(
            index: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(firstName.isEmpty ? _greeting() : '${_greeting()}, $firstName',
                    style: theme.textTheme.titleMedium),
                const ClockHeader(showStatus: false),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (summons.unpaidCount > 0)
            RiseIn(
              index: 1,
              child: _AlertBanner(
                icon: Icons.gavel,
                color: theme.colorScheme.errorContainer,
                onColor: theme.colorScheme.onErrorContainer,
                text: summons.unpaidCount == 1
                    ? '1 unpaid summons · ${fmtMoney(summons.unpaidTotal)}'
                    : '${summons.unpaidCount} unpaid summonses · ${fmtMoney(summons.unpaidTotal)}',
                action: 'Pay',
                onTap: () => widget.onNavigate(DriverTab.summons),
              ),
            ),
          if (weather != null)
            RiseIn(
              index: 1,
              child: _AlertBanner(
                icon: Icons.thunderstorm_outlined,
                color: theme.colorScheme.tertiaryContainer,
                onColor: theme.colorScheme.onTertiaryContainer,
                text: weather.body,
                action: 'View',
                onTap: () => widget.onNavigate(DriverTab.alerts),
              ),
            ),

          if (active != null)
            RiseIn(
              index: 2,
              child: _ActiveCard(
                session: active,
                warnMinutes: _warnMinutes,
                onExtend: () => _open(ScheduleScreen(
                  initialVehicleId: active.vehicleId,
                  initialZoneId: active.zoneId,
                  initialStart: toMy(active.plannedEnd),
                )),
              ),
            )
          else if (upcoming != null)
            RiseIn(index: 2, child: _UpcomingCard(session: upcoming))
          else if (sessions.loading && sessions.sessions.isEmpty)
            const SkeletonCard(height: 190)
          else
            RiseIn(
              index: 2,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Icon(Icons.local_parking, size: 48, color: theme.colorScheme.primary),
                      const SizedBox(height: 8),
                      Text('Not parked right now', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        icon: const Icon(Icons.add),
                        label: const Text('Park now'),
                        onPressed: () => _open(const ScheduleScreen()),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Weather where the driver is parked (or will be parked next)
          if (active != null || upcoming != null) ...[
            const SizedBox(height: 12),
            RiseIn(
              index: 3,
              child: ZoneWeatherCard(
                zoneId: (active ?? upcoming)!.zoneId,
                zoneName: (active ?? upcoming)!.zoneName,
                parkedNow: active != null,
              ),
            ),
          ],

          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(child: Text('Recent activity', style: theme.textTheme.titleMedium)),
              TextButton(
                onPressed: () => widget.onNavigate(DriverTab.history),
                child: const Text('See all'),
              ),
            ],
          ),
          if (payments.payments.isEmpty && payments.loading)
            const SkeletonRows(count: 2)
          else if (payments.payments.isEmpty)
            RiseIn(
              index: 4,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    payments.loading ? 'Loading…' : 'No activity yet. Your payments will show up here.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ),
            )
          else
            RiseIn(
              index: 4,
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < payments.payments.take(3).length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _ActivityTile(payment: payments.payments[i]),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AlertBanner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color onColor;
  final String text;
  final String action;
  final VoidCallback onTap;

  const _AlertBanner({
    required this.icon,
    required this.color,
    required this.onColor,
    required this.text,
    required this.action,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PressScale(
        pressedScale: 0.97,
        child: Card(
      color: color,
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: onColor),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: TextStyle(color: onColor))),
              const SizedBox(width: 8),
              Text(action, style: TextStyle(color: onColor, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    ));
  }
}

class _ActiveCard extends StatelessWidget {
  final ParkingSession session;
  final int warnMinutes;
  final VoidCallback onExtend;

  const _ActiveCard({required this.session, required this.warnMinutes, required this.onExtend});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final end = session.plannedEnd;
    final start = session.startTime ?? session.activationAt;
    final left = end.difference(appNow());
    final ending = left.inMinutes < warnMinutes;
    final color = ending ? AppColors.warn : AppColors.ink;
    final total = end.difference(start).inSeconds;
    final progress = total <= 0 ? 1.0 : (1 - left.inSeconds / total).clamp(0.0, 1.0);

    return HeroCard(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.local_parking, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(session.zoneName,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                ),
                if (session.plateNumber != null)
                  PlateBadge(plate: session.plateNumber!, color: session.vehicleColor),
              ],
            ),
            const SizedBox(height: 16),
            Text(ending ? 'Ending soon' : 'Time left', style: theme.textTheme.labelMedium),
            Countdown(
              end: end,
              pulseBelow: Duration(minutes: warnMinutes),
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 8),
            AnimatedProgressBar(value: progress, color: color),
            const SizedBox(height: 8),
            Text('Ends at ${fmtTime(end)}'),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                icon: const Icon(Icons.more_time),
                label: const Text('Park again after this'),
                onPressed: onExtend,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpcomingCard extends StatelessWidget {
  final ParkingSession session;
  const _UpcomingCard({required this.session});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.schedule, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('Next parking', style: theme.textTheme.labelLarge),
              ],
            ),
            const SizedBox(height: 8),
            Text(session.zoneName,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            if (session.plateNumber != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: PlateBadge(plate: session.plateNumber!, color: session.vehicleColor),
                ),
              ),
            const SizedBox(height: 8),
            Text('Starts ${fmtDateTime(session.activationAt)}'),
            Text('Ends at ${fmtTime(session.plannedEnd)}'),
          ],
        ),
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  final MyPayment payment;
  const _ActivityTile({required this.payment});

  @override
  Widget build(BuildContext context) {
    final isSession = payment.type == 'SESSION';
    final detail = isSession ? (payment.zoneName ?? 'Parking') : (payment.offence ?? 'Summons');
    return ListTile(
      dense: true,
      leading: CircleAvatar(
        radius: 18,
        child: Icon(isSession ? Icons.local_parking : Icons.gavel, size: 18),
      ),
      title: payment.plateNumber == null
          ? const Text('Removed vehicle')
          : Align(
              alignment: Alignment.centerLeft,
              child: PlateBadge(plate: payment.plateNumber!, color: payment.vehicleColor, fontSize: 13),
            ),
      subtitle: Text('$detail · ${fmtDateTime(payment.paidAt)}', maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text(fmtMoney(payment.amount), style: const TextStyle(fontWeight: FontWeight.bold)),
    );
  }
}
