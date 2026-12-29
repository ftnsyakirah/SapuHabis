import '../auth/account_type.dart';

/// The logged-in account (what the server told us at login).
class Account {
  final String email;
  final AccountType type;
  final String name; // organisation name (empty if the server did not send it)
  final String status; // pending | approved | rejected

  const Account({
    required this.email,
    required this.type,
    required this.name,
    required this.status,
  });

  /// Builds the account from the response of POST /api/login.
  factory Account.fromLogin(
    Map<String, dynamic> result, {
    required String email,
    required AccountType fallbackType,
  }) {
    final type = switch (result['account_type']) {
      'charity' => AccountType.charity,
      'food_business' => AccountType.foodBusiness,
      _ => fallbackType,
    };
    return Account(
      email: email,
      type: type,
      name: (result['organisation_name'] as String?) ?? '',
      status: (result['verification_status'] as String?) ?? 'pending',
    );
  }
}

/// Keeps the login session while the app is open.
/// NOTE: the token is only kept in memory, so the app asks for login again after a restart.
/// (A later step: store it with flutter_secure_storage.)
class AuthService {
  AuthService._();

  static Account? current;
  static String? token;

  static bool get isLoggedIn => current != null && token != null;

  static void signIn({required Account account, required String token}) {
    current = account;
    AuthService.token = token;
  }

  static void logout() {
    current = null;
    token = null;
  }
}
