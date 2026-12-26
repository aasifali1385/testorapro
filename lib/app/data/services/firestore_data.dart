import 'package:cloud_firestore/cloud_firestore.dart';

/// Everything the app reads from and writes to Firestore. Nothing here runs
/// until it is called. The app only reads, except for "I started this goal":
/// orders, plans, memberships and the wallet are written by the server.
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

  /// The games on offer (`games`), by ID, in the order to show them.
  static Future<Map<String, Map<String, dynamic>>> games() async {
    final snapshot = await _db.collection('games').get();
    final docs = [...snapshot.docs]
      ..sort((a, b) {
        final x = a.data()['order'], y = b.data()['order'];
        return (x is num ? x : 1 << 30).compareTo(y is num ? y : 1 << 30);
      });
    return {for (final doc in docs) doc.id: _plain(doc.data())!};
  }

  static DocumentReference<Map<String, dynamic>> _user(String userId) =>
      _db.collection('users').doc(userId);

  /// A user's profile (`users/{userId}`) each time it changes; null until
  /// the server has made it.
  static Stream<Map<String, dynamic>?> profile(String userId) =>
      _user(userId).snapshots().map((snapshot) => _plain(snapshot.data()));

  /// A user's progress in every goal (`users/{userId}/goals`).
  static Stream<List<Map<String, dynamic>>> goals(String userId) =>
      _all(_user(userId).collection('goals'));

  /// A user's whole wallet history (`users/{userId}/transactions`).
  static Stream<List<Map<String, dynamic>>> transactions(String userId) =>
      _all(_user(userId).collection('transactions'));

  /// The friends a user invited (`users/{userId}/friends`).
  static Stream<List<Map<String, dynamic>>> friends(String userId) =>
      _all(_user(userId).collection('friends'));

  /// The games a user opened from the app (`users/{userId}/games`).
  static Stream<List<Map<String, dynamic>>> played(String userId) =>
      _all(_user(userId).collection('games'));

  /// Notes that the user started a goal. This is the
  /// only thing the app may write; see `firestore.rules`.
  static Future<void> markStarted(String userId, String gameId, String goalId) {
    return _user(userId).collection('goals').doc('${gameId}__$goalId').set({
      'gameId': gameId,
      'goalId': goalId,
      'started': true,
      'startedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Every entry of [collection] each time one changes, each with its `id`.
  static Stream<List<Map<String, dynamic>>> _all(
    CollectionReference<Map<String, dynamic>> collection,
  ) => collection.snapshots().map(
    (snapshot) => [
      for (final doc in snapshot.docs) {..._plain(doc.data())!, 'id': doc.id},
    ],
  );

  /// Firestore times as [DateTime], so the rest of the app needs no
  /// Firestore types.
  static Map<String, dynamic>? _plain(Map<String, dynamic>? data) => data?.map(
    (key, value) => MapEntry(key, value is Timestamp ? value.toDate() : value),
  );
}
