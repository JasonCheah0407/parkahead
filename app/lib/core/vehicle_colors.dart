import 'package:flutter/material.dart';

/// Colour labels a driver can give a vehicle. The keys must match the API's palette
/// (api/src/config/vehicleColors.js).
const Map<String, Color> vehicleColorSwatches = {
  'red': Color(0xFFE53935),
  'orange': Color(0xFFFB8C00),
  'yellow': Color(0xFFFDD835),
  'green': Color(0xFF43A047),
  'teal': Color(0xFF00897B),
  'blue': Color(0xFF1E88E5),
  'purple': Color(0xFF8E24AA),
  'pink': Color(0xFFD81B60),
  'brown': Color(0xFF6D4C41),
  'grey': Color(0xFF757575),
  'black': Color(0xFF212121),
};

Color? vehicleColor(String? name) => name == null ? null : vehicleColorSwatches[name];

String vehicleColorLabel(String name) => name[0].toUpperCase() + name.substring(1);
