/// Customer phone validation: digits only (spaces/dashes allowed as
/// separators, optional leading +), 10–13 digits — covers 03XXXXXXXXX and
/// +92 3XX XXXXXXX. Returns an error message, or null when valid.
String? validatePhone(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Phone is required';
  final compact = v.replaceAll(RegExp(r'[\s-]'), '');
  if (!RegExp(r'^\+?\d+$').hasMatch(compact)) {
    return 'Use digits only (e.g. 03001234567)';
  }
  final digits = compact.replaceAll('+', '').length;
  if (digits < 10 || digits > 13) return 'Enter a valid phone number';
  return null;
}
