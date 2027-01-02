import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../food_business/food_models.dart' show resolveImagePath;
import '../food_business/food_repository.dart' show describeError;
import '../food_business/food_ui.dart';
import '../food_business/food_widgets.dart' show ItemThumb;
import '../services/session.dart';
import '../theme/app_colors.dart';
import 'live_repository.dart';
import 'live_widgets.dart';
import 'request_models.dart';

/// Food Charity, last steps: "get confirmation from the food business",
/// then "schedule the pickup".
///
/// Each request changes from Waiting -> Confirmed on its own the moment the
/// food business confirms it.
class CharityRequestsScreen extends StatefulWidget {
  /// 0 All, 1 Waiting, 2 Confirmed (to schedule), 3 Pickup set
  final int initialFilter;
  const CharityRequestsScreen({super.key, this.initialFilter = 0});

  @override
  State<CharityRequestsScreen> createState() => _CharityRequestsScreenState();
}

class _CharityRequestsScreenState extends State<CharityRequestsScreen> {
  static const _filters = ['All', 'Waiting', 'Confirmed', 'Pickup set'];

  List<MyRequest> _all = [];
  late int _filter = widget.initialFilter.clamp(0, _filters.length - 1).toInt();
  final Set<int> _busy = {};
  bool _loading = true;
  String? _error;
  LiveRefresher? _live;

  @override
  void initState() {
    super.initState();
    _load();
    try {
      final id = AppSession.userId;
      _live = LiveRefresher(
        sources: [
          LiveSource('donation_requests', 'charity_id', id),
          LiveSource('pickup_schedules', 'charity_user_id', id),
        ],
        onChange: () => _load(quiet: true),
      )..start();
    } catch (_) {}
  }

  @override
  void dispose() {
    _live?.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) setState(() => _loading = true);
    try {
      final list = await LiveRepository.myRequests();
      if (!mounted) return;
      if (quiet) _announceConfirmed(_all, list);
      setState(() {
        _all = list;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || quiet) return;
      setState(() {
        _error = describeError(e);
        _loading = false;
      });
    }
  }

  /// Tells the charity when a business confirms one of its requests.
  void _announceConfirmed(List<MyRequest> before, List<MyRequest> after) {
    final was = {for (final r in before) r.id: r.status};
    for (final r in after) {
      if (was[r.id] == 'pending' && r.status == 'confirmed') {
        showMessage(context,
            '${r.businessName} confirmed ${r.itemName}. You can schedule the pickup.');
        return;
      }
    }
  }

  List<MyRequest> get _visible {
    switch (_filter) {
      case 1:
        return _all.where((r) => r.isWaiting).toList();
      case 2:
        return _all.where((r) => r.needsPickup).toList();
      case 3:
        return _all.where((r) => r.hasPickup).toList();
      default:
        return _all;
    }
  }

  Future<void> _cancel(MyRequest r) async {
    setState(() => _busy.add(r.id));
    try {
      await LiveRepository.cancelRequest(r.id);
      showMessage(context, 'Request cancelled');
      await _load(quiet: true);
    } catch (e) {
      showMessage(context, describeError(e));
    } finally {
      if (mounted) setState(() => _busy.remove(r.id));
    }
  }

