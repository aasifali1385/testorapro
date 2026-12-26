import 'dart:convert';

import 'package:http/http.dart' as http;

/// The wallet server refused, or could not be reached.
class WalletFailure implements Exception {
  const WalletFailure(this.code, {this.detail});

  /// The server's own error code such as `already_checked_in`, or
  /// [notSignedIn], [network] or [server].
  final String code;
  final String? detail;

  static const notSignedIn = 'not_signed_in';
  static const network = 'network';
  static const server = 'server_error';

  @override
  String toString() => 'WalletFailure($code, $detail)';
}

/// What only the server can do: the actions that move money, and the codes to
/// open games with (see `server/api/wallet.py`). Each returns its reply.
abstract class WalletApi {
  /// Makes the player's profile on first sign-in. Safe to call every time.
  Future<Map<String, dynamic>> signIn();
  Future<Map<String, dynamic>> checkIn();
  Future<Map<String, dynamic>> claim(String gameId, String goalId);
  Future<Map<String, dynamic>> useCode(String code);
  Future<Map<String, dynamic>> withdraw(String upiId);

  /// Today's `code` to open a game with, and the `day` it is for.
  Future<Map<String, dynamic>> play(String gameId);
}

/// POSTs `{"action": ...}` with the player's Firebase ID token.
class HttpWalletApi implements WalletApi {
  HttpWalletApi({required this.url, required this.idToken, http.Client? client})
    : _client = client ?? http.Client();

  final String url;
  final Future<String?> Function() idToken;
  final http.Client _client;

  static const _timeout = Duration(seconds: 30);

  @override
  Future<Map<String, dynamic>> signIn() => _post({'action': 'signin'});

  @override
  Future<Map<String, dynamic>> checkIn() => _post({'action': 'checkin'});

  @override
  Future<Map<String, dynamic>> claim(String gameId, String goalId) =>
      _post({'action': 'claim', 'gameId': gameId, 'goalId': goalId});

  @override
  Future<Map<String, dynamic>> useCode(String code) =>
      _post({'action': 'useCode', 'code': code});

  @override
  Future<Map<String, dynamic>> withdraw(String upiId) =>
      _post({'action': 'withdraw', 'upiId': upiId});

  @override
  Future<Map<String, dynamic>> play(String gameId) =>
      _post({'action': 'play', 'gameId': gameId});

  Future<Map<String, dynamic>> _post(Map<String, dynamic> body) async {
    final token = await idToken();
    if (token == null) throw const WalletFailure(WalletFailure.notSignedIn);
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse(url),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(_timeout);
    } catch (e) {
      throw WalletFailure(WalletFailure.network, detail: '$e');
    }

    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      decoded = null;
    }
    final json = decoded is Map
        ? Map<String, dynamic>.from(decoded)
        : <String, dynamic>{};
    if (response.statusCode < 400 && json['ok'] == true) return json;

    final code = json['error'];
    throw WalletFailure(
      code is String ? code : WalletFailure.server,
      detail: '${response.statusCode} ${json['message'] ?? ''}'.trim(),
    );
  }
}
