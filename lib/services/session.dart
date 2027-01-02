import 'dart:convert';

/// Who is logged in right now.
///
/// The Python backend returns a token after login. Its `sub` field is the
/// user's id in the `users` table, which the request screens need.
class AppSession {
  AppSession._();

  static int? _userId;
  static String _name = '';
  static String _accountType = '';
  static String? _token;

  /// Call this right after a successful POST /api/login.
  static void start(Map<String, dynamic> loginResult) {
    final token = (loginResult['access_token'] ?? '') as String;
    _token = token.isEmpty ? null : token;
    _accountType = (loginResult['account_type'] ?? '') as String;
    _name = ((loginResult['organisation_name'] ?? '') as String).trim();

    final fromBody = loginResult['user_id'];
    _userId = fromBody is num ? fromBody.toInt() : _userIdFromToken(token);
  }

  static void clear() {
    _userId = null;
    _name = '';
    _accountType = '';
    _token = null;
  }

  /// The logged-in user's id. Throws a readable message if nobody is logged in.
  static int get userId {
    final id = _userId;
    if (id == null) {
      throw StateError('You are not logged in. Please log in again.');
    }
    return id;
  }

  static bool get isLoggedIn => _userId != null;
  static String get name => _name;
  static String get accountType => _accountType;
  static String? get token => _token;

  /// Reads `sub` from the middle part of the token (no secret needed to read it).
  static int? _userIdFromToken(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final json = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      final sub = (jsonDecode(json) as Map<String, dynamic>)['sub'];
      return int.tryParse('$sub');
    } catch (_) {
      return null;
    }
  }
}
