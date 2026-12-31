import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'dashboard_models.dart' show Recommendation, RiskLevel;
import 'dashboard_widgets.dart';
import 'food_models.dart';
import 'food_repository.dart';
import 'food_ui.dart';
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

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DashboardData? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(showSpinner: false); // _loading already starts as true
  }

  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final data = await FoodRepository.fetchDashboard();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = describeError(e);
        _loading = false;
      });
    }
  }

  /// Opens Sell, then reloads the numbers when the user comes back.
  Future<void> _openSell() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SellScreen()),
    );
    if (mounted) _load(showSpinner: false);
  }

  void _openAnalytics() => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ImpactAnalyticsScreen()),
      );

  /// Simple rule-based suggestion for the item that expires first.
  Recommendation? _suggestionFor(InventoryItem? item) {
    if (item == null) return null;
    if (item.daysLeft < 0) {
      return Recommendation(
        'Check ${item.name}',
        'This item is past its expiry date (${formatDayMonthYear(item.expiryDate)}).',
      );
    }
    final percent = item.daysLeft <= 2 ? 50 : (item.daysLeft == 3 ? 30 : 20);
    final when = item.daysLeft == 0 ? 'expires today' : 'expires in ${item.daysLabel}';
    return Recommendation(
      'Discount ${item.name} by $percent%',
      '${item.quantity} ${item.unit} $when.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.green,
          onRefresh: () => _load(showSpinner: false),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const DashHeader(),
                const SizedBox(height: 22),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'Dashboard',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: AppColors.dark,
                        ),
                      ),
                    ),
                    SizedBox(width: 8),
                    MonthChip(),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Manage your surplus inventory and make a bigger impact.',
                  style: TextStyle(fontSize: 13, color: AppColors.textGrey),
                ),
                const SizedBox(height: 18),
                ..._content(),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: FoodBottomNav(
        currentIndex: 0,
        onTap: (i) => handleFoodNavTap(context, 0, i),
      ),
    );
  }

  List<Widget> _content() {
    if (_loading) {
      return const [SizedBox(height: 260, child: LoadingView())];
    }
    if (_error != null) {
      return [
        SizedBox(
          height: 300,
          child: ErrorView(message: _error!, onRetry: _load),
        ),
      ];
    }
    final d = _data;
    if (d == null) return const [SizedBox.shrink()];

    final urgent = d.urgentItems;
    final suggestion = _suggestionFor(urgent.isEmpty ? null : urgent.first);

    return [
      _HeroBanner(expiringSoon: d.expiringSoon, onReview: _openSell),
      const SizedBox(height: 18),
      StatGrid(
        cards: [
          StatCard(
            icon: Icons.inventory_2_outlined,
            value: formatNumber(d.totalItems),
            label: 'Total items',
            accent: AppColors.green,
          ),
          StatCard(
            icon: Icons.alarm_outlined,
            value: formatNumber(d.expiringSoon),
            label: 'Expiring soon',
            note: 'Within 3 days',
            accent: FoodUi.amber,
          ),
          StatCard(
            icon: Icons.volunteer_activism_outlined,
            value: formatNumber(d.donatedToday),
            label: 'Donated today',
            note: 'Confirmed today',
            accent: FoodUi.terracotta,
          ),
          StatCard(
            icon: Icons.favorite_border_rounded,
            value: formatNumber(d.pendingRequests),
            label: 'Donation requests',
            note: 'Waiting for you',
            accent: FoodUi.teal,
          ),
        ],
      ),
      const SizedBox(height: 26),
      SectionHeader(
        title: 'Near-expiry inventory',
        actionLabel: 'View all',
        onAction: _openSell,
      ),
      const SizedBox(height: 12),
      if (urgent.isEmpty)
        const DashCard(
          padding: EdgeInsets.all(20),
          child: Text(
            'No inventory items yet.',
            style: TextStyle(fontSize: 13, color: AppColors.textGrey),
          ),
        )
      else
        DashCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              for (var i = 0; i < urgent.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: AppColors.border),
                _NearExpiryRow(item: urgent[i], onTap: _openSell),
              ],
            ],
          ),
        ),
      if (suggestion != null) ...[
        const SizedBox(height: 26),
        const SectionHeader(title: 'Suggested action'),
        const SizedBox(height: 12),
        _RecommendationCard(rec: suggestion, onTap: _openSell),
      ],
      const SizedBox(height: 16),
      const SectionHeader(title: 'Quick actions'),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _QuickAction(
              icon: Icons.add_rounded,
              label: 'Add inventory',
              filled: true,
              onTap: () => comingSoon(context, 'Add inventory'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _QuickAction(
              icon: Icons.upload_file_outlined,
              label: 'Bulk upload',
              onTap: () => comingSoon(context, 'Bulk upload'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _QuickAction(
              icon: Icons.local_shipping_outlined,
              label: 'Schedule pickup',
              onTap: () => comingSoon(context, 'Schedule pickup'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _QuickAction(
              icon: Icons.bar_chart_rounded,
              label: 'View analytics',
              onTap: _openAnalytics,
            ),
          ),
        ],
      ),
    ];
  }
}

