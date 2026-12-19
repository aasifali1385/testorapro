import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/wallet_transaction.dart';

/// Everything the app reads from and writes to Firestore. Nothing here runs
/// until it is called. Orders, plans and memberships are only read (the
/// payment server writes them); the wallet history is written by the app.
abstract final class FirestoreData {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  /// One order (`orders/{orderId}`) each time it changes; null while it
  /// doesn't exist.
  static Stream<Map<String, dynamic>?> order(String orderId) => _db
      .collection('orders')
      .doc(orderId)
      .snapshots()
      .map((snapshot) => _plain(snapshot.data()));

  /// The plans on sale (`plans`), by ID.
  static Future<Map<String, Map<String, dynamic>>> plans() async {
    final snapshot = await _db.collection('plans').get();
    return {for (final doc in snapshot.docs) doc.id: _plain(doc.data())!};
  }

  /// The plan a user bought (`memberships/{userId}`) each time it changes;
  /// null while they have none.
  static Stream<Map<String, dynamic>?> membership(String userId) => _db
      .collection('memberships')
      .doc(userId)
      .snapshots()
      .map((snapshot) => _plain(snapshot.data()));

  /// Adds [entries] to a user's wallet history
  /// (`users/{userId}/transactions/{id}`), all of them or none. Saving the
  /// same entry again changes nothing.
  static Future<void> saveTransactions(
    String userId,
    List<WalletTransaction> entries,
  ) {
    final wallet = _db
        .collection('users')
        .doc(userId)
        .collection('transactions');
    final batch = _db.batch();
    for (final t in entries) {
      batch.set(wallet.doc(t.id), {
        'kind': t.kind.name,
        'title': t.title,
        'subtitle': t.subtitle,
        'amountPaise': t.amountPaise,
        'balanceAfterPaise': t.balanceAfterPaise,
        'createdAt': Timestamp.fromDate(t.createdAt),
      });
    }
    return batch.commit();
  }

  /// Firestore times as [DateTime], so the rest of the app needs no
  /// Firestore types.
  static Map<String, dynamic>? _plain(Map<String, dynamic>? data) => data?.map(
    (key, value) => MapEntry(key, value is Timestamp ? value.toDate() : value),
  );
}
