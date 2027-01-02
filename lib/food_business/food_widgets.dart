import 'package:flutter/material.dart';

import '../auth/home_router.dart';
import '../theme/app_colors.dart';
import 'dashboard_screen.dart' show openDashboard;
import 'dashboard_widgets.dart' show comingSoon;
import '../requests/business_charities_screen.dart';
import '../requests/request_models.dart';
import 'food_ui.dart';

// ============================================================
// Scaffold shared by every Food Business screen
// ============================================================
class FoodScaffold extends StatelessWidget {
  final String subtitle;
  final Widget body;

  /// Which bottom-bar tab is highlighted
  /// (0 Dashboard, 1 Inventory, 2 Orders, 3 Donations, 4 More).
  final int currentIndex;

  const FoodScaffold({
    super.key,
    required this.subtitle,
    required this.body,
    this.currentIndex = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const SizedBox(height: 14),
              FoodHeader(subtitle: subtitle),
              const SizedBox(height: 18),
              Expanded(child: body),
            ],
          ),
        ),
      ),
      bottomNavigationBar: FoodBottomNav(
        currentIndex: currentIndex,
        onTap: (i) => handleFoodNavTap(context, currentIndex, i),
      ),
    );
  }
}

/// What each bottom-bar tab does. Used by every screen that shows the bar.
void handleFoodNavTap(BuildContext context, int current, int tapped) {
  if (tapped == current) return;

  if (tapped == 0) {
    openDashboard(context);
  } else if (tapped == 1) {
    // Inventory tab -> back to the inventory root.
    Navigator.of(context).popUntil((r) => r.isFirst);
  } else if (tapped == 2) {
    comingSoon(context, 'Orders');
  } else if (tapped == 3) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const BusinessCharitiesScreen(type: RequestType.donate),
      ),
    );
  } else if (tapped == 4) {
    // More tab -> log out (until a real "More" screen exists).
    confirmLogout(context);
  }
}

class FoodHeader extends StatelessWidget {
  final String subtitle;
  const FoodHeader({super.key, required this.subtitle});

  @override
  Widget build(BuildContext context) => AppTopBar(subtitle: subtitle);
}

class FoodBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  const FoodBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const _items = [
    NavItemData(Icons.home_outlined, Icons.home_rounded, 'Dashboard'),
    NavItemData(Icons.inventory_2_outlined, Icons.inventory_2_rounded, 'Inventory'),
    NavItemData(Icons.assignment_outlined, Icons.assignment_rounded, 'Orders'),
    NavItemData(Icons.favorite_border_rounded, Icons.favorite_rounded, 'Donations'),
    NavItemData(Icons.more_horiz_rounded, Icons.more_horiz_rounded, 'More'),
  ];

  @override
  Widget build(BuildContext context) {
    return AppBottomBar(
      items: _items,
      currentIndex: currentIndex,
      onTap: onTap,
    );
  }
}

// ============================================================
// Small shared widgets
// ============================================================
class ItemThumb extends StatelessWidget {
  final String path;
  final double size;
  const ItemThumb({super.key, required this.path, this.size = 54});

  Widget _fallback() => Container(
        color: AppColors.softGreen,
        child: Icon(
          Icons.fastfood_outlined,
          size: size * 0.42,
          color: AppColors.green,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final Widget image;
    if (path.isEmpty) {
      image = _fallback();
    } else if (path.startsWith('http')) {
      image = Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    } else {
      image = Image.asset(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(width: size, height: size, child: image),
    );
  }
}

class GreenPillButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final double height;
  final double fontSize;
  const GreenPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.height = 40,
    this.fontSize = 13,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.green,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(height / 2),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class ListCard extends StatelessWidget {
  final Widget child;
  const ListCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: FoodUi.softShadow,
      ),
      child: child,
    );
  }
}