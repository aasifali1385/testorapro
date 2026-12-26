import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tells Testora Pro how far a player is. Copy this file into the game's `lib`
/// folder; it needs http, package_info_plus and shared_preferences. See
/// game-integration.md.
///
/// Nothing is sent for players who didn't open the game from Testora Pro.
class TestoraPlay with WidgetsBindingObserver {
  @visibleForTesting
  TestoraPlay({http.Client? client, Future<DateTime?> Function()? installTime})
    : _client = client ?? http.Client(),
      _installTime = installTime ?? _installed;

  static final instance = TestoraPlay();

  static final _server = Uri.parse('https://testora-mu.vercel.app/api/play');
  static const _key = 'testora.play';
  static const _timeout = Duration(seconds: 15);

  final http.Client _client;
  final Future<DateTime?> Function() _installTime;

  String? _playTimeGoal;
  String? _code;

  /// What was done since [_code] came, by goal ID.
  Map<String, int> _goals = {};
  int _seconds = 0;

  Future<void>? _loaded;
  Timer? _everyMinute;
  DateTime? _playingSince;
  bool _sending = false;
  bool _sendAgain = false;

  /// Call once in `main`, after `WidgetsFlutterBinding.ensureInitialized()`.
  /// [playTimeGoal] is the ID of the "Play for 5 minutes" goal, if there is
  /// one.
  Future<void> init({String? playTimeGoal}) {
    _playTimeGoal = playTimeGoal;
    return _loaded ??= _start();
  }

  Future<void> _start() async {
    try {
      final text = (await SharedPreferences.getInstance()).getString(_key);
      if (text != null) {
        final saved = jsonDecode(text) as Map<String, dynamic>;
        _goals = Map<String, int>.from(saved['goals'] as Map);
        _seconds = saved['seconds'] as int;
        _code = saved['code'] as String;
      }
    } catch (e) {
      debugPrint('Testora: could not read the saved progress: $e');
    }
    final binding = WidgetsBinding.instance..addObserver(this);
    final state = binding.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) _resumed();
    _send();
  }

  /// The game was opened with this code: everything is counted from zero,
  /// unless it is the code that is known already.
  Future<void> opened(String code) async {
    await init(playTimeGoal: _playTimeGoal);
    if (code != _code) {
      _code = code;
      _goals = {};
      _seconds = 0;
      // Time played before the code came doesn't count.
      if (_playingSince != null) _playingSince = DateTime.now();
      _save();
    }
    _send();
  }

  /// The player did [amount] more of a goal, such as 1 level or 20 coins.
  Future<void> add(String goalId, [int amount = 1]) async {
    await init(playTimeGoal: _playTimeGoal);
    if (_code == null || amount <= 0) return;
    _goals[goalId] = (_goals[goalId] ?? 0) + amount;
    _save();
    _send();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _resumed();
    } else if (state != AppLifecycleState.inactive) {
      _paused();
    }
  }

  void _resumed() {
    if (_playingSince != null) return;
    _playingSince = DateTime.now();
    _everyMinute = Timer.periodic(const Duration(minutes: 1), (_) {
      _countTime();
      _send();
    });
  }

  void _paused() {
    if (_playingSince == null) return;
    _everyMinute?.cancel();
    _countTime();
    _playingSince = null;
    _send();
  }

  void _countTime() {
    final since = _playingSince;
    if (since == null) return;
    final played = DateTime.now().difference(since).inSeconds;
    // Only whole seconds were counted, so go on from there. A clock that was
    // put back counts nothing.
    _playingSince = played < 0
        ? DateTime.now()
        : since.add(Duration(seconds: played));
    if (_code == null || played <= 0) return;
    _seconds += played;
    _save();
  }

  Future<void> _save() async {
    try {
      final code = _code;
      final text = jsonEncode({
        'code': code,
        'goals': _goals,
        'seconds': _seconds,
      });
      final prefs = await SharedPreferences.getInstance();
      await (code == null ? prefs.remove(_key) : prefs.setString(_key, text));
    } catch (e) {
      debugPrint('Testora: could not save the progress: $e');
    }
  }

  /// Sends the totals, one report at a time. Offline they are kept, and go
  /// with the next report.
  Future<void> _send() async {
    if (_sending) {
      _sendAgain = true;
      return;
    }
    _sending = true;
    try {
      do {
        _sendAgain = false;
        await _report();
      } while (_sendAgain);
    } catch (e) {
      debugPrint('Testora: the report was not sent: $e');
    } finally {
      _sending = false;
    }
  }

  Future<void> _report() async {
    // Null outside Android and iOS, where no codes arrive either.
    final installedAt = await _installTime();
    final code = _code, playTimeGoal = _playTimeGoal;
    if (code == null || installedAt == null) return;
    final reply = await _client
        .post(
          _server,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'code': code,
            'installedAt': installedAt.millisecondsSinceEpoch,
            'goals': {..._goals, ?playTimeGoal: _seconds ~/ 60},
          }),
        )
        .timeout(_timeout);
    if (reply.statusCode == 200) return;
    debugPrint('Testora: ${reply.statusCode} ${reply.body}');
    // The code was for another day. Stop until there is a new one.
    if (reply.statusCode == 410 && code == _code) {
      _code = null;
      _goals = {};
      _seconds = 0;
      await _save();
    }
  }

  static Future<DateTime?> _installed() async =>
      (await PackageInfo.fromPlatform()).installTime;
}
