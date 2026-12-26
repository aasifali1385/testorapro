import '../models/game_offer.dart';
import '../models/plan.dart';
import '../models/player_progress.dart';
import '../models/referral.dart';
import '../models/wallet_transaction.dart';

/// The app's single source of game offers and player progress.
///
/// Plain Dart on purpose (no GetX types), so it can be backed by any server
/// and tested without Flutter. Controllers listen to [changes] and keep their
/// own reactive copy. The app uses `ServerTaskRepository`; tests use a fake.
abstract class TaskRepository {
  List<GameOffer> get games;
  GameOffer? gameById(String id);

  /// Monthly plans, cheapest first.
  List<Plan> get plans;
  Plan? planById(String? id);

  /// Replaces the plans on sale with the server's list.
  void setPlans(List<Plan> plans);

  /// Takes over the plan the server has saved for the player. The server
  /// decides, so this isn't checked against the current plan.
  void setMembership(Membership membership);

  /// The latest progress.
  PlayerProgress get progress;

  /// Emits the new progress after every change.
  Stream<PlayerProgress> get changes;

  /// The current time, as the repository sees it. Daily rules (one goal per
  /// game per day, check-in) use this, so tests can move the clock.
  DateTime now();

  /// Gets ready to open [game], so that [start] can do it at once. Browsers
  /// only open an app right after a tap.
  Future<void> prepare(GameOffer game);

  /// Opens the game (or its store page when it isn't installed) to install it
  /// or to work on a goal. Throws [StateError] if the goal isn't open today
  /// (see [PlayerProgress.statusOf]). False when nothing could be opened.
  Future<bool> start(GameOffer game, GameGoal goal);

  /// Ask how far the player has got. Throws [StateError] if
  /// the goal isn't open today.
  Future<void> checkProgress(GameOffer game, GameGoal goal);

  /// Adds a completed goal's reward to the wallet, at the plan's rate and
  /// within its earning limit. Null if not claimable.
  Future<WalletTransaction?> claim(GameOffer game, GameGoal goal);

  /// Joins [plan] for a month (or until its free offer ends). Throws
  /// [StateError] if the player can't move to it (see
  /// [PlayerProgress.canJoin]).
  Future<void> joinPlan(Plan plan, {String? paymentRef});

  /// Signs the player up with a friend's invite code. Their welcome bonus is
  /// paid with the next goal they claim. Throws [ReferralException] if the
  /// code can't be used (see [Referrals.checkCode]).
  Future<void> useReferralCode(String code);

  /// Today's check-in bonus. Null if already checked in today.
  Future<WalletTransaction?> checkIn();

  /// Withdraws the whole balance to [upiId].
  Future<WalletTransaction> withdraw(String upiId);
}
