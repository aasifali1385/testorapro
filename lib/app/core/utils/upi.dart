/// Builds the link that UPI apps understand, for a QR code or the "Open UPI
/// app" button: `upi://pay?pa=...&pn=...&am=...&cu=INR&tn=...`.
String upiPayLink({
  required String upiId,
  required String payeeName,
  required int amountPaise,
  required String note,
}) {
  final amount = (amountPaise / 100).toStringAsFixed(2);
  String enc(String value) => Uri.encodeComponent(value);
  return 'upi://pay?pa=${enc(upiId)}&pn=${enc(payeeName)}'
      '&am=$amount&cu=INR&tn=${enc(note)}';
}

/// UPI transaction IDs (UTR) are 12 digits.
final _utr = RegExp(r'^\d{12}$');

/// The UTR in [input] with spaces removed, or null if it isn't one.
String? parseUtr(String? input) {
  final text = (input ?? '').replaceAll(RegExp(r'\s'), '');
  return _utr.hasMatch(text) ? text : null;
}
