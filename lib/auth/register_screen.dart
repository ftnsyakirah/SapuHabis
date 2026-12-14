import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../widgets/account_type_picker.dart';
import '../widgets/app_buttons.dart';
import '../widgets/auth_footer.dart';
import '../widgets/auth_page.dart';
import '../widgets/register_header.dart';
import 'account_type.dart';
import 'organisation_screen.dart';

/// Step 1: choose account type. Continue goes to step 2 (organisation details).
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}


class _RegisterScreenState extends State<RegisterScreen> {
  AccountType? _selected;

  void _continue() {
    if (_selected == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please choose an account type')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrganisationScreen(accountType: _selected!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const RegisterHeader(step: 1, stepTitle: 'Account type'),
          const SizedBox(height: 18),
          const Text(
            "I'm registering as",
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 10),
          AccountTypePicker(
            value: _selected,
            onChanged: (type) => setState(() => _selected = type),
          ),
          const SizedBox(height: 22),
          PrimaryButton(label: 'Continue', onPressed: _continue),
          const SizedBox(height: 16),
          const AuthFooter(),
        ],
      ),
    );
  }
}
