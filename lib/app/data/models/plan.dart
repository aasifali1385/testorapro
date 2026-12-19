import 'dart:math';

/// A monthly plan. Task rewards are multiplied by [rewardPercent], and tasks
/// can pay out at most [earnLimit] (2x the price) while the plan runs.
///
/// That limit is a maximum, never a promise: players are only paid for tasks
/// they finish.
class Plan {
  const Plan({
    required this.id,
    required this.name,
    required this.price,
    required this.rewardPercent,
    required this.color,
    this.offerPercent = 0,
    this.offerUntil,
  });

  /// Reads a plan as the server's database stores it (`plans/{id}`). Null
  /// when a needed value is missing or wrong, so a bad entry is left out.
  static Plan? fromServer(String id, Map<String, dynamic> data) {
    final name = data['name'];
    final price = _whole(data['price']);
    final reward = _whole(data['rewardPercent']);
    if (name is! String || name.isEmpty) return null;
    if (price == null || price <= 0 || reward == null || reward <= 0) {
      return null;
    }
    final offer = _whole(data['offerPercent']) ?? 0;
    return Plan(
      id: id,
      name: name,
      price: price,
      rewardPercent: reward,
      color: _color(data['color']) ?? 0xFF1B8A5A,
      offerPercent: offer > 0 && offer < 100 ? offer : 0,
      offerUntil: _time(data['offerUntil']),
    );
  }

  final String id;

  /// Brand name, the same in every language.
  final String name;

  /// Price for one month.
  final int price;

  /// 100 is the normal task reward, 200 doubles it.
  final int rewardPercent;

  /// ARGB color for the plan's icon and border.
  final int color;

  /// Launch offer: this much off the price (50 = half price) for anyone
  /// joining before [offerUntil].
  final int offerPercent;
  final DateTime? offerUntil;

  /// Always 2x the full price, with or without an offer.
  int get earnLimit => price * 2;

  /// The last day of the launch offer, for display.
  DateTime? get lastOfferDay =>
      offerUntil?.subtract(const Duration(microseconds: 1));

  bool hasOfferOn(DateTime now) =>
      offerPercent > 0 && offerUntil != null && now.isBefore(offerUntil!);

  /// What joining costs at [now].
  int priceOn(DateTime now) =>
      hasOfferOn(now) ? percentOf(price, 100 - offerPercent) : price;

  /// A plan joined at [start] lasts one month.
  DateTime endFor(DateTime start) => addMonth(start);

  /// "1.5x", "2x".
  String get multiplier => rewardPercent % 100 == 0
      ? '${rewardPercent ~/ 100}x'
      : '${rewardPercent / 100}x';
}

int? _whole(Object? value) =>
    value is num && value == value.roundToDouble() ? value.toInt() : null;

/// A time from the database, or text like "2027-01-01T00:00:00+05:30".
DateTime? _time(Object? value) => switch (value) {
  DateTime() => value.toLocal(),
  String() => DateTime.tryParse(value)?.toLocal(),
  _ => null,
};

/// "#1B8A5A" or an ARGB number.
int? _color(Object? value) {
  if (value is num) return value.toInt();
  if (value is! String) return null;
  final hex = value.replaceFirst('#', '');
  final rgb = hex.length == 6 ? int.tryParse(hex, radix: 16) : null;
  return rgb == null ? null : 0xFF000000 | rgb;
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
    required this.earnLimit,
    required this.paid,
    required this.startedAt,
    required this.endsAt,
    this.paymentRef,
  });

  factory Membership.join(Plan plan, DateTime now, {String? paymentRef}) =>
      Membership(
        planId: plan.id,
        rewardPercent: plan.rewardPercent,
        earnLimit: plan.earnLimit,
        paid: plan.priceOn(now),
        startedAt: now,
        endsAt: plan.endFor(now),
        paymentRef: paymentRef,
      );

  /// Reads a bought plan as the server's database stores it
  /// (`memberships/{userId}`). Null when a needed value is missing.
  static Membership? fromServer(Map<String, dynamic> data) {
    final planId = data['planId'];
    final reward = _whole(data['rewardPercent']);
    final limit = _whole(data['earnLimit']);
    final paid = _whole(data['paid']);
    final startedAt = _time(data['startedAt']);
    final endsAt = _time(data['endsAt']);
    if (planId is! String ||
        reward == null ||
        limit == null ||
        paid == null ||
        startedAt == null ||
        endsAt == null) {
      return null;
    }
    final orderId = data['orderId'];
    return Membership(
      planId: planId,
      rewardPercent: reward,
      earnLimit: limit,
      paid: paid,
      startedAt: startedAt,
      endsAt: endsAt,
      paymentRef: orderId is String ? orderId : null,
    );
  }

  final String planId;
  final int rewardPercent;
  final int earnLimit;
  final int paid;
  final DateTime startedAt;

  /// The payment server's order ID for the payment.
  final String? paymentRef;

  /// First moment the plan no longer applies. Plans never renew by themselves.
  final DateTime endsAt;

  /// The last day the plan covers, for display.
  DateTime get lastDay => endsAt.subtract(const Duration(microseconds: 1));

  bool isActiveOn(DateTime now) =>
      !now.isBefore(startedAt) && now.isBefore(endsAt);

  Map<String, dynamic> toJson() => {
    'planId': planId,
    'rewardPercent': rewardPercent,
    'earnLimit': earnLimit,
    'paid': paid,
    'startedAt': startedAt.toIso8601String(),
    'paymentRef': paymentRef,
    'endsAt': endsAt.toIso8601String(),
  };

  factory Membership.fromJson(Map<String, dynamic> json) => Membership(
    planId: json['planId'] as String,
    rewardPercent: json['rewardPercent'] as int,
    earnLimit: json['earnLimit'] as int,
    paid: json['paid'] as int,
    startedAt: DateTime.parse(json['startedAt'] as String),
    endsAt: DateTime.parse(json['endsAt'] as String),
    paymentRef: json['paymentRef'] as String?,
  );
}

/// [percent]% of [rupees], to the nearest whole rupee (halves go up):
/// 50% of ₹49 is ₹25. The payment server rounds the same way.
int percentOf(int rupees, int percent) => (rupees * percent + 50) ~/ 100;
