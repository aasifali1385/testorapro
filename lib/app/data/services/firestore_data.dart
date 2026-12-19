import 'package:cloud_firestore/cloud_firestore.dart';

/// Everything the app reads straight from Firestore. Nothing here runs until
/// it is called, and the app never writes: the payment server does that.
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

  /// Firestore times as [DateTime], so the rest of the app needs no
  /// Firestore types.
  static Map<String, dynamic>? _plain(Map<String, dynamic>? data) => data?.map(
    (key, value) => MapEntry(key, value is Timestamp ? value.toDate() : value),
  );
}
