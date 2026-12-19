import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/plan.dart';
import '../repositories/task_repository.dart';

/// Brings the plans on sale, and the plan the signed-in user bought, from
/// the server's database into the repository.
class PlanSync {
  PlanSync({
    required this.repository,
    required this.loadPlans,
    required this.membershipOf,
  });

  final TaskRepository repository;

  /// The plans on sale, by ID.
  final Future<Map<String, Map<String, dynamic>>> Function() loadPlans;

  /// A user's bought plan each time it changes; null while they have none.
  final Stream<Map<String, dynamic>?> Function(String userId) membershipOf;

  StreamSubscription<Map<String, dynamic>?>? _membership;

  /// Replaces the built-in plans with the server's. Keeps the built-in ones
  /// when the server can't be reached in time or has no usable plan.
  Future<void> loadCatalog({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    try {
      final documents = await loadPlans().timeout(timeout);
      final plans = <Plan>[
        for (final entry in documents.entries)
          if (entry.value['active'] != false)
            ?Plan.fromServer(entry.key, entry.value),
      ]..sort((a, b) => a.pricePaise.compareTo(b.pricePaise));
      if (plans.isNotEmpty) repository.setPlans(plans);
    } catch (e) {
      debugPrint('Loading the plans failed, using the built-in ones: $e');
    }
  }

  /// Follows the bought plan of [userId]; null (signed out, or a guest)
  /// stops following.
  void followUser(String? userId) {
    _membership?.cancel();
    _membership = null;
    if (userId == null) return;
    _membership = membershipOf(userId).listen((data) {
      final membership = data == null ? null : Membership.fromServer(data);
      if (membership != null) repository.setMembership(membership);
    }, onError: (Object e) => debugPrint('Watching the plan failed: $e'));
  }

  void dispose() => _membership?.cancel();
}