// ---------------------------------------------------------------

class _HeroBanner extends StatelessWidget {
  final int expiringSoon;
  final VoidCallback onReview;
  const _HeroBanner({required this.expiringSoon, required this.onReview});

  @override
  Widget build(BuildContext context) {
    final message = expiringSoon == 0
        ? 'Nothing is close to expiry right now. Great job keeping waste low!'
        : '$expiringSoon ${expiringSoon == 1 ? 'item is' : 'items are'} close to expiry. '
            'Discount or donate them before they go to waste.';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.green, AppColors.dark],
        ),
        boxShadow: FoodUi.softShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(right: -28, top: -28, child: _Bubble(size: 120, alpha: 0.08)),
            Positioned(right: 36, bottom: -44, child: _Bubble(size: 100, alpha: 0.06)),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    greetingForNow(),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    businessName(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: Colors.white.withValues(alpha: 0.88),
                    ),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: onReview,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Review items',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.green,
                            ),
                          ),
                          SizedBox(width: 6),
                          Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.green),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final double size;
  final double alpha;
  const _Bubble({required this.size, required this.alpha});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: alpha),
      ),
    );
  }
}

class _NearExpiryRow extends StatelessWidget {
  final InventoryItem item;
  final VoidCallback onTap;
  const _NearExpiryRow({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            ItemThumb(path: item.image, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.dark,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                RiskPill(item.risk),
                const SizedBox(height: 4),
                Text(
                  item.daysLabel,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey),
                ),
              ],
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
      RiskLevel.high => (FoodUi.redSoft, FoodUi.red, 'High risk'),
      RiskLevel.medium => (FoodUi.amberSoft, FoodUi.amber, 'Medium'),
      RiskLevel.low => (AppColors.softGreen, AppColors.green, 'Low'),
    };
    return PillTag(text: label, background: bg, foreground: fg);
  }
}

class _RecommendationCard extends StatelessWidget {
  final Recommendation rec;
  final VoidCallback onTap;
  const _RecommendationCard({required this.rec, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [AppColors.softGreen, Color(0xFFEFF7E9)],
        ),
        border: Border.all(color: AppColors.softGreen),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.auto_awesome_outlined, size: 22, color: AppColors.green),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rec.title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.dark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        rec.subtitle,
                        style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_rounded, size: 20, color: AppColors.green),
              ],
            ),
          ),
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
    final radius = BorderRadius.circular(18);
    return Container(
      height: 112,
      decoration: BoxDecoration(
        color: filled ? AppColors.green : Colors.white,
        borderRadius: radius,
        border: Border.all(color: filled ? AppColors.green : AppColors.border),
        boxShadow: FoodUi.softShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: filled
                        ? Colors.white.withValues(alpha: 0.18)
                        : AppColors.softGreen,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    size: 22,
                    color: filled ? Colors.white : AppColors.green,
                  ),
                ),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    color: filled ? Colors.white : AppColors.dark,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}