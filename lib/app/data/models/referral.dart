/// Why an invite code can't be used.
enum CodeProblem {
  /// Not a Testora Pro code.
  invalid,

  /// The player's own code.
  own,

  /// A code was already used on this account.
  alreadyUsed,

  /// Codes can only be added in the first days after signing up.
  tooLate,
}

/// Thrown when an invite code is refused.
class ReferralException implements Exception {
  const ReferralException(this.problem);
  final CodeProblem problem;

  @override
  String toString() => 'ReferralException(${problem.name})';
}

/// Someone who signed up with the player's code.
class ReferralFriend {
  const ReferralFriend({
    required this.id,
    required this.name,
    required this.joinedAt,
    this.qualifiedAt,
    this.reward = 0,
  });

  final String id;
  final String name;
  final DateTime joinedAt;

  /// When the friend claimed their first goal. Null until then.
  final DateTime? qualifiedAt;

  /// What the player got for this friend: 0 if the monthly cap was full.
  final int reward;

  bool get qualified => qualifiedAt != null;
}

/// Refer and earn: the player's own code, the code they joined with, and the
/// friends they invited.
///
/// One level only. The player earns for friends they invite, never for their
/// friends' friends, and never for anyone buying a plan: rewards only follow
/// playing. Immutable and free of Flutter, like PlayerProgress.
class Referrals {
  const Referrals({
    this.myCode = '',
    this.signedUpAt,
    this.usedCode,
    this.usedCodeAt,
    this.welcomeBonusPaid = false,
    this.friends = const [],
  });

  /// Paid to the player when an invited friend claims their first goal.
  static const inviterReward = 10;

  /// Paid to the friend when they claim their first goal after using a code.
  static const welcomeBonus = 5;

  /// Most friends that earn the player a reward in one calendar month.
  static const monthlyRewardCap = 10;

  /// How long after signing up a code can still be added.
  static const codeWindow = Duration(days: 7);

  /// No 0/O or 1/I/L, so codes read out loud are hard to get wrong.
  static const _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const codeLength = 6;
  static final _codePattern = RegExp('^[$_alphabet]{$codeLength}\$');
  static final _refParam = RegExp(r'[?&]ref=([A-Za-z0-9]+)');

  /// Empty until the repository assigns one.
  final String myCode;
  final DateTime? signedUpAt;

  /// The code this player signed up with, if any.
  final String? usedCode;
  final DateTime? usedCodeAt;
  final bool welcomeBonusPaid;

  /// Newest first.
  final List<ReferralFriend> friends;

  /// Finds a code in what the player typed or pasted: the code itself, or an
  /// invite link with `?ref=CODE`. Null if there is none.
  static String? parse(String? input) {
    if (input == null) return null;
    final text = input.trim();
    final fromLink = _refParam.firstMatch(text)?.group(1);
    final code = (fromLink ?? text).toUpperCase();
    return _codePattern.hasMatch(code) ? code : null;
  }

  bool canEnterCode(DateTime now) =>
      usedCode == null &&
      (signedUpAt == null || now.isBefore(signedUpAt!.add(codeWindow)));

  /// Null if [input] can be used now, otherwise why not.
  CodeProblem? checkCode(String input, DateTime now) {
    final code = parse(input);
    if (code == null) return CodeProblem.invalid;
    if (code == myCode) return CodeProblem.own;
    if (usedCode != null) return CodeProblem.alreadyUsed;
    if (!canEnterCode(now)) return CodeProblem.tooLate;
    return null;
  }

  /// The welcome bonus is paid with the next goal the player claims.
  bool get awaitingWelcomeBonus => usedCode != null && !welcomeBonusPaid;

  int rewardedIn(DateTime month) => friends
      .where((f) => f.reward > 0 && f.qualifiedAt != null)
      .where(
        (f) =>
            f.qualifiedAt!.year == month.year &&
            f.qualifiedAt!.month == month.month,
      )
      .length;

  int get earned => friends.fold(0, (sum, f) => sum + f.reward);
}
