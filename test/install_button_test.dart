import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:testora/app/data/models/game_offer.dart';
import 'package:testora/app/data/repositories/server_task_repository.dart';
import 'package:testora/app/data/repositories/task_repository.dart';
import 'package:testora/app/data/services/game_launcher.dart';
import 'package:testora/app/data/services/wallet_api.dart';
import 'package:testora/app/modules/game/controllers/game_controller.dart';

class _NoApi implements WalletApi {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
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
      asked.add((call.arguments as Map)['appId'] as String);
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
  Future<GameController> open(String storeUrl) async {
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
        installedGames: () => {},
        markInstalled: (_) {},
        openGame: GameLauncher.open,
      ),
      api: _NoApi(),
    );
    addTearDown(repository.dispose);
    await repository.loadGames();
    Get.put<TaskRepository>(repository);
    final GameOffer game = repository.games.single;
    return Get.put(GameController(game));
  }

  test('Install opens the Play Store page, then the installed game', () async {
    final controller = await open(page);
    await controller.install();
    expect(opened, [page]);
    expect(controller.isInstalled, isFalse);

    // Back from the store with the game installed.
    onPhone = true;
    await controller.install();
    expect(asked, ['com.test.dragon', 'com.test.dragon']);
    expect(opened, [page], reason: 'the game opens, not the store');
    expect(controller.isInstalled, isTrue);

    // Removed from the phone again: back to the store.
    onPhone = false;
    await controller.install();
    expect(opened, [page, page]);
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
    expect(controller.isInstalled, isFalse);
  });
}
