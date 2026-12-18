import 'dart:math';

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
    this.rewardPaise = 0,
  });

  final String id;
  final String name;
  final DateTime joinedAt;

  /// When the friend claimed their first goal. Null until then.
  final DateTime? qualifiedAt;

  /// What the player got for this friend: 0 if the monthly cap was full.
  final int rewardPaise;

  bool get qualified => qualifiedAt != null;

  ReferralFriend qualify(DateTime at, int reward) => ReferralFriend(
    id: id,
    name: name,
    joinedAt: joinedAt,
    qualifiedAt: at,
    rewardPaise: reward,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'joinedAt': joinedAt.toIso8601String(),
    'qualifiedAt': qualifiedAt?.toIso8601String(),
    'rewardPaise': rewardPaise,
  };

  factory ReferralFriend.fromJson(Map<String, dynamic> json) {
    final qualified = json['qualifiedAt'] as String?;
    return ReferralFriend(
      id: json['id'] as String,
      name: json['name'] as String,
      joinedAt: DateTime.parse(json['joinedAt'] as String),
      qualifiedAt: qualified == null ? null : DateTime.parse(qualified),
      rewardPaise: json['rewardPaise'] as int? ?? 0,
    );
  }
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
  static const inviterRewardPaise = 1000;

  /// Paid to the friend when they claim their first goal after using a code.
  static const welcomeBonusPaise = 500;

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

  static String newCode(Random random) => String.fromCharCodes(
    List.generate(
      codeLength,
      (_) => _alphabet.codeUnitAt(random.nextInt(_alphabet.length)),
    ),
  );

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
      .where((f) => f.rewardPaise > 0 && f.qualifiedAt != null)
      .where(
        (f) =>
            f.qualifiedAt!.year == month.year &&
            f.qualifiedAt!.month == month.month,
      )
      .length;

  /// What the player gets if a friend qualifies at [now].
  int rewardFor(DateTime now) =>
      rewardedIn(now) < monthlyRewardCap ? inviterRewardPaise : 0;

  int get earnedPaise => friends.fold(0, (sum, f) => sum + f.rewardPaise);

  Referrals copyWith({
    String? myCode,
    DateTime? signedUpAt,
    String? usedCode,
    DateTime? usedCodeAt,
    bool? welcomeBonusPaid,
    List<ReferralFriend>? friends,
  }) => Referrals(
    myCode: myCode ?? this.myCode,
    signedUpAt: signedUpAt ?? this.signedUpAt,
    usedCode: usedCode ?? this.usedCode,
    usedCodeAt: usedCodeAt ?? this.usedCodeAt,
    welcomeBonusPaid: welcomeBonusPaid ?? this.welcomeBonusPaid,
    friends: friends ?? this.friends,
  );

  Map<String, dynamic> toJson() => {
    'myCode': myCode,
    'signedUpAt': signedUpAt?.toIso8601String(),
    'usedCode': usedCode,
    'usedCodeAt': usedCodeAt?.toIso8601String(),
    'welcomeBonusPaid': welcomeBonusPaid,
    'friends': [for (final f in friends) f.toJson()],
  };

  factory Referrals.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) {
      final value = json[key] as String?;
      return value == null ? null : DateTime.parse(value);
    }

    return Referrals(
      myCode: json['myCode'] as String? ?? '',
      signedUpAt: date('signedUpAt'),
      usedCode: json['usedCode'] as String?,
      usedCodeAt: date('usedCodeAt'),
      welcomeBonusPaid: json['welcomeBonusPaid'] as bool? ?? false,
      friends: [
        for (final f in json['friends'] as List<dynamic>? ?? const [])
          ReferralFriend.fromJson(f as Map<String, dynamic>),
      ],
    );
  }
}
