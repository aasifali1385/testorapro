import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testora/app/core/widgets/game_icon.dart';
import 'package:testora/app/data/models/game_offer.dart';

/// A real 1 x 1 PNG.
final picture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

void main() {
  GameOffer game(Object? iconUrl) => GameOffer.fromServer('dragon', {
    'name': 'Dragon Keep',
    'iconUrl': iconUrl,
    'goals': [
      {'id': 'play', 'kind': 'playTime', 'title': 'Play', 'reward': 3},
    ],
  })!;

  test('only an https address is used', () {
    expect(game(' https://a.test/i.png ').iconUrl, 'https://a.test/i.png');
    expect(game('http://a.test/i.png').iconUrl, isNull);
    expect(game('').iconUrl, isNull);
    expect(game(null).iconUrl, isNull);
    expect(game(5).iconUrl, isNull);
  });

  testWidgets('without a picture the initials are shown', (tester) async {
    await tester.pumpWidget(MaterialApp(home: GameIcon(game: game(null))));
    expect(find.text('DK'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  /// Shows the icon from a server on this PC that answers [status].
  Future<void> showFrom(WidgetTester tester, int status) async {
    await tester.runAsync(() async {
      final server = await HttpServer.bind('127.0.0.1', 0);
      server.listen((request) {
        request.response
          ..statusCode = status
          ..add(picture)
          ..close();
      });
      // The tests' own HTTP client refuses every request.
      final overrides = HttpOverrides.current;
      HttpOverrides.global = null;
      debugNetworkImageHttpClientProvider = HttpClient.new;
      try {
        final offer = GameOffer(
          id: 'dragon',
          name: 'Dragon Keep',
          publisher: '',
          genre: '',
          storeRating: 0,
          sizeMb: 0,
          color: 0xFF1B8A5A,
          goals: const [GameOffer.installStep],
          storeUrl: '',
          iconUrl: 'http://127.0.0.1:${server.port}/$status.png',
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Center(child: GameIcon(game: offer)),
          ),
        );
        expect(find.text('DK'), findsOneWidget, reason: 'while loading');
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
        }
      } finally {
        debugNetworkImageHttpClientProvider = null;
        HttpOverrides.global = overrides;
        await server.close(force: true);
      }
    });
  }

  testWidgets('the picture takes the place of the initials', (tester) async {
    await showFrom(tester, 200);
    expect(find.text('DK'), findsNothing);
    expect(find.byType(RawImage), findsOneWidget);
    expect(tester.getSize(find.byType(GameIcon)), const Size(56, 56));
  });

  testWidgets('a picture that fails leaves the initials', (tester) async {
    await showFrom(tester, 404);
    expect(find.text('DK'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
