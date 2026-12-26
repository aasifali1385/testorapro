import 'package:flutter/material.dart';

import '../../data/models/game_offer.dart';

/// The game's icon: the picture at [GameOffer.iconUrl], or a tile with the
/// game's initials when there is none or while it can't be loaded. With [heroTag] it flies between screens.
class GameIcon extends StatelessWidget {
  const GameIcon({super.key, required this.game, this.size = 56, this.heroTag});

  final GameOffer game;
  final double size;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final color = Color(game.color);
    final letters = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, Color.lerp(color, Colors.black, 0.35)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Text(
        game.initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.36,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    final url = game.iconUrl;
    final tile = ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.26),
      child: url == null
          ? letters
          : Image.network(
              url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              // A store icon is far bigger than the tile.
              cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                  .round(),
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
              frameBuilder: (_, picture, frame, _) =>
                  frame == null ? letters : picture,
              errorBuilder: (_, _, _) => letters,
            ),
    );
    final tag = heroTag;
    return tag == null ? tile : Hero(tag: tag, child: tile);
  }
}

/// Icon for each kind of goal.
IconData goalIcon(GoalKind kind) => switch (kind) {
  GoalKind.install => Icons.download_rounded,
  GoalKind.playTime => Icons.timer_rounded,
  GoalKind.levels => Icons.flag_rounded,
  GoalKind.collect => Icons.diamond_rounded,
  GoalKind.streak => Icons.local_fire_department_rounded,
  GoalKind.achievement => Icons.emoji_events_rounded,
  GoalKind.feedback => Icons.rate_review_rounded,
};
