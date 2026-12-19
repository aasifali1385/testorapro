import '../models/plan.dart';

/// The monthly plans, cheapest first. Each multiplier is high enough that the
/// demo games can fill the plan's earning limit (checked in demo_test.dart).
final List<Plan> demoPlans = [
  Plan(
    id: 'starter',
    name: 'Starter',
    price: 49,
    rewardPercent: 150,
    color: 0xFF1B8A5A,
    // Half price through 31 December 2026.
    offerPercent: 50,
    offerUntil: DateTime(2027),
  ),
  const Plan(
    id: 'silver',
    name: 'Silver',
    price: 99,
    rewardPercent: 200,
    color: 0xFF5B7083,
  ),
  const Plan(
    id: 'gold',
    name: 'Gold',
    price: 199,
    rewardPercent: 400,
    color: 0xFFB07A00,
  ),
  const Plan(
    id: 'platinum',
    name: 'Platinum',
    price: 499,
    rewardPercent: 800,
    color: 0xFF5B4B9A,
  ),
];
