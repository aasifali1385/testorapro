// Money is whole rupees (int) everywhere: prices, rewards and balances.

/// "₹0", "₹25", "-₹30", "₹1,25,000".
String formatRupees(int rupees) =>
    '${rupees < 0 ? '-' : ''}₹${_indianGrouping(rupees.abs())}';

/// 1234567 → "12,34,567".
String _indianGrouping(int value) {
  final digits = value.toString();
  if (digits.length <= 3) return digits;
  final last3 = digits.substring(digits.length - 3);
  var head = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  while (head.length > 2) {
    groups.insert(0, head.substring(head.length - 2));
    head = head.substring(0, head.length - 2);
  }
  if (head.isNotEmpty) groups.insert(0, head);
  return '${groups.join(',')},$last3';
}