  Future<void> _schedule(MyRequest r) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 30)),
      helpText: 'Pickup date',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 1))),
      helpText: 'Pickup time',
    );
    if (time == null || !mounted) return;

    final when = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() => _busy.add(r.id));
    try {
      final ticket = await LiveRepository.schedulePickup(r.id, when);
      if (!mounted) return;
      await _load(quiet: true);
      if (!mounted) return;
      await _showTicket(r.itemName, r.businessName, ticket.time ?? when,
          ticket.code, ticket.qrData);
    } catch (e) {
      showMessage(context, describeError(e));
    } finally {
      if (mounted) setState(() => _busy.remove(r.id));
    }
  }

  Future<void> _showTicket(
      String item, String business, DateTime when, String code, String qr) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Pickup ticket',
          style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.dark),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(10),
              child: QrImageView(data: qr, size: 180),
            ),
            const SizedBox(height: 12),
            Text(
              code,
              style: const TextStyle(
                fontSize: 24,
                letterSpacing: 4,
                fontWeight: FontWeight.w800,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$item\n$business\n${formatDateTime(when)}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppColors.textGrey),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _all.where((r) => r.isWaiting).length;
    final toSchedule = _all.where((r) => r.needsPickup).length;

    return RequestsPage(
      barSubtitle: 'My requests',
      title: 'My requests',
      description: toSchedule > 0
          ? '$toSchedule confirmed · ready to schedule pickup'
          : waiting > 0
              ? '$waiting waiting for the food business to confirm'
              : 'Your requests and pickups.',
      trailing: _live == null ? null : LiveBadge(live: _live!.isLive),
      body: Column(
        children: [
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ChoiceChip(
                label: Text(_filters[i]),
                selected: _filter == i,
                onSelected: (_) => setState(() => _filter = i),
                selectedColor: AppColors.green,
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.border),
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                  color: _filter == i ? Colors.white : AppColors.dark,
                ),
                showCheckmark: false,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final list = _visible;
    if (list.isEmpty) {
      return EmptyView(
        icon: Icons.inbox_outlined,
        title: _all.isEmpty ? 'No requests yet' : 'Nothing here',
        message: _all.isEmpty
            ? 'Choose a food business and request food. It will show up here.'
            : 'No requests match this filter.',
      );
    }
    return RefreshIndicator(
      color: AppColors.green,
      onRefresh: () => _load(quiet: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) => _card(list[i]),
      ),
    );
  }

  ({String text, Color bg, Color fg}) _pill(MyRequest r) {
    if (r.isCancelled) {
      return (text: 'Cancelled', bg: StatusColors.mutedBg, fg: StatusColors.mutedFg);
    }
    if (r.hasPickup) {
      return (text: 'Pickup set', bg: StatusColors.doneBg, fg: StatusColors.doneFg);
    }
    if (r.status == 'confirmed') {
      return (text: 'Confirmed', bg: StatusColors.doneBg, fg: StatusColors.doneFg);
    }
    return (text: 'Waiting', bg: StatusColors.waitingBg, fg: StatusColors.waitingFg);
  }

  Widget _card(MyRequest r) {
    final pill = _pill(r);
    final busy = _busy.contains(r.id);
    final isDiscount = r.type == RequestType.discount;

    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ItemThumb(path: resolveImagePath(r.image)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.itemName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.dark,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${r.quantity} ${r.unit} · ${r.businessName}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isDiscount && r.unitPrice != null
                          ? 'Discount · ${money(r.unitPrice! * r.quantity)}'
                          : 'Donation',
                      style: const TextStyle(fontSize: 12, color: AppColors.hint),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PillTag(text: pill.text, background: pill.bg, foreground: pill.fg),
            ],
          ),
          if (r.hasPickup) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.event_available_outlined,
                    size: 16, color: AppColors.green),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Pickup ${formatDateTime(r.pickupTime)} · code ${r.pickupCode ?? ''}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.dark,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _showTicket(
                    r.itemName,
                    r.businessName,
                    r.pickupTime ?? DateTime.now(),
                    r.pickupCode ?? '',
                    r.qrData ?? '',
                  ),
                  child: const Text('Show QR'),
                ),
              ],
            ),
          ] else if (r.needsPickup) ...[
            const SizedBox(height: 10),
            WideButton(
              label: 'Schedule pickup',
              icon: Icons.local_shipping_outlined,
              busy: busy,
              onPressed: () => _schedule(r),
            ),
          ] else if (r.isWaiting) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: busy ? null : () => _cancel(r),
                style: TextButton.styleFrom(foregroundColor: FoodUi.red),
                child: const Text('Cancel request'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
