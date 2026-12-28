import 'package:flutter/material.dart';

import '../service/impact_api.dart';
import '../theme/app_colors.dart';

String _group(int n) => n.toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'),
      (m) => '${m[1]},',
    );

/// 1234.5 -> "1,234.5"
String _decimal(double v, int places) {
  final fixed = v.toStringAsFixed(places);
  final parts = fixed.split('.');
  return places == 0 ? _group(int.parse(parts[0])) : '${_group(int.parse(parts[0]))}.${parts[1]}';
}

/// One metric tile: icon, big number, unit and label.
class ImpactMetricCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final Color accent;

  const ImpactMetricCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: AppColors.dark),
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.dark,
              ),
            ),
          ),
          Text(unit,
              style: const TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.green)),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(fontSize: 11, color: AppColors.textGrey),
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

/// The four executive summary widgets in a 2 x 2 grid. Loads its own numbers.
///
///   ImpactSummaryWidgets(baseUrl: kApiBaseUrl)                 // everything
///   ImpactSummaryWidgets(baseUrl: kApiBaseUrl, days: 30)       // last 30 days
///   ImpactSummaryWidgets(baseUrl: kApiBaseUrl, businessId: 1)  // one shop
class ImpactSummaryWidgets extends StatefulWidget {
  final String baseUrl;
  final int? days;
  final int? businessId;

  const ImpactSummaryWidgets({
    super.key,
    required this.baseUrl,
    this.days,
    this.businessId,
  });

  @override
  State<ImpactSummaryWidgets> createState() => _ImpactSummaryWidgetsState();
}

class _ImpactSummaryWidgetsState extends State<ImpactSummaryWidgets> {
  late ImpactService _service;
  late Future<ImpactSummary> _future;

  @override
  void initState() {
    super.initState();
    _service = ImpactService(baseUrl: widget.baseUrl);
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant ImpactSummaryWidgets old) {
    super.didUpdateWidget(old);
    if (old.baseUrl != widget.baseUrl ||
        old.days != widget.days ||
        old.businessId != widget.businessId) {
      _service = ImpactService(baseUrl: widget.baseUrl);
      _reload();
    }
  }

  Future<ImpactSummary> _load() =>
      _service.fetchSummary(days: widget.days, businessId: widget.businessId);

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ImpactSummary>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return _grid(null);
        }
        if (snap.hasError) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(children: [
              const Icon(Icons.cloud_off_rounded, color: AppColors.textGrey),
              const SizedBox(width: 10),
              Expanded(
                child: Text('${snap.error}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
              ),
              TextButton(onPressed: _reload, child: const Text('Retry')),
            ]),
          );
        }
        return Column(children: [
          _grid(snap.data),
          const SizedBox(height: 8),
          Text(
            'Estimates from paid orders. 1 meal = ${_decimal(snap.data!.kgPerMeal, 1)} kg of food; '
            '1 kg of food saved avoids ${_decimal(snap.data!.kgCo2ePerKg, 1)} kg CO\u2082e.',
            style: const TextStyle(fontSize: 10, color: AppColors.hint),
          ),
        ]);
      },
    );
  }

  Widget _grid(ImpactSummary? s) {
    String v(String Function(ImpactSummary) f) => s == null ? '\u2014' : f(s);
    final cards = [
      ImpactMetricCard(
        icon: Icons.eco_rounded,
        label: 'Food Waste Prevented',
        value: v((s) => _decimal(s.foodWastePreventedKg, 1)),
        unit: 'kg',
        accent: AppColors.softGreen,
      ),
      ImpactMetricCard(
        icon: Icons.restaurant_rounded,
        label: 'Meals Secured',
        value: v((s) => _decimal(s.mealsSecured.toDouble(), 0)),
        unit: 'meals',
        accent: AppColors.lime,
      ),
      ImpactMetricCard(
        icon: Icons.savings_rounded,
        label: 'Revenue Recovered',
        value: v((s) => _decimal(s.revenueRecoveredRm, 2)),
        unit: 'RM',
        accent: const Color(0xFFFFE1A8),
      ),
      ImpactMetricCard(
        icon: Icons.cloud_done_rounded,
        label: 'Carbon Emissions Saved',
        value: v((s) => _decimal(s.carbonSavedTco2e, 3)),
        unit: 'tCO\u2082e',
        accent: const Color(0xFFCFE8F3),
      ),
    ];
    return Column(children: [
      Row(children: [
        Expanded(child: cards[0]),
        const SizedBox(width: 10),
        Expanded(child: cards[1]),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: cards[2]),
        const SizedBox(width: 10),
        Expanded(child: cards[3]),
      ]),
    ]);
  }
}
