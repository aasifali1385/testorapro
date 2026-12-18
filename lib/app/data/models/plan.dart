import 'dart:math';

/// A monthly plan. Task rewards are multiplied by [rewardPercent], and tasks
/// can pay out at most [earnLimitPaise] (2x the price) while the plan runs.
///
/// That limit is a maximum, never a promise: players are only paid for tasks
/// they finish.
class Plan {
  const Plan({
    required this.id,
    required this.name,
    required this.pricePaise,
    required this.rewardPercent,
    required this.color,
    this.freeUntil,
  });

  final String id;

  /// Brand name, the same in every language.
  final String name;

  /// Price for one month.
  final int pricePaise;

  /// 100 is the normal task reward, 200 doubles it.
  final int rewardPercent;

  /// ARGB color for the plan's icon and border.
  final int color;

  /// Launch offer: joining costs nothing before this moment.
  final DateTime? freeUntil;

  int get earnLimitPaise => pricePaise * 2;

  /// The last day of the launch offer, for display.
  DateTime? get lastFreeDay =>
      freeUntil?.subtract(const Duration(microseconds: 1));

  bool isFreeOn(DateTime now) => freeUntil != null && now.isBefore(freeUntil!);

  int priceOn(DateTime now) => isFreeOn(now) ? 0 : pricePaise;

  /// When a plan joined at [start] runs out. The launch offer ends on its
  /// own date; a paid plan lasts one month.
  DateTime endFor(DateTime start) =>
      isFreeOn(start) ? freeUntil! : addMonth(start);

  /// "1.5x", "2x".
  String get multiplier => rewardPercent % 100 == 0
      ? '${rewardPercent ~/ 100}x'
      : '${rewardPercent / 100}x';
}

/// The same day and time next month, or that month's last day if it is
/// shorter (31 Jan → 28 Feb).
DateTime addMonth(DateTime date) {
  final d = date.toLocal();
  final lastDay = DateTime(d.year, d.month + 2, 0).day;
  return DateTime(
    d.year,
    d.month + 1,
    min(d.day, lastDay),
    d.hour,
    d.minute,
    d.second,
  );
}

/// The plan a player joined. Keeps the terms agreed at that time, so later
/// changes to the catalog don't affect a running plan.
class Membership {
  const Membership({
    required this.planId,
    required this.rewardPercent,
    required this.earnLimitPaise,
    required this.paidPaise,
    required this.startedAt,
    required this.endsAt,
  });

  factory Membership.join(Plan plan, DateTime now) => Membership(
    planId: plan.id,
    rewardPercent: plan.rewardPercent,
    earnLimitPaise: plan.earnLimitPaise,
    paidPaise: plan.priceOn(now),
    startedAt: now,
    endsAt: plan.endFor(now),
  );

  final String planId;
  final int rewardPercent;
  final int earnLimitPaise;
  final int paidPaise;
  final DateTime startedAt;

  /// First moment the plan no longer applies. Plans never renew by themselves.
  final DateTime endsAt;

  /// The last day the plan covers, for display.
  DateTime get lastDay => endsAt.subtract(const Duration(microseconds: 1));

  bool isActiveOn(DateTime now) =>
      !now.isBefore(startedAt) && now.isBefore(endsAt);

  Map<String, dynamic> toJson() => {
    'planId': planId,
    'rewardPercent': rewardPercent,
    'earnLimitPaise': earnLimitPaise,
    'paidPaise': paidPaise,
    'startedAt': startedAt.toIso8601String(),
    'endsAt': endsAt.toIso8601String(),
  };

  factory Membership.fromJson(Map<String, dynamic> json) => Membership(
    planId: json['planId'] as String,
    rewardPercent: json['rewardPercent'] as int,
    earnLimitPaise: json['earnLimitPaise'] as int,
    paidPaise: json['paidPaise'] as int,
    startedAt: DateTime.parse(json['startedAt'] as String),
    endsAt: DateTime.parse(json['endsAt'] as String),
  );
}
