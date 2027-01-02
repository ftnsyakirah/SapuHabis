import '../auth/account_type.dart';

class Account {
  final String email;
  final String password;
  final AccountType type;
  final String name;
  const Account({
    required this.email,
    required this.password,
    required this.type,
    required this.name,
  });
}

/// TEMPORARY in-memory auth so the whole app flow works without a backend.
/// Replace the bodies of [register] and [login] with calls to your API.
/// Accounts are lost when the app restarts (except the two demo accounts).
class AuthService {
  AuthService._();

  /// The account that is logged in right now (null = nobody).
  /// The dashboard reads the business name from here.
  static Account? current;

  static final List<Account> _accounts = [
    const Account(
      email: 'food@demo.com',
      password: 'demo1234',
      type: AccountType.foodBusiness,
      name: 'Demo Food Business',
    ),
    const Account(
      email: 'charity@demo.com',
      password: 'demo1234',
      type: AccountType.charity,
      name: 'Demo Charity',
    ),
  ];

  static String _norm(String email) => email.trim().toLowerCase();

  static bool emailExists(String email) =>
      _accounts.any((a) => _norm(a.email) == _norm(email));

  /// Called when registration finishes (after the documents step).
  static void register(Account account) {
    if (emailExists(account.email)) return;
    _accounts.add(account);
  }

  /// Returns the account if the email + password match, otherwise null.
  /// The account's [AccountType] decides which home screen opens.
  /// A successful login also sets [current].
  static Account? login(String email, String password) {
    for (final a in _accounts) {
      if (_norm(a.email) == _norm(email) && a.password == password) {
        current = a;
        return a;
      }
    }
    return null;
  }

  /// Call this after a successful login through the Python backend,
  /// so the rest of the app knows who is logged in.
  static void signIn({
    required String email,
    required AccountType type,
    required String name,
  }) {
    current = Account(email: email.trim(), password: '', type: type, name: name);
  }

  /// Call this when the user logs out.
  static void signOut() => current = null;
}
