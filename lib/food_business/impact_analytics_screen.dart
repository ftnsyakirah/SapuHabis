import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'dashboard_models.dart';
import 'dashboard_screen.dart';
import 'dashboard_widgets.dart';
import 'food_ui.dart';
import 'impact_charts.dart';

const _accents = [
  AppColors.green,
  FoodUi.teal,
  FoodUi.amber,
  FoodUi.terracotta,
];

class ImpactAnalyticsScreen extends StatefulWidget {
  const ImpactAnalyticsScreen({super.key});

  @override
  State<ImpactAnalyticsScreen> createState() => _ImpactAnalyticsScreenState();
}

class _ImpactAnalyticsScreenState extends State<ImpactAnalyticsScreen> {
  int _tab = 0;

  static const _navItems = [
    NavItemData(Icons.home_outlined, Icons.home_rounded, 'Dashboard'),
    NavItemData(Icons.bar_chart_rounded, Icons.bar_chart_rounded, 'Analytics'),
    NavItemData(Icons.description_outlined, Icons.description_rounded, 'Reports'),
    NavItemData(Icons.settings_outlined, Icons.settings_rounded, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final data = impactTabs[_tab];

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: SingleChildScrollView(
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
                      'Impact analytics',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 26,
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
                'See how much food waste you are preventing.',
                style: TextStyle(fontSize: 13, color: AppColors.textGrey),
              ),
              const SizedBox(height: 16),
              _Tabs(
                labels: [for (final t in impactTabs) t.label],
                selected: _tab,
                onSelect: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: 16),
              StatGrid(
                cards: [
                  for (var i = 0; i < data.metrics.length; i++)
                    StatCard(
                      icon: data.metrics[i].icon,
                      value: data.metrics[i].value,
                      label: data.metrics[i].label,
                      accent: _accents[i % _accents.length],
                    ),
                ],
              ),
              const SizedBox(height: 16),
              DashCard(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.series.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.dark,
                      ),
                    ),
                    const SizedBox(height: 14),
                    LineAreaChart(
                      values: data.series.values,
                      labels: data.series.labels,
                    ),
                  ],
                ),
              ),
              if (data.showDistribution) ...[
                const SizedBox(height: 16),
                const _DistributionCard(),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: () => comingSoon(context, 'Report download'),
                  icon: const Icon(Icons.download_rounded, size: 20),
                  label: const Text(
                    'Download report',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: AppBottomBar(
        items: _navItems,
        currentIndex: 1,
        onTap: (i) {
          if (i == 0) openDashboard(context);
          if (i == 2) comingSoon(context, 'Reports');
          if (i == 3) comingSoon(context, 'Settings');
        },
      ),
    );
  }
}

// ---------------------------------------------------------------

class _Tabs extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;
  const _Tabs({
    required this.labels,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.softGreen,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                  decoration: BoxDecoration(
                    color: i == selected ? AppColors.green : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: i == selected ? Colors.white : AppColors.green,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DistributionCard extends StatelessWidget {
  const _DistributionCard();

  @override
  Widget build(BuildContext context) {
    final main = distribution.first;
    return DashCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Distribution breakdown',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              DonutChart(
                slices: distribution,
                centerText: '${main.percent.round()}%',
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  children: [
                    for (final s in distribution)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: s.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                s.label,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.dark,
                                ),
                              ),
                            ),
                            Text(
                              '${s.percent.round()}%',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppColors.dark,
                              ),
                            ),
                          ],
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