import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:testora/app/data/models/plan.dart';
import 'package:testora/app/data/repositories/task_repository.dart';
import 'package:testora/app/data/services/plan_sync.dart';

void main() {
  final now = DateTime(2026, 12, 19, 12);
  late DemoTaskRepository repo;
  late StreamController<Map<String, dynamic>?> saved;
  final asked = <String>[];

  setUp(() {
    repo = DemoTaskRepository(delay: Duration.zero, clock: () => now);
    saved = StreamController.broadcast();
    asked.clear();
  });

  PlanSync sync(Future<Map<String, Map<String, dynamic>>> Function() plans) =>
      PlanSync(
        repository: repo,
        loadPlans: plans,
        membershipOf: (userId) {
          asked.add(userId);
          return saved.stream;
        },
      );

  test('plans are read as the server stores them', () {
    final plan = Plan.fromServer('starter', {
      'name': 'Starter',
      'pricePaise': 4900,
      'rewardPercent': 150.0,
      'color': '#1B8A5A',
      'offerPercent': 50,
      'offerUntil': DateTime(2027),
    })!;
    expect(plan.color, 0xFF1B8A5A);
    expect(plan.rewardPercent, 150);
    expect(plan.priceOn(now), 2450);
    expect(plan.priceOn(DateTime(2027)), 4900);
    // Text dates work too, and a plan without an offer.
    final gold = Plan.fromServer('gold', {
      'name': 'Gold',
      'pricePaise': 19900,
      'rewardPercent': 400,
      'offerUntil': '2027-01-01T00:00:00+05:30',
    })!;
    expect(gold.priceOn(now), 19900);
    expect(gold.color, 0xFF1B8A5A);
    // Entries that can't be sold are left out.
    expect(Plan.fromServer('x', {'name': 'X', 'pricePaise': 0}), isNull);
    expect(
      Plan.fromServer('x', {'pricePaise': 100, 'rewardPercent': 100}),
      isNull,
    );
  });

  test(
    'the server\'s plans replace the built-in ones, cheapest first',
    () async {
      await sync(
        () async => {
          'max': {'name': 'Max', 'pricePaise': 99900, 'rewardPercent': 900},
          'mini': {'name': 'Mini', 'pricePaise': 1900, 'rewardPercent': 120},
          'old': {
            'name': 'Old',
            'pricePaise': 500,
            'rewardPercent': 110,
            'active': false,
          },
          'broken': {'name': 'Broken'},
        },
      ).loadCatalog();
      expect(repo.plans.map((p) => p.id), ['mini', 'max']);
      expect(repo.planById('mini')!.earnLimitPaise, 3800);
      expect(repo.planById('starter'), isNull);
    },
  );

  test('the built-in plans stay when the server has none or fails', () async {
    await sync(() async => {}).loadCatalog();
    expect(repo.plans.first.id, 'starter');
    await sync(() async => throw StateError('offline')).loadCatalog();
    expect(repo.plans, hasLength(4));
    await sync(() => Completer<Map<String, Map<String, dynamic>>>().future)
        .loadCatalog(timeout: const Duration(milliseconds: 10));
    expect(repo.plans, hasLength(4));
  });

  test('the plan the server saved for the user is taken over', () async {
    final plans = sync(() async => {});
    plans.followUser('user-1');
    expect(asked, ['user-1']);

    saved.add(null);
    await pumpEventQueue();
    expect(repo.progress.membership, isNull);

    saved.add({
      'planId': 'silver',
      'rewardPercent': 200,
      'earnLimitPaise': 19800,
      'paidPaise': 9900,
      'startedAt': DateTime(2026, 12, 19, 11),
      'endsAt': DateTime(2027, 1, 19, 11),
      'orderId': 'ORD261219AAAAAAAAAA',
    });
    await pumpEventQueue();
    final membership = repo.progress.activePlan(now)!;
    expect(membership.planId, 'silver');
    expect(membership.rewardPercent, 200);
    expect(membership.paymentRef, 'ORD261219AAAAAAAAAA');
    expect(membership.endsAt, DateTime(2027, 1, 19, 11));

    // An entry with something missing changes nothing.
    saved.add({'planId': 'gold'});
    await pumpEventQueue();
    expect(repo.progress.membership!.planId, 'silver');

    // Signed out: no longer followed.
    plans.followUser(null);
    saved.add({
      'planId': 'gold',
      'rewardPercent': 400,
      'earnLimitPaise': 39800,
      'paidPaise': 19900,
      'startedAt': DateTime(2026, 12, 19, 11),
      'endsAt': DateTime(2027, 1, 19, 11),
    });
    await pumpEventQueue();
    expect(repo.progress.membership!.planId, 'silver');
  });
}
