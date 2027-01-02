import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../food_business/food_ui.dart';
import '../food_business/food_widgets.dart';
import '../theme/app_colors.dart';
import 'live_widgets.dart';
import 'request_models.dart';

/// The last step of the business flow: the report for one charity.
/// It was saved in the `reports` table when it was generated.
class ReportScreen extends StatelessWidget {
  final ReportData report;
  const ReportScreen({super.key, required this.report});

  bool get _isSell => report.type == RequestType.discount;

  @override
  Widget build(BuildContext context) {
    return FoodScaffold(
      subtitle: 'Report #${report.reportId}',
      currentIndex: _isSell ? 1 : 3,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          Text(
            _isSell ? 'Discount report' : 'Donation report',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${report.charityName} · ${formatDateTime(report.generatedAt)}',
            style: const TextStyle(fontSize: 13, color: AppColors.textGrey),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _stat('Confirmed', '${report.confirmedUnits}', 'units')),
              const SizedBox(width: 10),
              Expanded(
                child: _stat(
                  _isSell ? 'Sales value' : 'Value donated',
                  money(report.confirmedValue),
                  '',
                ),
              ),
            ],
          ),
          if (_isSell) ...[
            const SizedBox(height: 10),
            _stat('Charity saved', money(report.confirmedSavings), 'vs normal price'),
          ],
          const SizedBox(height: 18),
          const Text(
            'Items',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 8),
          for (final l in report.lines) ...[
            SoftCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.item,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.dark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${l.quantity} ${l.unit}'
                          '${_isSell ? ' · ${money(l.lineValue)}' : ''}',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textGrey),
                        ),
                      ],
                    ),
                  ),
                  PillTag(
                    text: l.status == 'confirmed' ? 'Confirmed' : 'Waiting',
                    background: l.status == 'confirmed'
                        ? StatusColors.doneBg
                        : StatusColors.waitingBg,
                    foreground: l.status == 'confirmed'
                        ? StatusColors.doneFg
                        : StatusColors.waitingFg,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
          WideButton(
            label: 'Copy report text',
            icon: Icons.copy_rounded,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: report.toText()));
              if (context.mounted) showMessage(context, 'Report copied');
            },
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, String unit) => SoftCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                unit.isEmpty ? value : '$value $unit',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.dark,
                ),
              ),
            ),
          ],
        ),
      );
}
