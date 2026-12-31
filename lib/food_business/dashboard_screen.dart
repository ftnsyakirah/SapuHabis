import 'package:flutter/material.dart';

import '../auth/home_router.dart';
import '../theme/app_colors.dart';
import 'dashboard_models.dart';
import 'dashboard_widgets.dart';
import 'food_widgets.dart';
import 'impact_analytics_screen.dart';
import 'sell_screen.dart';

/// Opens the Dashboard on top of the app's first screen (Sell or Donate).
void openDashboard(BuildContext context) {
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute<void>(builder: (_) => const DashboardScreen()),
    (route) => route.isFirst,
  );
}

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  void _openSell(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const SellScreen()));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const DashHeader(),
              const SizedBox(height: 20),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Dashboard',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.dark,
                    ),
                  ),
                  MonthChip(),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Manage your surplus inventory and make a bigger impact.',
                style: TextStyle(fontSize: 12, color: AppColors.textGrey),
              ),
              const SizedBox(height: 16),
              StatGrid(
                cards: [
                  StatCard(
                    icon: Icons.inventory_2_outlined,
                    value: formatNumber(DashboardStats.totalItems),
                    label: 'Total Items',
                  ),
                  StatCard(
                    icon: Icons.alarm_outlined,
                    value: formatNumber(DashboardStats.expiringSoon),
                    label: 'Expiring Soon',
                    note: 'Within 3 days',
                  ),
                  StatCard(
                    icon: Icons.trending_up_rounded,
                    value: formatNumber(DashboardStats.soldToday),
                    label: 'Sold Today',
                    note: DashboardStats.soldTodayValue,
                  ),
                  StatCard(
                    icon: Icons.volunteer_activism_outlined,
                    value: formatNumber(DashboardStats.donatedToday),
                    label: 'Donated Today',
                    note: DashboardStats.donatedTodayWeight,
                  ),
                ],
              ),
              const SizedBox(height: 22),
              SectionHeader(
                title: 'Near-Expiry Inventory',
                actionLabel: 'View All',
                onAction: () => _openSell(context),
              ),
              const SizedBox(height: 10),
              DashCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < nearExpiryItems.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 1, color: AppColors.border),
                      _NearExpiryRow(
                        item: nearExpiryItems[i],
                        onTap: () => _openSell(context),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),
              SectionHeader(
                title: 'AI Recommendations',
                actionLabel: 'View All',
                onAction: () => comingSoon(context, 'More recommendations'),
              ),
              const SizedBox(height: 10),
              for (final r in recommendations)
                _RecommendationCard(rec: r, onTap: () => _openSell(context)),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.add_rounded,
                      label: 'Add Inventory',
                      filled: true,
                      onTap: () => comingSoon(context, 'Add inventory'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.upload_file_outlined,
                      label: 'Bulk Upload',
                      onTap: () => comingSoon(context, 'Bulk upload'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.local_shipping_outlined,
                      label: 'Schedule Pickup',
                      onTap: () => comingSoon(context, 'Schedule pickup'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.bar_chart_rounded,
                      label: 'View Analytics',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ImpactAnalyticsScreen(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: FoodBottomNav(
        currentIndex: 0,
        onTap: (i) {
          if (i == 1)
            Navigator.of(context).popUntil((r) => r.isFirst); // Sell or Donate
          if (i == 2) comingSoon(context, 'Orders');
          if (i == 3) comingSoon(context, 'Donations');
          if (i == 4) confirmLogout(context);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------

class _NearExpiryRow extends StatelessWidget {
  final NearExpiryItem item;
  final VoidCallback onTap;
  const _NearExpiryRow({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 38,
                height: 38,
                child: Image.asset(
                  item.image,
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
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.dark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                RiskPill(item.risk),
                const SizedBox(height: 3),
                Text(
                  item.daysLabel,
                  style: const TextStyle(
                    fontSize: 9.5,
                    color: AppColors.textGrey,
                  ),
                ),
              ],
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppColors.textGrey,
            ),
          ],
        ),
      ),
    );
  }
}

class RiskPill extends StatelessWidget {
  final RiskLevel risk;
  const RiskPill(this.risk, {super.key});

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label) = switch (risk) {
      RiskLevel.high => (
        const Color(0xFFFBE0DC),
        const Color(0xFFC0392B),
        'High Risk',
      ),
      RiskLevel.medium => (
        const Color(0xFFFCEFC7),
        const Color(0xFFB7791F),
        'Medium',
      ),
      RiskLevel.low => (AppColors.softGreen, AppColors.green, 'Low'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  final Recommendation rec;
  final VoidCallback onTap;
  const _RecommendationCard({required this.rec, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.softGreen.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.softGreen),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.auto_awesome_outlined,
              size: 22,
              color: AppColors.green,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rec.title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.dark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    rec.subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.north_east_rounded,
              size: 18,
              color: AppColors.green,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool filled;
  final VoidCallback onTap;
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 78,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: filled ? AppColors.green : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: filled ? AppColors.green : AppColors.border,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 24,
              color: filled ? Colors.white : AppColors.green,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(
                fontSize: 10,
                height: 1.15,
                fontWeight: FontWeight.w700,
                color: filled ? Colors.white : AppColors.dark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
