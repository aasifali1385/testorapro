import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/player_progress.dart';
import '../models/wallet_transaction.dart';
import '../repositories/task_repository.dart';

/// Saves every wallet entry of the signed-in user to the database
/// (`users/{userId}/transactions/{id}`): goal rewards, daily bonuses,
/// referral bonuses and withdrawals. Plan purchases aren't wallet entries;
/// the payment server keeps those in `orders`.
///
/// An entry that couldn't be saved (offline, signed out) is tried again on
/// the next wallet change, the next sign-in and the next app start.
class WalletSync {
  WalletSync({
    required this.repository,
    required this.save,
    required Iterable<String> savedIds,
    required this.onSaved,
    this.timeout = const Duration(seconds: 15),
  }) : _saved = {...savedIds} {
    _changes = repository.changes.listen((_) => _push());
  }

  final TaskRepository repository;

  /// Writes [entries] to the wallet of [userId]; all of them or none.
  final Future<void> Function(String userId, List<WalletTransaction> entries)
  save;

  /// Called with the IDs just saved, to remember them across restarts.
  final void Function(List<String> ids) onSaved;

  final Duration timeout;

  final Set<String> _saved;
  late final StreamSubscription<PlayerProgress> _changes;
  String? _userId;
  bool _saving = false;
  bool _again = false;

  /// Saves to the wallet of [userId] from now on; null (signed out, or a
  /// guest) pauses saving.
  void followUser(String? userId) {
    _userId = userId;
    _push();
  }

  /// The demo's sample history isn't real money, so it stays on the device.
  static bool _isSample(WalletTransaction t) => t.id.startsWith('sample-');

  Future<void> _push() async {
    if (_saving) {
      _again = true;
      return;
    }
    final userId = _userId;
    if (userId == null) return;
    final entries = [
      for (final t in repository.progress.transactions)
        if (!_isSample(t) && !_saved.contains(t.id)) t,
    ];
    if (entries.isEmpty) return;

    _saving = true;
    try {
      await save(userId, entries).timeout(timeout);
      final ids = [for (final t in entries) t.id];
      _saved.addAll(ids);
      onSaved(ids);
    } catch (e) {
      debugPrint('Saving the wallet failed, will try again: $e');
    } finally {
      _saving = false;
    }
    if (_again) {
      _again = false;
      unawaited(_push());
    }
  }

  void dispose() => _changes.cancel();
}
