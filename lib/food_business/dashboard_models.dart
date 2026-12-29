import 'package:flutter/material.dart';

// Sample data for the Dashboard and Impact Analytics screens.
// TODO: replace with the numbers from your backend / database.

enum RiskLevel { high, medium, low }

class NearExpiryItem {
  final String name;
  final String detail;
  final String image; // asset path, falls back to an icon when missing
  final int daysLeft;
  const NearExpiryItem(this.name, this.detail, this.image, this.daysLeft);

  /// 2 days or less = high risk, 3 days = medium, more = low.
  RiskLevel get risk => daysLeft <= 2
      ? RiskLevel.high
      : daysLeft == 3
          ? RiskLevel.medium
          : RiskLevel.low;

  String get daysLabel => daysLeft == 1 ? '1 day' : '$daysLeft days';
}

const nearExpiryItems = [
  NearExpiryItem('Sliced Bread', '50 packs · 12 Oct 2025', 'assets/images/bread.jpg', 2),
  NearExpiryItem('Fresh Milk', '30 bottles · 11 Oct 2025', 'assets/images/milk.jpg', 1),
  NearExpiryItem('Yogurt', '75 packs · 14 Oct 2025', 'assets/images/yogurt.jpg', 3),
  NearExpiryItem('Chicken Sandwich', '40 packs · 13 Oct 2025', 'assets/images/sandwich.jpg', 2),
];

class DashboardStats {
  static const totalItems = 120;
  static const expiringSoon = 18;
  static const soldToday = 52;
  static const soldTodayValue = 'RM 1,240';
  static const donatedToday = 40;
  static const donatedTodayWeight = '320 kg';
}

class Recommendation {
  final String title;
  final String subtitle;
  const Recommendation(this.title, this.subtitle);
}

const recommendations = [
  Recommendation('Discount Bread by 50%', 'High demand, expires in 2 days.'),
];

// ---------------- Impact Analytics ----------------

class ImpactMetric {
  final IconData icon;
  final String value;
  final String label;
  const ImpactMetric(this.icon, this.value, this.label);
}

class ImpactSeries {
  final String title;
  final List<String> labels;
  final List<double> values;
  const ImpactSeries(this.title, this.labels, this.values);
}

class ImpactTab {
  final String label;
  final List<ImpactMetric> metrics;
  final ImpactSeries series;
  final bool showDistribution;
  const ImpactTab({
    required this.label,
    required this.metrics,
    required this.series,
    this.showDistribution = false,
  });
}

const _months = ['Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct'];

const impactTabs = [
  ImpactTab(
    label: 'Overview',
    showDistribution: true,
    metrics: [
      ImpactMetric(Icons.eco_outlined, '12,500 kg', 'Food Waste Prevented'),
      ImpactMetric(Icons.groups_outlined, '3,500', 'Meals Donated'),
      ImpactMetric(Icons.payments_outlined, 'RM 75,000', 'Revenue Recovered'),
      ImpactMetric(Icons.cloud_outlined, '15 tCO2e', 'Carbon Emissions Saved'),
    ],
    series: ImpactSeries(
      'Food Waste Prevented (kg)',
      _months,
      [2000, 3500, 5500, 7500, 9000, 11000, 12500],
    ),
  ),
  ImpactTab(
    label: 'Social Impact',
    metrics: [
      ImpactMetric(Icons.groups_outlined, '3,500', 'Meals Donated'),
      ImpactMetric(Icons.volunteer_activism_outlined, '140', 'Donations Made'),
      ImpactMetric(Icons.home_work_outlined, '12', 'Food Banks Supported'),
      ImpactMetric(Icons.family_restroom_outlined, '1,200', 'Families Reached'),
    ],
    series: ImpactSeries(
      'Meals Donated',
      _months,
      [200, 350, 450, 520, 600, 680, 700],
    ),
  ),
  ImpactTab(
    label: 'Environmental',
    metrics: [
      ImpactMetric(Icons.eco_outlined, '12,500 kg', 'Food Waste Prevented'),
      ImpactMetric(Icons.cloud_outlined, '15 tCO2e', 'Carbon Emissions Saved'),
    ],
    series: ImpactSeries(
      'Carbon Emissions Saved (tCO2e)',
      _months,
      [1.0, 1.6, 2.0, 2.4, 2.8, 2.5, 2.7],
    ),
  ),
  ImpactTab(
    label: 'Revenue',
    metrics: [
      ImpactMetric(Icons.payments_outlined, 'RM 75,000', 'Revenue Recovered'),
      ImpactMetric(Icons.trending_up_rounded, 'RM 10,714', 'Average per Month'),
    ],
    series: ImpactSeries(
      'Revenue Recovered (RM)',
      _months,
      [6000, 8500, 9500, 11000, 12000, 13500, 14500],
    ),
  ),
];

class DistributionSlice {
  final String label;
  final double percent;
  final Color color;
  const DistributionSlice(this.label, this.percent, this.color);
}

const distribution = [
  DistributionSlice('Sold to Consumers', 70, Color(0xFF267A4E)),
  DistributionSlice('Donated to Food Banks', 25, Color(0xFF8FC29E)),
  DistributionSlice('Other', 5, Color(0xFFD3E6D0)),
];
