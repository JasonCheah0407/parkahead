import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/haptics.dart';
import 'press_scale.dart';
import 'weather_glyph.dart';

class _Hour {
  final DateTime time;
  final int temp;
  final int rainChance;
  final int code;
  final String description;
  const _Hour(
    this.time,
    this.temp,
    this.rainChance,
    this.code,
    this.description,
  );
}

/// Current weather plus the next few hours at one parking zone.
class ZoneWeatherCard extends StatefulWidget {
  final int zoneId;
  final String zoneName;
  final bool parkedNow; // false: the driver has an upcoming session here
  final String? title; // overrides the driver wording, e.g. for officers
  const ZoneWeatherCard({
    super.key,
    required this.zoneId,
    required this.zoneName,
    this.parkedNow = true,
    this.title,
  });

  @override
  State<ZoneWeatherCard> createState() => _ZoneWeatherCardState();
}

class _ZoneWeatherCardState extends State<ZoneWeatherCard> {
  Timer? _refresh;
  bool _loading = true;
  bool _failed = false;
  int _temp = 0, _feels = 0, _code = 800;
  String _description = '';
  List<_Hour> _hours = [];
  bool _expanded = false; // collapsed by default; tap the card to see more

  @override
  void initState() {
    super.initState();
    _load();
    // The server caches for 10 minutes, so there is no point asking more often
    _refresh = Timer.periodic(
      const Duration(minutes: 10),
      (_) => _load(silent: true),
    );
  }

  @override
  void didUpdateWidget(ZoneWeatherCard old) {
    super.didUpdateWidget(old);
    if (old.zoneId != widget.zoneId) _load();
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.dio.get(
        '/weather',
        queryParameters: {'zone_id': widget.zoneId},
      );
      final d = res.data as Map<String, dynamic>;
      final cur = d['current'] as Map<String, dynamic>;
      final hours = (d['hours'] as List).map((j) {
        final h = j as Map<String, dynamic>;
        return _Hour(
          DateTime.parse(h['time'] as String),
          (h['temp'] as num).round(),
          (h['rain_chance'] as num).round(),
          h['code'] as int,
          h['description'] as String,
        );
      }).toList();
      if (!mounted) return;
      setState(() {
        _temp = (cur['temp'] as num).round();
        _feels = (cur['feels_like'] as num).round();
        _code = cur['code'] as int;
        _description = cur['description'] as String;
        _hours = hours;
        _failed = false;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        // Keep showing old data if a background refresh fails
        if (!silent || _hours.isEmpty) _failed = true;
        _loading = false;
      });
    }
  }

  static bool _isWet(int code) => code >= 200 && code < 600;

  static IconData _icon(int code) {
    if (code >= 200 && code < 300) return Icons.thunderstorm;
    if (code >= 300 && code < 400) return Icons.grain;
    if (code >= 500 && code < 600) return Icons.umbrella;
    if (code >= 600 && code < 700) return Icons.ac_unit;
    if (code >= 700 && code < 800) return Icons.foggy;
    if (code == 800) return Icons.wb_sunny;
    return Icons.cloud;
  }

  static Color _color(BuildContext context, int code) {
    if (_isWet(code)) return Colors.blue.shade700;
    if (code == 800) return Colors.orange.shade700;
    return Theme.of(context).colorScheme.onSurfaceVariant;
  }

  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  // A one-line heads-up about rain, most relevant first
  String? _headsUp() {
    if (_isWet(_code)) return 'It is raining there now.';
    for (final h in _hours) {
      if (_isWet(h.code) && h.rainChance >= 50) {
        return 'Rain likely around ${DateFormat('h a').format(toMy(h.time))} (${h.rainChance}% chance).';
      }
    }
    return null;
  }

  // Short version of the rain hint for the collapsed row
  String? _rainHintShort() {
    if (_isWet(_code)) return 'Raining now';
    for (final h in _hours) {
      if (_isWet(h.code) && h.rainChance >= 50) {
        return 'Rain ~${DateFormat('h a').format(toMy(h.time))}';
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title =
        widget.title ??
        (widget.parkedNow
            ? 'Weather where you are parked'
            : 'Weather at your next parking');

    // Loading and error states stay one compact row
    if (_loading && _hours.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Loading weather…',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_failed) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              const Icon(Icons.cloud_off),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('Weather is not available right now.'),
              ),
              TextButton(onPressed: _load, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final tip = _headsUp();
    final hint = _rainHintShort();

    return PressScale(
      pressedScale: 0.98,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          expanded: _expanded,
          onTapHint: _expanded ? 'Show less weather' : 'Show more weather',
          child: InkWell(
            onTap: () {
            Haptics.tap();
            setState(() => _expanded = !_expanded);
          },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ----- Collapsed row: always visible -----
                    Row(
                      children: [
                        WeatherGlyph(
                          code: _code,
                          size: 34,
                          color: _color(context, _code),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$_temp°C · ${_cap(_description)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                widget.zoneName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (hint != null && !_expanded) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.tertiaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.umbrella,
                                  size: 14,
                                  color: theme.colorScheme.onTertiaryContainer,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  hint,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color:
                                        theme.colorScheme.onTertiaryContainer,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(width: 4),
                        AnimatedRotation(
                          turns: _expanded ? 0.5 : 0,
                          duration: const Duration(milliseconds: 250),
                          child: const Icon(Icons.expand_more),
                        ),
                      ],
                    ),

                    // ----- Expanded details: only after a tap -----
                    if (_expanded) ...[
                      const SizedBox(height: 12),
                      Text(title, style: theme.textTheme.labelLarge),
                      const SizedBox(height: 4),
                      Text('Feels like $_feels°C'),
                      if (tip != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.tertiaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.umbrella,
                                size: 18,
                                color: theme.colorScheme.onTertiaryContainer,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  tip,
                                  style: TextStyle(
                                    color:
                                        theme.colorScheme.onTertiaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_hours.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            for (final h in _hours)
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      DateFormat('h a').format(toMy(h.time)),
                                      style: theme.textTheme.labelMedium,
                                    ),
                                    const SizedBox(height: 4),
                                    Tooltip(
                                      message: _cap(h.description),
                                      child: Icon(
                                        _icon(h.code),
                                        color: _color(context, h.code),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${h.temp}°',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${h.rainChance}%',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: Colors.blue.shade700,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
