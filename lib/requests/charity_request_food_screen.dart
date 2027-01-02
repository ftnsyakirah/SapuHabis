import 'package:flutter/material.dart';

import '../food_business/food_models.dart' show resolveImagePath;
import '../food_business/food_repository.dart' show describeError;
import '../food_business/food_ui.dart';
import '../food_business/food_widgets.dart' show ItemThumb;
import '../theme/app_colors.dart';
import 'charity_requests_screen.dart';
import 'live_repository.dart';
import 'live_widgets.dart';
import 'request_models.dart';

/// Food Charity, steps 2-3: choose Donate or Discount, pick the food and
/// quantities, then "confirm request". The business sees it straight away.
class CharityRequestFoodScreen extends StatefulWidget {
  final FoodBusiness business;
  const CharityRequestFoodScreen({super.key, required this.business});

  @override
  State<CharityRequestFoodScreen> createState() => _CharityRequestFoodScreenState();
}

class _CharityRequestFoodScreenState extends State<CharityRequestFoodScreen> {
  RequestType _type = RequestType.donate;
  List<BusinessItem> _items = [];
  final Map<int, int> _qty = {}; // item id -> wanted quantity
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _qty.clear();
    });
    try {
      final items = await LiveRepository.businessItems(widget.business.id, _type);
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = describeError(e);
        _loading = false;
      });
    }
  }

  int get _selectedLines => _qty.values.where((q) => q > 0).length;
  int get _selectedUnits => _qty.values.fold(0, (a, b) => a + b);

  double get _total => _items.fold<double>(
      0, (t, i) => t + (_qty[i.id] ?? 0) * (_type == RequestType.discount ? i.discountedPrice : 0));

  void _setQty(BusinessItem item, int q) =>
      setState(() => _qty[item.id] = q.clamp(0, item.quantity).toInt());

  Future<void> _submit() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Send ${_type.label.toLowerCase()} request?',
          style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.dark),
        ),
        content: Text(
          '$_selectedLines item${_selectedLines == 1 ? '' : 's'} · $_selectedUnits units\n'
          'to ${widget.business.name}'
          '${_type == RequestType.discount ? '\nTotal ${money(_total)}' : ''}',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true), child: const Text('Send')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _sending = true);
    try {
      await LiveRepository.requestItems(
        businessId: widget.business.id,
        type: _type,
        quantities: _qty,
      );
      if (!mounted) return;
      showMessage(context, 'Request sent to ${widget.business.name}');
      // Show "My requests" so the charity can watch the answer arrive.
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const CharityRequestsScreen()),
      );
    } catch (e) {
      showMessage(context, describeError(e));
      if (mounted) {
        setState(() => _sending = false);
        _load(); // stock may have changed
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RequestsPage(
      barSubtitle: widget.business.name,
      title: 'Request food',
      description: 'Choose what you need from ${widget.business.name}.',
      bottom: _selectedLines == 0
          ? null
          : WideButton(
              label: 'Confirm request · $_selectedLines item${_selectedLines == 1 ? '' : 's'}'
                  '${_type == RequestType.discount ? ' · ${money(_total)}' : ''}',
              icon: Icons.check_rounded,
              busy: _sending,
              onPressed: _submit,
            ),
      body: Column(
        children: [
          _typeToggle(),
          const SizedBox(height: 12),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _typeToggle() {
    Widget tab(RequestType t, String label, IconData icon) {
      final on = _type == t;
      return Expanded(
        child: GestureDetector(
          onTap: _sending || on
              ? null
              : () {
                  setState(() => _type = t);
                  _load();
                },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: on ? AppColors.green : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: on ? AppColors.green : AppColors.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: on ? Colors.white : AppColors.green),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: on ? Colors.white : AppColors.dark,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        tab(RequestType.donate, 'Donated food', Icons.volunteer_activism_outlined),
        const SizedBox(width: 10),
        tab(RequestType.discount, 'Discounted food', Icons.local_offer_outlined),
      ],
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (_items.isEmpty) {
      return EmptyView(
        icon: Icons.inventory_2_outlined,
        title: 'Nothing available',
        message: _type == RequestType.discount
            ? 'This business has no discounted food right now.'
            : 'This business has no food in stock right now.',
      );
    }
    return RefreshIndicator(
      color: AppColors.green,
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 12),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) => _itemCard(_items[i]),
      ),
    );
  }

  Widget _itemCard(BusinessItem it) {
    final q = _qty[it.id] ?? 0;
    final isDiscount = _type == RequestType.discount;
    return SoftCard(
      padding: const EdgeInsets.all(12),
      color: q > 0 ? AppColors.softGreen : Colors.white,
      child: Row(
        children: [
          ItemThumb(path: resolveImagePath(it.image)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  it.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.dark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${it.quantity} ${it.unit} available · ${it.daysLabel}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
                ),
                if (isDiscount) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${money(it.discountedPrice)} each  (-${it.discountPercent}%)',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: FoodUi.amber,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          _stepper(it, q),
        ],
      ),
    );
  }

  Widget _stepper(BusinessItem it, int q) {
    Widget btn(IconData icon, VoidCallback? onTap) => InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: onTap == null ? AppColors.border : AppColors.green,
            ),
            child: Icon(icon, size: 16, color: Colors.white),
          ),
        );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn(Icons.remove_rounded, q > 0 && !_sending ? () => _setQty(it, q - 1) : null),
        SizedBox(
          width: 30,
          child: Text(
            '$q',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.dark,
            ),
          ),
        ),
        btn(Icons.add_rounded,
            q < it.quantity && !_sending ? () => _setQty(it, q + 1) : null),
      ],
    );
  }
}
