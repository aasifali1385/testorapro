enum TransactionKind { goalReward, dailyBonus, withdrawal, referralBonus }

/// One wallet entry. Positive [amountPaise] adds money, negative takes it out.
class WalletTransaction {
  const WalletTransaction({
    required this.id,
    required this.kind,
    required this.amountPaise,
    required this.createdAt,
    this.title = '',
    this.subtitle = '',
    this.balanceAfterPaise,
  });

  final String id;
  final TransactionKind kind;

  /// Goal reward: the goal ("Clear 3 levels"). Daily bonus: the streak day
  /// ("3"). Withdrawal: the UPI ID. Referral bonus: the friend's name, or the
  /// code the player joined with.
  final String title;

  /// Goal reward: the game ("Dragon Keep"). Referral bonus: [referralFriend]
  /// or [referralWelcome]. Empty otherwise.
  final String subtitle;

  static const referralFriend = 'friend';
  static const referralWelcome = 'welcome';
  final int amountPaise;
  final DateTime createdAt;
  final int? balanceAfterPaise;

  bool get isCredit => amountPaise >= 0;

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    'title': title,
    'subtitle': subtitle,
    'amountPaise': amountPaise,
    'createdAt': createdAt.toIso8601String(),
    'balanceAfterPaise': balanceAfterPaise,
  };

  factory WalletTransaction.fromJson(Map<String, dynamic> json) {
    return WalletTransaction(
      id: json['id'] as String,
      kind: TransactionKind.values.byName(json['kind'] as String),
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      amountPaise: json['amountPaise'] as int,
      createdAt: DateTime.parse(json['createdAt'] as String),
      balanceAfterPaise: json['balanceAfterPaise'] as int?,
    );
  }
}
