import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'food_models.dart';
import 'food_repository.dart';
import 'food_ui.dart';
import 'food_widgets.dart';

class SellScreen extends StatefulWidget {
  const SellScreen({super.key});

  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen> {
  static const _options = [0, 5, 10, 15, 20, 25, 30, 40, 50];

  List<InventoryItem> _items = [];

  // Discount picked in each item's menu (only saved when "Add discount" is pressed).
  List<int> _selected = [];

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
      final items = await FoodRepository.fetchInventory();
      if (!mounted) return;
      setState(() {
        _items = items;
        _selected = [
          for (final i in items) i.discountPercent > 0 ? i.discountPercent : 10,
        ];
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

  /// Saves the chosen discount in the database (inventory_items.discount_percent).
  Future<void> _applyDiscount(int i) async {
    final item = _items[i];
    final percent = _selected[i];

    setState(() => _saving.add(item.id));
    try {
      await FoodRepository.setDiscount(itemId: item.id, percent: percent);
      if (!mounted) return;
      final index = _items.indexWhere((x) => x.id == item.id);
      setState(() {
        if (index != -1) _items[index] = item.withDiscount(percent);
      });
      _snack(percent == 0
          ? 'Discount removed from ${item.name}'
          : '${item.name}: $percent% discount saved');
    } catch (e) {
      _snack(describeError(e));
    } finally {
      if (mounted) setState(() => _saving.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final showReport = !_loading && _error == null && _items.isNotEmpty;

    return FoodScaffold(
      subtitle: 'Inventory · Sell',
      currentIndex: 1,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sell at a discount',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            showReport
                ? '${_items.length} items in your inventory. Choose a discount for each.'
                : 'Choose a discount for each item.',
            style: const TextStyle(fontSize: 13, color: AppColors.textGrey),
          ),
          const SizedBox(height: 14),
          Expanded(child: _buildBody()),
          if (showReport) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () => showSoonMessage(context, 'Report generation'),
                icon: const Icon(Icons.description_outlined, size: 20),
                label: const Text(
                  'Generate report',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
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
          const SizedBox(height: 14),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (_items.isEmpty) {
      return const EmptyView(
        icon: Icons.inventory_2_outlined,
        title: 'No items yet',
        message: 'Items in your inventory will show up here.',
      );
    }
    return RefreshIndicator(
      color: AppColors.green,
      onRefresh: () => _load(showSpinner: false),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 8),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) => _sellCard(i),
      ),
    );
  }

  Widget _sellCard(int i) {
    final item = _items[i];
    final selected = _selected[i];
    final isSaved = item.discountPercent == selected;
    final saving = _saving.contains(item.id);
    final discounted = item.price * (1 - selected / 100);

    final buttonLabel = isSaved
        ? 'Saved'
        : selected == 0
            ? 'Remove'
            : 'Add discount';

    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ItemThumb(path: item.image),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.dark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.detail,
                      style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          'RM ${discounted.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.green,
                          ),
                        ),
                        if (selected > 0)
                          Text(
                            'RM ${item.price.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textGrey,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        if (selected > 0)
                          PillTag(
                            text: '-$selected%',
                            background: FoodUi.amberSoft,
                            foreground: FoodUi.amber,
                          ),
                        if (isSaved && item.discountPercent > 0)
                          const PillTag(
                            text: 'Saved',
                            icon: Icons.check_rounded,
                            background: AppColors.softGreen,
                            foreground: AppColors.green,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _discountPicker(i)),
              const SizedBox(width: 10),
              SizedBox(
                height: 40,
                child: ElevatedButton(
                  onPressed: (isSaved || saving) ? null : () => _applyDiscount(i),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.softGreen,
                    disabledForegroundColor: AppColors.green,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.green,
                          ),
                        )
                      : Text(
                          buttonLabel,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _discountPicker(int i) {
    final value = _selected[i];
    return PopupMenuButton<int>(
      tooltip: 'Discount percentage',
      padding: EdgeInsets.zero,
      onSelected: (v) => setState(() => _selected[i] = v),
      itemBuilder: (_) => [
        for (final p in _options)
          PopupMenuItem<int>(
            value: p,
            child: Text(p == 0 ? 'No discount' : '$p% off'),
          ),
      ],
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.percent_rounded, size: 16, color: AppColors.green),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                value == 0 ? 'No discount' : '$value% off',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dark,
                ),
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 20,
              color: AppColors.textGrey,
            ),
          ],
        ),
      ),
    );
  }
}
