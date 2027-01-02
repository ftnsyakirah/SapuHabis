import 'package:flutter/material.dart';

import '../food_business/inventory_screen.dart';
import '../services/auth_service.dart';
import '../services/session.dart';
import '../theme/app_colors.dart';
import 'account_type.dart';
import 'organisation_home_screen.dart';
import 'welcome_screen.dart';

/// Login -> "FoodBusiness or Organisation?"
///   FoodBusiness -> InventoryScreen (Sell / Donate)
///   Charity      -> OrganisationHomeScreen
void goToHome(BuildContext context, Account account) {
  final Widget home = switch (account.type) {
    AccountType.foodBusiness => const InventoryScreen(),
    AccountType.charity => account.name.isEmpty
        ? const OrganisationHomeScreen()
        : OrganisationHomeScreen(organisationName: account.name),
  };

  // Clear the auth screens so Back cannot return to login.
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => home),
    (route) => false,
  );
}

/// Asks for confirmation, then returns to the Welcome screen.
Future<void> confirmLogout(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Log out?',
        style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.dark),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Log out'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  AppSession.clear();

  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const WelcomeScreen()),
    (route) => false,
  );
}
