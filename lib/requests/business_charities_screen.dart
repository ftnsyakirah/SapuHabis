import 'package:flutter/material.dart';

import '../food_business/food_repository.dart' show describeError;
import '../food_business/food_ui.dart';
import '../food_business/food_widgets.dart';
import '../food_business/sell_screen.dart';
import '../services/session.dart';
import '../theme/app_colors.dart';
import 'business_requests_screen.dart';
import 'live_repository.dart';
import 'live_widgets.dart';
import 'request_models.dart';

/// Food Business: "list of Foodcharity that requested them".
///
/// [type] = donate   -> charities asking for free food   (Donate button)
/// [type] = discount -> charities asking for discounted food (Sell button)
///
/// The list reloads by itself the moment a charity sends a request.
class BusinessCharitiesScreen extends StatefulWidget {
  final RequestType type;
  const BusinessCharitiesScreen({super.key, required this.type});

  @override
  State<BusinessCharitiesScreen> createState() => _BusinessCharitiesScreenState();
}

class _BusinessCharitiesScreenState extends State<BusinessCharitiesScreen> {
  List<CharitySummary> _charities = [];
  bool _loading = true;
  String? _error;
  LiveRefresher? _live;

  bool get _isSell => widget.type == RequestType.discount;

  @override
  void initState() {
    super.initState();
    _load();
    try {
      _live = LiveRefresher(
        sources: [LiveSource('donation_requests', 'business_id', AppSession.userId)],
        onChange: () => _load(quiet: true),
      )..start();
    } catch (_) {
      // Not logged in: _load() shows the message.
    }
  }

  @override
  void dispose() {
    _live?.dispose();
    super.dispose();
  }

  /// [quiet] = a background refresh: no spinner, and new requests are announced.
  Future<void> _load({bool quiet = false}) async {
    if (!quiet) setState(() => _loading = true);
    try {
      final list = await LiveRepository.charitiesFor(widget.type);
      if (!mounted) return;

      if (quiet) _announceNew(_charities, list);
      setState(() {
        _charities = list;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (quiet) return; // keep what is on screen; the next refresh retries
      setState(() {
        _error = describeError(e);
        _loading = false;
      });
    }
  }

  /// Tells the user when a charity is new or asked for more.
  void _announceNew(List<CharitySummary> before, List<CharitySummary> after) {
    final old = {for (final c in before) c.charityId: c.pendingUnits};
    for (final c in after) {
      final was = old[c.charityId];
      if (c.pendingUnits > 0 && (was == null || c.pendingUnits > was)) {
        showMessage(context, 'New request from ${c.name}');
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _charities.fold<int>(0, (n, c) => n + c.pendingLines);

    return FoodScaffold(
      subtitle: _isSell ? 'Inventory · Sell' : 'Inventory · Donate',
      currentIndex: _isSell ? 1 : 3,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _isSell ? 'Discount requests' : 'Donation requests',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.dark,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (_live != null) LiveBadge(live: _live!.isLive),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _isSell
                ? 'Charities that asked to buy your discounted food. Choose one to review.'
                : 'Charities that asked for a donation. Choose one to review.',
            style: const TextStyle(fontSize: 13, color: AppColors.textGrey),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (!_loading && _error == null)
                PillTag(
                  text: '$waiting waiting',
                  background: StatusColors.waitingBg,
                  foreground: StatusColors.waitingFg,
                ),
              const Spacer(),
              if (_isSell)
                TextButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SellScreen()),
                  ),
                  icon: const Icon(Icons.local_offer_outlined, size: 16),
                  label: const Text('Set discounts'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.green),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (_charities.isEmpty) {
      return EmptyView(
        icon: Icons.hourglass_empty_rounded,
        title: 'No requests yet',
        message: _isSell
            ? 'When a charity requests your discounted food it appears here by itself.'
            : 'When a charity requests a donation it appears here by itself.',
      );
    }
    return RefreshIndicator(
      color: AppColors.green,
      onRefresh: () => _load(quiet: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: _charities.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) => _card(_charities[i]),
      ),
    );
  }

  Widget _card(CharitySummary c) {
    final hasWaiting = c.pendingLines > 0;
    return SoftCard(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BusinessRequestsScreen(charity: c, type: widget.type),
          ),
        );
        if (mounted) _load(quiet: true);
      },
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              color: AppColors.softGreen,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.volunteer_activism_outlined,
                color: AppColors.green),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.dark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  hasWaiting
                      ? '${c.pendingLines} item${c.pendingLines == 1 ? '' : 's'} · ${c.pendingUnits} units waiting'
                      : 'All confirmed (${c.confirmedLines})',
                  style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
                ),
                if (c.lastRequestAt != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Last request ${formatDateTime(c.lastRequestAt)}',
                    style: const TextStyle(fontSize: 11, color: AppColors.hint),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (hasWaiting)
            const PillTag(
              text: 'New',
              background: StatusColors.waitingBg,
              foreground: StatusColors.waitingFg,
            )
          else
            const Icon(Icons.check_circle_rounded, color: AppColors.green),
          const Icon(Icons.chevron_right_rounded, color: AppColors.hint),
        ],
      ),
    );
  }
}
