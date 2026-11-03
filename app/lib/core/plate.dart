String normalizePlate(String s) => s.toUpperCase().replaceAll(RegExp(r'[\s-]+'), '');
bool isValidPlate(String s) => RegExp(r'^[A-Z0-9]{2,10}$').hasMatch(s);