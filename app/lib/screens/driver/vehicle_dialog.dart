import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/vehicle_colors.dart';
import '../../models/vehicle.dart';
import '../../providers/vehicles_provider.dart';
import '../../widgets/plate_badge.dart';

class VehicleDialog extends StatefulWidget {
  final Vehicle? existing;
  const VehicleDialog({super.key, this.existing});

  @override
  State<VehicleDialog> createState() => _VehicleDialogState();
}

class _VehicleDialogState extends State<VehicleDialog> {
  static const _types = ['Car', 'Motorcycle', 'Van', 'Truck'];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _plate;
  late String _type;
  String? _color; // palette name, null = no colour
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _plate = TextEditingController(text: widget.existing?.plateNumber ?? '');
    _type = widget.existing?.vehicleType ?? 'Car';
    _color = widget.existing?.color;
  }

  @override
  void dispose() {
    _plate.dispose();
    super.dispose();
  }

  // Same rule as the server: uppercase, no spaces or dashes
  String _normalize(String s) => s.toUpperCase().replaceAll(RegExp(r'[\s-]+'), '');

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final provider = context.read<VehiclesProvider>();
    final plate = _normalize(_plate.text);
    final err = widget.existing == null
        ? await provider.add(plate, _type, color: _color)
        : await provider.update(widget.existing!.id, plate, _type, color: _color);
    if (!mounted) return;
    if (err == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final types = {..._types, _type}.toList();
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add vehicle' : 'Edit vehicle'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _plate,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                    labelText: 'Plate number', border: OutlineInputBorder()),
                validator: (v) => RegExp(r'^[A-Z0-9]{2,10}$').hasMatch(_normalize(v ?? ''))
                    ? null
                    : 'Enter a valid plate number',
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(
                    labelText: 'Vehicle type', border: OutlineInputBorder()),
                items: types.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                onChanged: (v) => setState(() => _type = v ?? _type),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Label colour', style: Theme.of(context).textTheme.labelLarge),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  // "No colour" option
                  _Swatch(
                    tooltip: 'No colour',
                    selected: _color == null,
                    onTap: () => setState(() => _color = null),
                    child: const Icon(Icons.block, size: 18),
                  ),
                  for (final e in vehicleColorSwatches.entries)
                    _Swatch(
                      tooltip: vehicleColorLabel(e.key),
                      color: e.value,
                      selected: _color == e.key,
                      onTap: () => setState(() => _color = e.key),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _plate,
                  builder: (_, v, _) => PlateBadge(
                    plate: _normalize(v.text).isEmpty ? 'PLATE' : _normalize(v.text),
                    color: _color,
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Save'),
        ),
      ],
    );
  }
}
/// One round colour choice in the vehicle dialog
class _Swatch extends StatelessWidget {
  final String tooltip;
  final Color? color;
  final bool selected;
  final VoidCallback onTap;
  final Widget? child;

  const _Swatch({
    required this.tooltip,
    required this.selected,
    required this.onTap,
    this.color,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 3 : 1,
            ),
          ),
          child: selected && color != null
              ? Icon(Icons.check,
                  size: 18, color: color!.computeLuminance() > 0.5 ? Colors.black87 : Colors.white)
              : child,
        ),
      ),
    );
  }
}
