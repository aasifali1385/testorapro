import 'package:flutter_test/flutter_test.dart';
import 'package:testora/app/data/models/wallet_transaction.dart';
import 'package:testora/app/data/repositories/task_repository.dart';
import 'package:testora/app/data/services/wallet_sync.dart';

void main() {
  var now = DateTime(2026, 12, 19, 12);
  late DemoTaskRepository repo;
  late List<(String, List<WalletTransaction>)> writes;
  late List<String> remembered;
  var offline = false;

  setUp(() {
    now = DateTime(2026, 12, 19, 12);
    repo = DemoTaskRepository(delay: Duration.zero, clock: () => now);
    writes = [];
    remembered = [];
    offline = false;
  });

  WalletSync sync({Iterable<String> savedIds = const []}) => WalletSync(
    repository: repo,
    savedIds: savedIds,
    onSaved: remembered.addAll,
    save: (userId, entries) async {
      if (offline) throw StateError('offline');
      writes.add((userId, entries));
    },
  );

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('a new wallet entry is saved for the signed-in user', () async {
    sync().followUser('user-1');
    await settle();
    // The demo's sample history is not saved.
    expect(writes, isEmpty);

    final bonus = (await repo.checkIn())!;
    await settle();
    expect(writes, hasLength(1));
    expect(writes.single.$1, 'user-1');
    expect(writes.single.$2.single.id, bonus.id);
    expect(writes.single.$2.single.kind, TransactionKind.dailyBonus);
    expect(writes.single.$2.single.balanceAfterPaise, isNotNull);
    expect(remembered, [bonus.id]);

    // Other changes don't save it again.
    await repo.demoFriendJoins();
    await settle();
    expect(writes, hasLength(1));
  });

  test('entries made while signed out are saved at sign-in', () async {
    final wallet = sync();
    final bonus = (await repo.checkIn())!;
    await settle();
    expect(writes, isEmpty);

    wallet.followUser('user-1');
    await settle();
    expect(writes.single.$2.single.id, bonus.id);
  });

  test('a failed save is tried again with the next entry', () async {
    sync().followUser('user-1');
    offline = true;
    final first = (await repo.checkIn())!;
    await settle();
    expect(writes, isEmpty);
    expect(remembered, isEmpty);

    offline = false;
    now = now.add(const Duration(days: 1));
    final second = (await repo.checkIn())!;
    await settle();
    expect(
      writes.single.$2.map((t) => t.id),
      unorderedEquals([first.id, second.id]),
    );
  });

  test('entries saved before a restart are not saved again', () async {
    final bonus = (await repo.checkIn())!;
    sync(savedIds: [bonus.id]).followUser('user-1');
    await settle();
    expect(writes, isEmpty);
  });
}
