import 'dart:async';
import 'package:flutter/material.dart';
import '../food_business/inventory_screen.dart' as business;
import '../services/api_service.dart';
import '../services/session.dart';
import '../theme/app_colors.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_text_field.dart';
import '../widgets/auth_page.dart';
import '../widgets/sapu_logo.dart';
import 'account_type.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  final AccountType accountType;

  /// Optional: pre-fills the email box (used after registering).
  final String? initialEmail;

  const LoginScreen({
    super.key,
    required this.accountType,
    this.initialEmail,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final TextEditingController _emailCtrl =
      TextEditingController(text: widget.initialEmail);
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text;
    if (email.isEmpty || password.isEmpty) {
      _snack('Please enter your email and password.');
      return;
    }

    setState(() => _loading = true);
    try {
      final result = await ApiService.login(
        email: email,
        password: password,
        accountType: widget.accountType,
      );
      if (!mounted) return;
      final pending = result['verification_status'] == 'pending';
      if (pending) {
        _snack('Logged in. Your organisation is still being verified.');
        return;
      }

      // Remember who logged in (the request screens need the user id).
      AppSession.start(result);

      if (widget.accountType == AccountType.foodBusiness) {
        // Food Business: choose Sell or Donate.
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const business.InventoryScreen()),
          (route) => false,
        );
      } else {
        // Food Charity dashboard.
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/foodcharity-dashboard',
          (route) => false,
        );
      }
    } on ApiException catch (e) {
      _snack(e.message);
    } on TimeoutException {
      _snack('The server took too long to respond. Please try again.');
    } catch (_) {
      _snack('Could not reach the server. Check your internet and try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [BackCircleButton(), SapuLogo(height: 34)],
          ),
          const SizedBox(height: 28),
          const Text('GOOD TO SEE YOU AGAIN',
              style: TextStyle(
                  fontSize: 10.5,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w800,
                  color: AppColors.green)),
          const SizedBox(height: 10),
          const Text('Welcome back.',
              style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: AppColors.dark)),
          const SizedBox(height: 10),
          const Text(
            'Your next delicious find is waiting.\nLog in and pick up where you left off.',
            style:
                TextStyle(fontSize: 14, height: 1.4, color: AppColors.textGrey),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.softGreen,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.accountType.icon, size: 16, color: AppColors.green),
                const SizedBox(width: 8),
                Flexible(
                  child: Text('Logging in as ${widget.accountType.label}',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.dark)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text('Email address',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.dark)),
          const SizedBox(height: 8),
          AppTextField(
            controller: _emailCtrl,
            hint: 'you@example.com',
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 18),
          const Text('Password',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.dark)),
          const SizedBox(height: 8),
          AppTextField(
            controller: _passCtrl,
            hint: 'Enter your password',
            icon: Icons.lock_outline_rounded,
            obscure: _obscure,
            suffix: IconButton(
              icon: Icon(
                _obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 20,
                color: AppColors.textGrey,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () {},
              child: const Text('Forgot password?',
                  style: TextStyle(fontSize: 12, color: AppColors.green)),
            ),
          ),
          const SizedBox(height: 4),
          PrimaryButton(
            label: _loading ? 'Logging in...' : 'Log in',
            onPressed: _loading ? null : _login,
          ),
          const SizedBox(height: 18),
          const OrDivider(),
          const SizedBox(height: 18),
          GoogleButton(onPressed: () {}),
          const SizedBox(height: 18),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('New to SapuHabis!? ',
                    style:
                        TextStyle(fontSize: 12, color: AppColors.textGrey)),
                GestureDetector(
                  onTap: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const RegisterScreen()),
                  ),
                  child: const Text('Create an account',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.green)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.softGreen,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.eco_outlined,
                    size: 20, color: AppColors.green),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Every rescue counts.',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.dark)),
                    Text('Good for your wallet. Better for the planet.',
                        style: TextStyle(
                            fontSize: 10.5, color: AppColors.textGrey)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
