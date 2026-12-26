import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:testora/app/data/models/game_offer.dart';
import 'package:testora/app/data/repositories/server_task_repository.dart';
import 'package:testora/app/data/repositories/task_repository.dart';
import 'package:testora/app/data/services/game_launcher.dart';
import 'package:testora/app/data/services/wallet_api.dart';
import 'package:testora/app/modules/game/game_controller.dart';

class _PlayApi implements WalletApi {
  @override
  Future<Map<String, dynamic>> signIn() async => {'ok': true};

  @override
  Future<Map<String, dynamic>> play(String gameId) async => {
    'ok': true,
    'code': 'TODAYSCODE',
    'day': '2026-12-20',
  };

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// A server that doesn't know about play codes.
class _OldServer extends _PlayApi {
  @override
  Future<Map<String, dynamic>> play(String gameId) async =>
      throw const WalletFailure('unknown_action');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const games = MethodChannel('testora/games');
  const links = MethodChannel('plugins.flutter.io/url_launcher');
  const page = 'https://play.google.com/store/apps/details?id=com.test.dragon';

  late List<String> asked;
  late List<String> opened;
  late bool onPhone;

  setUp(() {
    Get.testMode = true;
    asked = [];
    opened = [];
    onPhone = false;
    messenger.setMockMethodCallHandler(games, (call) async {
      final asking = call.arguments as Map;
      asked.add('${asking['appId']} ${asking['link']}');
      return onPhone;
    });
    messenger.setMockMethodCallHandler(links, (call) async {
      if (call.method == 'launch') {
        opened.add((call.arguments as Map)['url'] as String);
      }
      return true;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(games, null);
    messenger.setMockMethodCallHandler(links, null);
    Get.reset();
  });

  /// The game page of a game whose database entry has this store link.
  Future<GameController> open(String storeUrl, {WalletApi? api}) async {
    final repository = ServerTaskRepository(
      data: PlayerData(
        loadGames: () async => {
          'dragon': {
            'name': 'Dragon Keep',
            'storeUrl': storeUrl,
            'goals': [
              {'id': 'play', 'kind': 'playTime', 'title': 'Play', 'reward': 3},
            ],
          },
        },
        profile: (_) => const Stream.empty(),
        goals: (_) => const Stream.empty(),
        transactions: (_) => const Stream.empty(),
        friends: (_) => const Stream.empty(),
        markStarted: (_, _, _) async {},
        played: (_) => const Stream.empty(),
        openGame: GameLauncher.open,
      ),
      api: api ?? _PlayApi(),
      clock: () => DateTime.utc(2026, 12, 20, 6),
    );
    addTearDown(repository.dispose);
    await repository.loadGames();
    repository.followUser('u1');
    Get.put<TaskRepository>(repository);
    final GameOffer game = repository.games.single;
    return Get.put(GameController(game));
  }

  test('Install opens the Play Store page, then the installed game', () async {
    final controller = await open(page);
    await controller.install();
    expect(opened, [page]);

    // Back from the store with the game installed.
    onPhone = true;
    await controller.install();
    const link = 'com.test.dragon testoraplay://play?code=TODAYSCODE';
    expect(asked, [link, link]);
    expect(opened, [page], reason: 'the game opens, not the store');

    // Removed from the phone again: back to the store.
    onPhone = false;
    await controller.install();
    expect(opened, [page, page]);
  });

  test('without a code from the server Install opens the store', () async {
    onPhone = true;
    final controller = await open(page, api: _OldServer());
    await controller.install();
    expect(asked, isEmpty);
    expect(opened, [page]);
  });

  test('a link to another site is opened as it is', () async {
    final controller = await open('https://example.com/game?id=com.test.x');
    await controller.install();
    expect(asked, isEmpty);
    expect(opened, ['https://example.com/game?id=com.test.x']);
  });

  test('Install searches the Play Store when no link is saved', () async {
    final controller = await open('');
    await controller.install();
    expect(opened, [
      'https://play.google.com/store/search?q=Dragon+Keep&c=apps',
    ]);
  });

  test('Android browsers get one link for the game and the store', () {
    final link = GameLauncher.webLink('com.test.dragon', 'TODAYSCODE', page);
    expect(
      link,
      'intent://play?code=TODAYSCODE#Intent;scheme=testoraplay;'
      'package=com.test.dragon;S.browser_fallback_url='
      'https%3A%2F%2Fplay.google.com%2Fstore%2Fapps%2Fdetails'
      '%3Fid%3Dcom.test.dragon;end',
    );
    // Opening it must not change it.
    expect(Uri.parse(link).toString(), link);
  });

  test('only a real Play Store link names an app', () {
    String? appId(String storeUrl) => GameOffer.fromServer('g', {
      'name': 'G',
      'storeUrl': storeUrl,
      'goals': [
        {'id': 'play', 'kind': 'playTime', 'title': 'Play', 'reward': 3},
      ],
    })!.appId;
    expect(appId(page), 'com.test.dragon');
    expect(appId('$page&hl=hi'), 'com.test.dragon');
    expect(appId(''), isNull);
    expect(appId('https://example.com/store/apps/details?id=a.b'), isNull);
    expect(appId('$page;end'), isNull, reason: 'would break the link');
  });
}
