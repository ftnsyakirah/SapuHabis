import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class AppColors {
  static const cream = Color(0xFFFFF8EC);
  static const dark = Color(0xFF16402B);
  static const green = Color(0xFF267A4E);
  static const brand = Color(0xFF188B4A);
  static const lime = Color(0xFFD9F27E);
  static const border = Color(0xFFE8E2D2);
  static const textGrey = Color(0xFF6B6B63);
  static const hint = Color(0xFF9A9A92);
  static const softGreen = Color(0xFFDDEFD9);
  static const card = Color(0xFFFFFBF2); // <- the new line
}
// ============================================================
// Scaffold shared by every Food Business screen
// ============================================================
class FoodScaffold extends StatelessWidget {
  final String subtitle;
  final Widget body;
  const FoodScaffold({super.key, required this.subtitle, required this.body});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const SizedBox(height: 16),
              FoodHeader(subtitle: subtitle),
              const SizedBox(height: 20),
              Expanded(child: body),
            ],
          ),
        ),
      ),
      bottomNavigationBar: FoodBottomNav(
        currentIndex: 1,
        onTap: (i) {
          // Inventory tab -> back to the inventory root.
          // TODO: wire Dashboard / Orders / Donations / More when those screens exist.
          if (i == 1) Navigator.of(context).popUntil((r) => r.isFirst);
        },
      ),
    );
  }
}

class FoodHeader extends StatelessWidget {
  final String subtitle;
  const FoodHeader({super.key, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border),
          ),
          child: IconButton(
            padding: EdgeInsets.zero,
            icon: const Icon(
              Icons.notifications_none,
              size: 20,
              color: AppColors.green,
            ),
            onPressed: () {},
          ),
        ),
        const Spacer(),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.green,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.eco, color: Colors.white, size: 18),
                ),
                const SizedBox(width: 6),
                const Text(
                  'SapuHabis!',
                  style: TextStyle(
                    color: AppColors.green,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                subtitle,
                style: const TextStyle(fontSize: 10, color: AppColors.textGrey),
              ),
            ),
          ],
        ),
      ],
    );
  }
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
    (Icons.home_outlined, Icons.home, 'Dashboard'),
    (Icons.inventory_2_outlined, Icons.inventory_2, 'Inventory'),
    (Icons.assignment_outlined, Icons.assignment, 'Orders'),
    (Icons.favorite_border, Icons.favorite, 'Donations'),
    (Icons.more_horiz, Icons.more_horiz, 'More'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(_items.length, (i) {
              final selected = i == currentIndex;
              final item = _items[i];
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 52,
                      height: 30,
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.softGreen
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        selected ? item.$2 : item.$1,
                        size: 20,
                        color: selected ? AppColors.green : AppColors.dark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.$3,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selected ? AppColors.green : AppColors.dark,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Small shared widgets
// ============================================================
class ItemThumb extends StatelessWidget {
  final String path;
  final double size;
  const ItemThumb({super.key, required this.path, this.size = 38});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          path,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            color: AppColors.softGreen,
            child: const Icon(
              Icons.fastfood_outlined,
              size: 18,
              color: AppColors.green,
            ),
          ),
        ),
      ),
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
    this.height = 30,
    this.fontSize = 12,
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
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700),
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
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}