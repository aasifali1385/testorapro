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
    this.reward = 0,
    this.target = 1,
    this.unit = '',
  });

  /// Reads a goal as the server's database stores it (inside `games/{id}`).
  /// Null when a needed value is missing or wrong.
  static GameGoal? fromServer(Object? data) {
    if (data is! Map) return null;
    final id = data['id'];
    final title = data['title'];
    final kind = GoalKind.values.asNameMap()[data['kind']];
    if (id is! String || id.isEmpty || title is! String || kind == null) {
      return null;
    }
    final reward = _whole(data['reward']) ?? 0;
    final target = _whole(data['target']) ?? 1;
    final description = data['description'];
    final unit = data['unit'];
    return GameGoal(
      id: id,
      kind: kind,
      title: title,
      description: description is String ? description : '',
      reward: reward < 0 ? 0 : reward,
      target: target < 1 ? 1 : target,
      unit: unit is String ? unit : '',
    );
  }

  final String id;
  final GoalKind kind;
  final String title;
  final String description;

  /// Normal reward in rupees; plans multiply it (see
  /// `PlayerProgress.rewardFor`). The install goal pays nothing: rewards are for playing,
  /// never for installs, ratings or reviews: paying for those can get the
  /// publisher's game removed from the Play Store.
  final int reward;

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
    required this.storeUrl,
    this.iconUrl,
    this.featured = false,
    this.tag,
  });

  /// The first step of every game. It isn't saved as a goal in the database:
  /// the app adds it, and it is done once the game was opened from the app.
  static const installStep = GameGoal(
    id: 'install',
    kind: GoalKind.install,
    title: 'Install from Play Store',
    description: '',
  );

  /// Reads a game as the server's database stores it (`games/{id}`). Null
  /// when it is switched off, has no name or has no goal that pays, so a bad
  /// entry is left out.
  static GameOffer? fromServer(String id, Map<String, dynamic> data) {
    final name = data['name'];
    if (data['active'] == false || name is! String || name.isEmpty) {
      return null;
    }
    final goals = [
      for (final goal in data['goals'] is List ? data['goals'] as List : [])
        ?GameGoal.fromServer(goal),
    ].where((g) => g.kind != GoalKind.install).toList();
    if (goals.isEmpty) return null;
    final publisher = data['publisher'];
    final genre = data['genre'];
    final rating = data['storeRating'];
    final color = data['color'];
    final storeUrl = _text(data['storeUrl']);
    final iconUrl = _text(data['iconUrl']);
    return GameOffer(
      id: id,
      name: name,
      publisher: publisher is String ? publisher : '',
      genre: genre is String ? genre : '',
      storeRating: rating is num ? rating.toDouble() : 0,
      sizeMb: _whole(data['sizeMb']) ?? 0,
      color: color is num ? color.toInt() : 0xFF1B8A5A,
      goals: [installStep, ...goals],
      // Browsers and Android don't load pictures from plain http.
      iconUrl: iconUrl != null && iconUrl.startsWith('https://')
          ? iconUrl
          : null,
      featured: data['featured'] == true,
      tag: GameTag.values.asNameMap()[data['tag']],
      storeUrl:
          storeUrl ??
          // Not filled in: search the store for the game.
          Uri.https('play.google.com', '/store/search', {
            'q': name,
            'c': 'apps',
          }).toString(),
    );
  }

  final String id;
  final String name;
  final String publisher;
  final String genre;

  /// The game's own Play Store rating, shown for information.
  final double storeRating;
  final int sizeMb;

  /// Brand color as ARGB, used for the game's page and its icon tile.
  final int color;

  /// The picture shown as the game's icon. Null shows a tile with [initials].
  final String? iconUrl;
  final List<GameGoal> goals;

  /// Shown in the Home carousel.
  final bool featured;

  /// Optional badge, e.g. [GameTag.hot].
  final GameTag? tag;

  /// The game's Play Store page, opened by "Install" when the game isn't on
  /// the phone. A Play Store search for its name when the database has no
  /// link.
  final String storeUrl;

  /// Which app [storeUrl] is for:
  /// "https://play.google.com/store/apps/details?id=com.example.game" →
  /// "com.example.game". Null for any other link.
  String? get appId {
    final uri = Uri.tryParse(storeUrl);
    if (uri == null ||
        uri.host != 'play.google.com' ||
        uri.path != '/store/apps/details') {
      return null;
    }
    final id = uri.queryParameters['id']?.trim() ?? '';
    return RegExp(r'^[A-Za-z0-9_.]+$').hasMatch(id) ? id : null;
  }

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

/// The text without spaces around it; null when there is none.
String? _text(Object? value) {
  final text = value is String ? value.trim() : '';
  return text.isEmpty ? null : text;
}

int? _whole(Object? value) =>
    value is num && value == value.roundToDouble() ? value.toInt() : null;
