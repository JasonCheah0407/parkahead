import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../models/parking_zone.dart';
import '../../models/payment_flow.dart';
import '../../providers/sessions_provider.dart';
import '../../providers/vehicles_provider.dart';
import '../../widgets/error_view.dart';
import 'payment_method_screen.dart';
import 'zone_picker_screen.dart';
import 'vehicle_dialog.dart';

class ScheduleScreen extends StatefulWidget {
  /// Optional shortcuts from the Home screen
  final int? initialVehicleId;
  final int? initialZoneId;
  final DateTime? initialStart; // Malaysia-time fields; turns on "choose date and start time"

  const ScheduleScreen({super.key, this.initialVehicleId, this.initialZoneId, this.initialStart});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  static const int _step = 30;
  static const int _minMinutes = 30;
  static const int _maxMinutes = 630; // 10.5 hours = the whole 08:00-18:30 window

  List<ParkingZone>? _zones;
  bool _zonesLoading = true;
  String? _zonesError;

  int? _vehicleId;
  int? _zoneId;
  late DateTime _date;
  bool _chooseStart = false;
  TimeOfDay? _startTime;
  int _minutes = 60;

  DateTime get _today {
    final n = nowMy();
    return DateTime(n.year, n.month, n.day);
  }

  ParkingZone? get _zone {
    if (_zones == null || _zoneId == null) return null;
    for (final z in _zones!) {
      if (z.id == _zoneId) return z;
    }
    return null;
  }

  double get _cost =>
      _zone == null ? 0 : (_zone!.ratePerHour * 100 * _minutes / 60).round() / 100;

  @override
  void initState() {
    super.initState();
    _date = _today;
    // Sundays are free in the backend's rules, so start from the next charged day
    while (_date.weekday == DateTime.sunday) {
      _date = DateTime(_date.year, _date.month, _date.day + 1);
    }
    final vehicles = context.read<VehiclesProvider>().vehicles;
    if (vehicles.isNotEmpty) _vehicleId = vehicles.first.id;
    if (vehicles.any((v) => v.id == widget.initialVehicleId)) _vehicleId = widget.initialVehicleId;
    _zoneId = widget.initialZoneId;

    final s = widget.initialStart;
    if (s != null) {
      final d = DateTime(s.year, s.month, s.day);
      if (!d.isBefore(_today) && d.weekday != DateTime.sunday) {
        _date = d;
        _chooseStart = true;
        _startTime = TimeOfDay(hour: s.hour, minute: s.minute);
      }
    }
    _fetchZones();
  }

