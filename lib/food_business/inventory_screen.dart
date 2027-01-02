import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../requests/business_charities_screen.dart';
import '../requests/request_models.dart';
import 'food_ui.dart';
import 'food_widgets.dart';

/// Home screen for FoodBusiness accounts: choose Sell or Donate.
class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FoodScaffold(
      subtitle: 'Inventory',
      currentIndex: 1,
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'What would you like to do?',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Turn surplus stock into savings, or into support for communities in need.',
              style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.textGrey),
            ),
            const SizedBox(height: 18),
            ActionCard(
              title: 'Sell at a discount',
              imagePath: 'assets/images/sell.jpg',
              fallbackIcon: Icons.shopping_cart_outlined,
              text: 'Put a discount on inventory items that are close to expiry.',
              buttonLabel: 'Sell',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const BusinessCharitiesScreen(type: RequestType.discount),
                ),
              ),
            ),
            const SizedBox(height: 16),
            ActionCard(
              title: 'Donate to charity',
              imagePath: 'assets/images/donate.jpg',
              fallbackIcon: Icons.volunteer_activism_outlined,
              text: 'Donate inventory items to charity organizations.',
              buttonLabel: 'Donate',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const BusinessCharitiesScreen(type: RequestType.donate),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ActionCard extends StatelessWidget {
  final String imagePath;
  final IconData fallbackIcon;
  final String text;
  final String buttonLabel;
  final VoidCallback onPressed;
  final String? title;

  const ActionCard({
    super.key,
    required this.imagePath,
    required this.fallbackIcon,
    required this.text,
    required this.buttonLabel,
    required this.onPressed,
    this.title,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: SizedBox(
              height: 140,
              width: double.infinity,
              child: Image.asset(
                imagePath,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.softGreen, Color(0xFFBFDDB8)],
                    ),
                  ),
                  child: Icon(fallbackIcon, size: 56, color: AppColors.green),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title ?? buttonLabel,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.dark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: AppColors.textGrey,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: onPressed,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.green,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          buttonLabel,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}