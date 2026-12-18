// Money is stored as whole paise (int) everywhere except plan prices, which
// are whole rupees. This avoids floating-point rounding in balances.

/// "₹0", "₹2.50", "₹1,25,000". With [alwaysShowPaise], "₹0.00", "₹12.00".
String formatRupees(int paise, {bool alwaysShowPaise = false}) {
  final negative = paise < 0;
  final abs = paise.abs();
  final rupees = _indianGrouping(abs ~/ 100);
  final rest = abs % 100;
  final decimals = (rest != 0 || alwaysShowPaise)
      ? '.${rest.toString().padLeft(2, '0')}'
      : '';
  return '${negative ? '-' : ''}₹$rupees$decimals';
}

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