  Future<void> _pickZone() async {
    final id = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => ZonePickerScreen(zones: _zones!, selectedId: _zoneId),
      ),
    );
    if (id != null && mounted) setState(() => _zoneId = id);
  }

  Future<void> _fetchZones() async {
    try {
      final res = await ApiClient.instance.dio.get('/zones');
      final zones = (res.data['zones'] as List)
          .map((j) => ParkingZone.fromJson(j as Map<String, dynamic>))
          .toList();
      if (!mounted) return;
      setState(() {
        _zones = zones;
        _zonesLoading = false;
        if (zones.length == 1) _zoneId = zones.first.id;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _zonesError = apiErrorMessage(e);
        _zonesLoading = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final first = _today;
    final last = DateTime(first.year, first.month, first.day + 7);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: first,
      lastDate: last,
      selectableDayPredicate: (d) => d.weekday != DateTime.sunday, // matches the backend's no-charge Sunday
    );
    if (picked != null) setState(() => _date = picked);
  }

  // Is parking free in this zone right now? (Sunday, before opening, or after closing)
  bool _isClosedNow(ParkingZone z) {
    final now = nowMy();
    if (now.weekday == DateTime.sunday) return true;
    int minutes(String hhmm) {
      final p = hhmm.split(':');
      return int.parse(p[0]) * 60 + int.parse(p[1]);
    }

    final cur = now.hour * 60 + now.minute;
    return cur < minutes(z.startTime) || cur >= minutes(z.endTime);
  }

  static int _mins(String hhmm) {
    final p = hhmm.split(':');
    return int.parse(p[0]) * 60 + int.parse(p[1]);
  }

  /// Why the chosen time cannot be booked, or null when it is fine. These are the same rules the
  /// server applies, so the driver hears about a problem here and not after picking a payment method.
  String? get _timeError {
    final z = _zone;
    if (z == null) return null;
    final open = _mins(z.startTime), close = _mins(z.endTime);
    final now = nowMy();
    final nowMin = now.hour * 60 + now.minute;
    final ymd = DateFormat('yyyy-MM-dd');
    final isToday = ymd.format(_date) == ymd.format(_today);

    int start;
    if (_chooseStart && _startTime != null) {
      start = _startTime!.hour * 60 + _startTime!.minute;
      if (start < open) {
        return 'Parking at ${z.name} starts at ${z.startTime}. Choose a start time from ${z.startTime}.';
      }
      if (start >= close) {
        return 'That is after closing time (${z.endTime}). Choose an earlier start time.';
      }
      if (isToday && start <= nowMin) {
        return 'That start time has already passed. Choose a later time.';
      }
    } else {
      if (_isClosedNow(z)) return null; // free right now: handled by the "free" notice
      start = nowMin;
    }

    if (start + _minutes > close) {
      final max = (close - start) ~/ _step * _step;
      return max < _step
          ? 'Too close to closing time (${z.endTime}) to start a session. Choose an earlier start time.'
          : 'That would run past closing time (${z.endTime}). The most you can book from this start is '
              '${fmtDuration(max)}. Shorten the duration or start earlier.';
    }
    return null;
  }

  // Today, or the next charged day when today is a Sunday (no charge on Sundays)
  DateTime get _defaultDate {
    var d = _today;
    while (d.weekday == DateTime.sunday) {
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return d;
  }

  // A sensible first start time: the next half hour if the date is today, else 09:00
  TimeOfDay _suggestedStart() {
    final now = nowMy();
    final isToday = DateFormat('yyyy-MM-dd').format(_date) == DateFormat('yyyy-MM-dd').format(_today);
    if (!isToday) return const TimeOfDay(hour: 9, minute: 0);
    final mins = ((now.hour * 60 + now.minute) ~/ 30 + 1) * 30;
    final t = mins.clamp(8 * 60, 18 * 60);
    return TimeOfDay(hour: t ~/ 60, minute: t % 60);
  }

  // Date and start time are chosen together: turning this on reveals both
  void _toggleStart(bool on) {
    setState(() {
      _chooseStart = on;
      if (on) {
        _startTime ??= _suggestedStart();
      } else {
        _date = _defaultDate; // back to "start now / when parking opens"
      }
    });
  }

  Future<void> _editStart() async {
    final t = await showTimePicker(context: context, initialTime: _startTime!);
    if (t != null) setState(() => _startTime = t);
  }

  Future<void> _addVehicle() async {
    final saved = await showDialog<bool>(context: context, builder: (_) => const VehicleDialog());
    if (saved == true && mounted) {
      final vs = context.read<VehiclesProvider>().vehicles;
      setState(() {
        if (vs.isNotEmpty) _vehicleId = vs.first.id;
      });
    }
  }

  String _hm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  // Opens the payment pages: choose how to pay, then the booking is made and confirmed
  void _submit() {
    final zone = _zone;
    final vehicleId = _vehicleId;
    if (zone == null || vehicleId == null) return;

    final vehicles = context.read<VehiclesProvider>().vehicles;
    final plate = vehicles.where((v) => v.id == vehicleId).map((v) => v.plateNumber).firstOrNull ?? '';
    final ymd = DateFormat('yyyy-MM-dd');
    final isToday = ymd.format(_date) == ymd.format(_today);
    final date = isToday ? null : ymd.format(_date);
    final startAt = (_chooseStart && _startTime != null) ? _hm(_startTime!) : null;
    final minutes = _minutes;
    final when = startAt == null ? 'Right now' : '${fmtDate(_date)}, ${_startTime!.format(context)}';
    final sessions = context.read<SessionsProvider>();

    final request = PaymentRequest(
      title: 'Parking payment',
      amount: _cost,
      summary: [('Vehicle', plate), ('Zone', zone.name), ('Starts', when), ('Duration', fmtDuration(minutes))],
      pay: (method, {required simulateFailure}) async {
        final result = await sessions.create(
          vehicleId: vehicleId,
          zoneId: zone.id,
          durationMinutes: minutes,
          date: date,
          startAt: startAt,
          paymentMethod: method.code,
          simulateFailure: simulateFailure,
        );
        final session = result.session;
        final receipt = result.receipt;
        if (session == null || receipt == null) {
          return PaymentOutcome.failure(result.error ?? 'Something went wrong. Please try again.',
              paymentFailed: result.paymentFailed);
        }
        return PaymentOutcome.success(
          receipt: receipt,
          message: session.status == 'SCHEDULED'
              ? 'Your session will start automatically at ${fmtTime(session.activationAt)}. You do not need to do anything else.'
              : 'Your session is active now.',
          details: [
            ('Vehicle', session.plateNumber ?? plate),
            ('Zone', session.zoneName),
            ('Starts', fmtDateTime(session.activationAt)),
            ('Ends', fmtDateTime(session.plannedEnd)),
            ('Duration', fmtDuration(session.durationMinutes)),
          ],
        );
      },
    );
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PaymentMethodScreen(request: request)));
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pay parking')),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_zonesLoading) return const Center(child: CircularProgressIndicator());
    if (_zonesError != null) {
      return ErrorView(
        message: _zonesError!,
        onRetry: () {
          setState(() {
            _zonesLoading = true;
            _zonesError = null;
          });
          _fetchZones();
        },
      );
    }

    final theme = Theme.of(context);
    final vehicles = context.watch<VehiclesProvider>().vehicles;
    final selectedVehicle = vehicles.any((v) => v.id == _vehicleId) ? _vehicleId : null;
    final zone = _zone;
    // Outside operating hours parking is free, so "start now" has nothing to pay for.
    // Paying is only offered once the driver has chosen a start time.
    final freeNow = zone != null && !_chooseStart && _isClosedNow(zone);
    final timeError = _timeError;
    final canSubmit = selectedVehicle != null && zone != null && !freeNow && timeError == null;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _label('Vehicle'),
        if (vehicles.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Text('You need to add a vehicle before you can park.'),
                  const SizedBox(height: 12),
                  FilledButton.tonal(onPressed: _addVehicle, child: const Text('Add vehicle')),
                ],
              ),
            ),
          )
        else
          DropdownButtonFormField<int>(
            key: ValueKey(selectedVehicle),
            initialValue: selectedVehicle,
            isExpanded: true,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            hint: const Text('Select a vehicle'),
            items: vehicles
                .map((v) => DropdownMenuItem(
                      value: v.id,
                      child: Text(v.vehicleType == null
                          ? v.plateNumber
                          : '${v.plateNumber} · ${v.vehicleType}'),
                    ))
                .toList(),
            onChanged: (v) => setState(() => _vehicleId = v),
          ),
        _label('Parking zone'),
        Card(
          child: ListTile(
            leading: const Icon(Icons.location_on),
            title: Text(zone?.name ?? 'Select a parking zone',
                maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: zone == null
                ? const Text('Choose on the map or from the list')
                : Text('${fmtMoney(zone.ratePerHour)}/hr · '
                    'Operating hours ${zone.startTime}–${zone.endTime}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _pickZone,
          ),
        ),
        _label('Date and start time'),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Choose date and start time'),
                subtitle: Text(_chooseStart
                    ? 'Parking starts at the date and time you pick.'
                    : freeNow
                        ? 'Turn this on to pay for a later session.'
                        : 'Parking starts right now.'),
                value: _chooseStart,
                onChanged: _toggleStart,
              ),
              if (_chooseStart && _startTime != null) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.calendar_today),
                  title: Text(fmtDate(_date)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickDate,
                ),
                ListTile(
                  leading: const Icon(Icons.access_time),
                  title: Text(_startTime!.format(context)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _editStart,
                ),
              ],
            ],
          ),
        ),
        if (freeNow) ...[
          const SizedBox(height: 12),
          Card(
            color: theme.colorScheme.tertiaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline, color: theme.colorScheme.onTertiaryContainer),
                      const SizedBox(width: 8),
                      Text('Parking is free right now',
                          style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onTertiaryContainer)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'You do not have to pay for parking at ${zone.name} outside operating hours '
                    '(${zone.startTime}–${zone.endTime}, Monday to Saturday). '
                    'To pay for a later session, choose a start time.',
                    style: TextStyle(color: theme.colorScheme.onTertiaryContainer),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonal(
                      onPressed: () => _toggleStart(true),
                      child: const Text('Choose a start time'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        _label('Duration'),
        Row(
          children: [
            IconButton.filledTonal(
              onPressed: _minutes > _minMinutes ? () => setState(() => _minutes -= _step) : null,
              icon: const Icon(Icons.remove),
            ),
            Expanded(
              child: Text(fmtDuration(_minutes),
                  textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
            ),
            IconButton.filledTonal(
              onPressed: _minutes < _maxMinutes ? () => setState(() => _minutes += _step) : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        if (timeError != null) ...[
          const SizedBox(height: 12),
          Container(
            key: const Key('time-error'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline, color: theme.colorScheme.onErrorContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(timeError, style: TextStyle(color: theme.colorScheme.onErrorContainer)),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total', style: theme.textTheme.titleMedium),
                Text(fmtMoney(_cost),
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: canSubmit ? _submit : null,
          icon: const Icon(Icons.payment),
          label: Text(freeNow
              ? 'No payment needed right now'
              : timeError != null
                  ? 'Choose a valid time to continue'
                  : 'Pay ${fmtMoney(_cost)}'),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}