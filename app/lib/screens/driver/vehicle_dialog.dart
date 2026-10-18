import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/vehicle.dart';
import '../../providers/vehicles_provider.dart';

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
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _plate = TextEditingController(text: widget.existing?.plateNumber ?? '');
    _type = widget.existing?.vehicleType ?? 'Car';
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
        ? await provider.add(plate, _type)
        : await provider.update(widget.existing!.id, plate, _type);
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
                value: _type,
                decoration: const InputDecoration(
                    labelText: 'Vehicle type', border: OutlineInputBorder()),
                items: types.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                onChanged: (v) => setState(() => _type = v ?? _type),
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