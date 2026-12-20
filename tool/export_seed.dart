// Writes the built-in plans and sample games as JSON, for `server/admin.py
// seed` to put in Firestore:
//
//     dart run tool/export_seed.dart > server/seed.json
import 'dart:convert';
import 'dart:io';

import 'package:testora/app/data/demo/demo_games.dart';
import 'package:testora/app/data/demo/demo_plans.dart';

void main() {
  final plans = {
    for (final p in demoPlans)
      p.id: {
        'name': p.name,
        'price': p.price,
        'rewardPercent': p.rewardPercent,
        'color': p.color,
        'offerPercent': p.offerPercent,
        'offerUntil': p.offerUntil?.toIso8601String(),
        'active': true,
      },
  };
  final games = {
    for (final (i, g) in demoGames.indexed)
      g.id: {
        'name': g.name,
        'publisher': g.publisher,
        'genre': g.genre,
        'storeRating': g.storeRating,
        'sizeMb': g.sizeMb,
        'color': g.color,
        'featured': g.featured,
        'tag': g.tag?.name,
        // The Android package, e.g. "com.example.dragonkeep": "Install" opens
        // the game by it. The store page is worked out from it when
        // storeUrl is empty.
        'packageName': '',
        'storeUrl': '',
        'active': true,
        'order': i,
        'goals': [
          // Installing isn't a saved goal: the app adds that step itself.
          for (final goal in g.rewardGoals)
            {
              'id': goal.id,
              'kind': goal.kind.name,
              'title': goal.title,
              'description': goal.description,
              'reward': goal.reward,
              'target': goal.target,
              'unit': goal.unit,
            },
        ],
      },
  };
  stdout.writeln(
    const JsonEncoder.withIndent('  ')
        .convert({'plans': plans, 'games': games}),
  );
}
