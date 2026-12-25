import 'models/plan.dart';

/// The monthly plans, cheapest first. Shown until the server's list arrives,
/// and when it can't be reached.
final List<Plan> defaultPlans = [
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
