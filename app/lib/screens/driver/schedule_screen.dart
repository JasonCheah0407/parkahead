import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../models/parking_zone.dart';
import '../../providers/sessions_provider.dart';
import '../../providers/vehicles_provider.dart';
import '../../widgets/error_view.dart';
import 'payment_result_screen.dart';
import 'vehicle_dialog.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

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
  bool _simulateFailure = false;
  bool _submitting = false;
  String? _error;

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
    _fetchZones();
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

  Future<void> _toggleStart(bool on) async {
    if (!on) {
      setState(() => _chooseStart = false);
      return;
    }
    final t = await showTimePicker(
      context: context,
      initialTime: _startTime ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (t != null) {
      setState(() {
        _chooseStart = true;
        _startTime = t;
      });
    }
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

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    final ymd = DateFormat('yyyy-MM-dd');
    final isToday = ymd.format(_date) == ymd.format(_today);

    final result = await context.read<SessionsProvider>().create(
          vehicleId: _vehicleId!,
          zoneId: _zoneId!,
          durationMinutes: _minutes,
          date: isToday ? null : ymd.format(_date),
          startAt: (_chooseStart && _startTime != null) ? _hm(_startTime!) : null,
          simulateFailure: _simulateFailure,
        );
    if (!mounted) return;
    if (result.session != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => PaymentResultScreen(session: result.session!)),
      );
    } else {
      setState(() {
        _submitting = false;
        _error = result.error;
      });
    }
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Schedule parking')),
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
    final canSubmit = !_submitting && selectedVehicle != null && zone != null;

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
            value: selectedVehicle,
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
        DropdownButtonFormField<int>(
          value: zone?.id,
          isExpanded: true,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            helperText: zone == null ? null : 'Operating hours ${zone.startTime}–${zone.endTime}',
          ),
          hint: const Text('Select a zone'),
          items: _zones!
              .map((z) => DropdownMenuItem(
                    value: z.id,
                    child: Text('${z.name} · ${fmtMoney(z.ratePerHour)}/hr',
                        overflow: TextOverflow.ellipsis),
                  ))
              .toList(),
          onChanged: (v) => setState(() => _zoneId = v),
        ),
        _label('Date'),
        Card(
          child: ListTile(
            leading: const Icon(Icons.calendar_today),
            title: Text(fmtDate(_date)),
            trailing: const Icon(Icons.chevron_right),
            onTap: _pickDate,
          ),
        ),
        _label('Start time'),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Choose a start time'),
                subtitle: Text(_chooseStart
                    ? 'Parking starts at the time you pick.'
                    : 'Starts when parking opens (or right now, if it is already open).'),
                value: _chooseStart,
                onChanged: _toggleStart,
              ),
              if (_chooseStart && _startTime != null)
                ListTile(
                  leading: const Icon(Icons.access_time),
                  title: Text(_startTime!.format(context)),
                  trailing: const Icon(Icons.edit),
                  onTap: _editStart,
                ),
            ],
          ),
        ),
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
        if (kDebugMode)
          SwitchListTile(
            title: const Text('Simulate payment failure (debug only)'),
            value: _simulateFailure,
            onChanged: (v) => setState(() => _simulateFailure = v),
          ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: canSubmit ? _submit : null,
          icon: _submitting
              ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.payment),
          label: Text('Pay ${fmtMoney(_cost)}'),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}