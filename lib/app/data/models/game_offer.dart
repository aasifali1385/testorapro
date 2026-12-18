/// What a goal asks the player to do. Decides the goal's icon and wording.
enum GoalKind {
  install,
  playTime,
  levels,
  collect,
  streak,
  achievement,
  feedback,
}

/// Badge shown on a game card.
enum GameTag { hot, newGame, highReward }

/// Where a goal is for the current user.
enum GoalStatus {
  /// The game must be installed first.
  locked,

  /// Goals unlock one at a time, in order: an earlier goal comes first.
  upcoming,

  /// Next in line, but the player already finished a goal in this game
  /// today. It unlocks tomorrow.
  tomorrow,
  available,
  inProgress,

  /// Target reached; the reward can be claimed.
  completed,
  claimed,
}

/// One goal inside a game offer, e.g. "Clear 3 levels".
class GameGoal {
  const GameGoal({
    required this.id,
    required this.kind,
    required this.title,
    required this.description,
    this.rewardPaise = 0,
    this.target = 1,
    this.unit = '',
  });

  final String id;
  final GoalKind kind;
  final String title;
  final String description;

  /// Normal reward in paise; plans multiply it (see
  /// `PlayerProgress.rewardFor`). The install goal pays nothing: rewards are for playing,
  /// never for installs, ratings or reviews: paying for those can get the
  /// publisher's game removed from the Play Store.
  final int rewardPaise;

  /// How much progress completes the goal, in [unit] (e.g. 5 minutes).
  final int target;
  final String unit;

  bool get hasProgressBar => target > 1;
}

/// A game from a publisher, with the goals a player can complete in it.
class GameOffer {
  const GameOffer({
    required this.id,
    required this.name,
    required this.publisher,
    required this.genre,
    required this.storeRating,
    required this.sizeMb,
    required this.color,
    required this.goals,
    this.featured = false,
    this.tag,
  });

  final String id;
  final String name;
  final String publisher;
  final String genre;

  /// The game's own Play Store rating, shown for information.
  final double storeRating;
  final int sizeMb;

  /// Brand color as ARGB, used for the game's icon tile.
  final int color;
  final List<GameGoal> goals;

  /// Shown in the Home carousel.
  final bool featured;

  /// Optional badge, e.g. [GameTag.hot].
  final GameTag? tag;

  /// Goals that pay a reward (everything except installing).
  Iterable<GameGoal> get rewardGoals =>
      goals.where((g) => g.kind != GoalKind.install);

  int get rewardGoalCount => rewardGoals.length;

  /// "Pixel Farm Tycoon" → "PF".
  String get initials => name
      .split(' ')
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => w[0].toUpperCase())
      .join();

  GameGoal get installGoal =>
      goals.firstWhere((g) => g.kind == GoalKind.install);
}
