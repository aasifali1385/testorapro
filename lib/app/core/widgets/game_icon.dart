import 'package:flutter/material.dart';

import '../../data/models/game_offer.dart';

/// Rounded tile with the game's initials, standing in for its store icon.
/// With [heroTag] it flies between screens.
class GameIcon extends StatelessWidget {
  const GameIcon({super.key, required this.game, this.size = 56, this.heroTag});

  final GameOffer game;
  final double size;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final color = Color(game.color);
    final tile = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, Color.lerp(color, Colors.black, 0.35)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.26),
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
