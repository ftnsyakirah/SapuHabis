import 'package:flutter/material.dart';

import '../food_business/food_models.dart' show resolveImagePath;
import '../food_business/food_repository.dart' show describeError;
import '../food_business/food_ui.dart';
import '../food_business/food_widgets.dart';
import '../services/session.dart';
import '../theme/app_colors.dart';
import 'live_repository.dart';
import 'live_widgets.dart';
import 'report_screen.dart';
import 'request_models.dart';

/// Food Business: "choose foodcharity -> list of donate/discount request food
/// -> generate report". Confirm each line, then generate the report.
class BusinessRequestsScreen extends StatefulWidget {
  final CharitySummary charity;
  final RequestType type;

  const BusinessRequestsScreen({
    super.key,
    required this.charity,
    required this.type,
  });

  @override
  State<BusinessRequestsScreen> createState() => _BusinessRequestsScreenState();
}

class _BusinessRequestsScreenState extends State<BusinessRequestsScreen> {
  List<RequestLine> _lines = [];
  final Set<int> _saving = {};
  bool _loading = true;
  bool _reporting = false;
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
      final lines =
          await LiveRepository.requestsFrom(widget.charity.charityId, widget.type);
      if (!mounted) return;
      setState(() {
        _lines = lines;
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

  Future<void> _confirm(RequestLine l) async {
    setState(() => _saving.add(l.id));
    try {
      await LiveRepository.confirm(l.id);
      showMessage(context, '${l.itemName} confirmed');
      await _load(quiet: true);
    } catch (e) {
      showMessage(context, describeError(e));
      await _load(quiet: true); // the row may have changed (stock, cancelled)
    } finally {
      if (mounted) setState(() => _saving.remove(l.id));
    }
  }

  Future<void> _confirmAll() async {
    final todo = _lines.where((l) => l.isPending && l.enoughStock).toList();
    for (final l in todo) {
      if (!mounted) return;
      await _confirm(l);
    }
  }

  Future<void> _report() async {
    setState(() => _reporting = true);
    try {
      final report = await LiveRepository.generateReport(
          widget.charity.charityId, widget.type);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ReportScreen(report: report)),
      );
    } catch (e) {
      showMessage(context, describeError(e));
    } finally {
      if (mounted) setState(() => _reporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = _lines.where((l) => l.isPending).toList();
    final canConfirmAll = pending.where((l) => l.enoughStock).length > 1;

    return FoodScaffold(
      subtitle: _isSell ? 'Sell · ${widget.charity.name}' : 'Donate · ${widget.charity.name}',
      currentIndex: _isSell ? 1 : 3,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.charity.name,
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
                ? 'Food this charity wants to buy at a discount.'
                : 'Food this charity is asking you to donate.',
            style: const TextStyle(fontSize: 13, color: AppColors.textGrey),
          ),
          const SizedBox(height: 12),
          Expanded(child: _body()),
          if (!_loading && _error == null && _lines.isNotEmpty) ...[
            const SizedBox(height: 8),
            if (canConfirmAll) ...[
              WideButton(
                label: 'Confirm all waiting (${pending.length})',
                icon: Icons.done_all_rounded,
                onPressed: _saving.isEmpty ? _confirmAll : null,
              ),
              const SizedBox(height: 8),
            ],
            WideButton(
              label: 'Generate report',
              icon: Icons.description_outlined,
              outlined: canConfirmAll,
              busy: _reporting,
              onPressed: _report,
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (_lines.isEmpty) {
      return const EmptyView(
        icon: Icons.check_rounded,
        title: 'Nothing waiting',
        message: 'This charity has no open requests right now.',
      );
    }
    return RefreshIndicator(
      color: AppColors.green,
      onRefresh: () => _load(quiet: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 12),
        itemCount: _lines.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) => _lineCard(_lines[i]),
      ),
    );
  }

  Widget _lineCard(RequestLine l) {
    final saving = _saving.contains(l.id);
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ItemThumb(path: resolveImagePath(l.image)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.itemName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.dark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isSell && l.unitPrice != null
                          ? '${money(l.unitPrice!)} each · -${l.discountPercent}%  ·  total ${money(l.lineTotal)}'
                          : 'Free donation',
                      style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'In stock: ${l.stock} ${l.unit}',
                      style: TextStyle(
                        fontSize: 12,
                        color: l.isPending && !l.enoughStock
                            ? FoodUi.red
                            : AppColors.hint,
                        fontWeight: l.isPending && !l.enoughStock
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PillTag(
                text: '${l.quantity} ${l.unit}',
                background: AppColors.softGreen,
                foreground: AppColors.green,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (l.isPending)
            SizedBox(
              width: double.infinity,
              height: 42,
              child: ElevatedButton(
                onPressed: saving || !l.enoughStock ? null : () => _confirm(l),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppColors.border,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.2, color: Colors.white),
                      )
                    : Text(
                        l.enoughStock ? 'Confirm' : 'Not enough stock',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
              ),
            )
          else
            Align(
              alignment: Alignment.centerLeft,
              child: PillTag(
                text: 'Confirmed ${formatDateTime(l.confirmedAt)}',
                background: StatusColors.doneBg,
                foreground: StatusColors.doneFg,
                icon: Icons.check_rounded,
              ),
            ),
        ],
      ),
    );
  }
}
