import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

// Shared pieces for the Food Charity screens (Orders, Inventory, Favourite, More).
// Colours and the box style match the values already used in screen_dashboard.dart.

const Color fcCream = Color(0xFFFDF6E9);
const Color fcCard = Color(0xFFFFFDF8);
const Color fcLine = Color(0xFFE4DCCB);
const Color fcMint = Color(0xFFE1ECD9);

final ValueNotifier<int> fcShellTab = ValueNotifier<int>(0);
final ValueNotifier<int> fcInventoryRefresh = ValueNotifier<int>(0);

BoxDecoration fcBox(double radius) => BoxDecoration(
      color: fcCard,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: fcLine),
    );

String fcDate(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

class FcChip extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;

  const FcChip(this.label, {super.key, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

class FcPageHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const FcPageHeader({super.key, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11, color: AppColors.textGrey),
            ),
          ],
        ),
      ),
    );
  }
}

class FcFilterBar extends StatelessWidget {
  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;

  const FcFilterBar({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final active = i == selected;
          return GestureDetector(
            onTap: () => onChanged(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? AppColors.green : fcCard,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: active ? AppColors.green : fcLine),
              ),
              child: Text(
                options[i],
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : AppColors.dark,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class FcEmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const FcEmptyState({super.key, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: AppColors.textGrey),
          const SizedBox(height: 10),
          Text(
            message,
            style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
          ),
        ],
      ),
    );
  }
}

