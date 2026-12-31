import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'food_models.dart';
import 'food_repository.dart';
import 'food_ui.dart';
import 'food_widgets.dart';

class DonateScreen extends StatefulWidget {
  const DonateScreen({super.key});

  @override
  State<DonateScreen> createState() => _DonateScreenState();
}

class _DonateScreenState extends State<DonateScreen> {
  List<DonationRequest> _requests = [];
  final Set<int> _saving = {};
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
      final requests = await FoodRepository.fetchPendingDonations();
      if (!mounted) return;
      setState(() {
        _requests = requests;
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

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Saves the confirmation in the database (donation_requests.status = 'confirmed').
  Future<void> _confirm(DonationRequest r) async {
    setState(() => _saving.add(r.id));
    try {
      await FoodRepository.confirmDonation(r.id);
      if (!mounted) return;
      setState(() => _requests.removeWhere((x) => x.id == r.id));
      _snack('${r.name} donation confirmed');
    } catch (e) {
      _snack(describeError(e));
    } finally {
      if (mounted) setState(() => _saving.remove(r.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = !_loading && _error == null;

    return FoodScaffold(
      subtitle: 'Inventory · Donate',
      currentIndex: 3,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Donation requests',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.dark,
                  ),
                ),
              ),
              if (loaded) ...[
                const SizedBox(width: 8),
                PillTag(
                  text: '${_requests.length} pending',
                  background: AppColors.softGreen,
                  foreground: AppColors.green,
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Charities are asking for these items. Confirm to donate.',
            style: TextStyle(fontSize: 13, color: AppColors.textGrey),
          ),
          const SizedBox(height: 14),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (_requests.isEmpty) {
      return const EmptyView(
        icon: Icons.check_rounded,
        title: 'All caught up',
        message: 'There are no pending donation requests.',
      );
    }
    return RefreshIndicator(
      color: AppColors.green,
      onRefresh: () => _load(showSpinner: false),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: _requests.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) => _requestCard(_requests[i]),
      ),
    );
  }

  Widget _requestCard(DonationRequest r) {
    final saving = _saving.contains(r.id);

    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ItemThumb(path: r.image),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.dark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.home_work_outlined,
                          size: 14,
                          color: AppColors.textGrey,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Requested by ${r.requestedBy}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textGrey,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PillTag(
                text: '${r.quantity} ${r.unit}',
                background: AppColors.softGreen,
                foreground: AppColors.green,
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton.icon(
              onPressed: saving ? null : () => _confirm(r),
              icon: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.green,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline, size: 18),
              label: Text(
                saving ? 'Saving...' : 'Confirm donation',
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.green,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.softGreen,
                disabledForegroundColor: AppColors.green,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
