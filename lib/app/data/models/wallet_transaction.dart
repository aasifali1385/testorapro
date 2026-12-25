enum TransactionKind { goalReward, dailyBonus, withdrawal, referralBonus }

/// One wallet entry. Positive [amount] adds money, negative takes it out.
class WalletTransaction {
  const WalletTransaction({
    required this.id,
    required this.kind,
    required this.amount,
    required this.createdAt,
    this.title = '',
    this.subtitle = '',
    this.balanceAfter,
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
  final int amount;
  final DateTime createdAt;
  final int? balanceAfter;

  bool get isCredit => amount >= 0;
}
