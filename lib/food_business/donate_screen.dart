import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'food_models.dart';
import 'food_widgets.dart';

class DonateScreen extends StatefulWidget {
  const DonateScreen({super.key});

  @override
  State<DonateScreen> createState() => _DonateScreenState();
}

class _DonateScreenState extends State<DonateScreen> {
  final List<DonationRequest> _requests = List.of(donationRequests);

  void _confirm(DonationRequest r) {
    // TODO: save the donation to your backend
    setState(() => _requests.remove(r));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${r.name} donation confirmed')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FoodScaffold(
      subtitle: 'Inventory · Donate',
      body: Column(
        children: [
          Expanded(
            child: ListCard(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                itemCount: _requests.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, color: AppColors.border),
                itemBuilder: (_, i) {
                  final r = _requests[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      children: [
                        ItemThumb(path: r.image),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.name,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.dark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Request by: ${r.requestedBy}',
                                style: const TextStyle(
                                  fontSize: 8,
                                  color: AppColors.textGrey,
                                ),
                              ),
                              Text(
                                'quantity: ${r.quantity} packs',
                                style: const TextStyle(
                                  fontSize: 8,
                                  color: AppColors.textGrey,
                                ),
                              ),
                            ],
                          ),
                        ),
                        GreenPillButton(
                          label: 'Confirm donation',
                          height: 22,
                          fontSize: 9,
                          onPressed: () => _confirm(r),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
