import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_text_field.dart';
import '../widgets/auth_page.dart';
import '../widgets/sapu_logo.dart';
import 'home_router.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  /// Pre-fills the email (used after registration).
  final String? initialEmail;
  const LoginScreen({super.key, this.initialEmail});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final TextEditingController _emailCtrl =
      TextEditingController(text: widget.initialEmail);
  final _passCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _login() {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || _passCtrl.text.isEmpty) {
      _snack('Please enter your email and password');
      return;
    }

    // TODO: replace AuthService with your backend / Firebase call.
    final account = AuthService.login(email, _passCtrl.text);
    if (account == null) {
      _snack('Incorrect email or password');
      return;
    }

    // Flow: Login -> FoodBusiness or Organisation? (decided by account type)
    goToHome(context, account);
  }

  void _snack(String message) {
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
          const Text(
            'GOOD TO SEE YOU AGAIN',
            style: TextStyle(
              fontSize: 10.5,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w800,
              color: AppColors.green,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Welcome back.',
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Your next delicious find is waiting.\nLog in and pick up where you left off.',
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: AppColors.textGrey,
            ),
          ),
          const SizedBox(height: 28),
          const Text(
            'Email address',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 8),
          AppTextField(
            controller: _emailCtrl,
            hint: 'you@example.com',
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 18),
          const Text(
            'Password',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.dark,
            ),
          ),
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
              child: const Text(
                'Forgot password?',
                style: TextStyle(fontSize: 12, color: AppColors.green),
              ),
            ),
          ),
          const SizedBox(height: 4),
          PrimaryButton(label: 'Log in', onPressed: _login),
          if (kDebugMode)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Demo (debug only): food@demo.com or charity@demo.com, '
                'password demo1234',
                style: TextStyle(fontSize: 10.5, color: AppColors.hint),
              ),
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
                const Text(
                  'New to SapuHabis!? ',
                  style: TextStyle(fontSize: 12, color: AppColors.textGrey),
                ),
                GestureDetector(
                  onTap: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const RegisterScreen()),
                  ),
                  child: const Text(
                    'Create an account',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.green,
                    ),
                  ),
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
                child: const Icon(
                  Icons.eco_outlined,
                  size: 20,
                  color: AppColors.green,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Every rescue counts.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.dark,
                      ),
                    ),
                    Text(
                      'Good for your wallet. Better for the planet.',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textGrey,
                      ),
                    ),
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
