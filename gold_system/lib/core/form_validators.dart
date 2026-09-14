/// Shared `TextFormField` validators.
///
/// Kept here so the desktop and mobile trees, which duplicate their screens,
/// still validate the same input the same way — and the same way the server
/// does (see `normalizeWhatsapp` in `authController.js`).
class FormValidators {
  FormValidators._();

  /// Strips the punctuation people type in phone numbers — "0300 1234567",
  /// "+92 300-1234567", "(0300) 1234567" — leaving digits and any leading "+".
  static String compactPhone(String value) =>
      value.replaceAll(RegExp(r'[\s\-().]'), '');

  /// Validates a WhatsApp number. Returns `null` when it is acceptable,
  /// otherwise the message to show under the field.
  static String? whatsapp(String? value) {
    final compact = compactPhone((value ?? '').trim());
    if (compact.isEmpty) return 'WhatsApp number is required';
    if (!RegExp(r'^\+?\d{7,15}$').hasMatch(compact)) {
      return 'Enter a valid number, e.g. 0300 1234567';
    }
    return null;
  }
}
