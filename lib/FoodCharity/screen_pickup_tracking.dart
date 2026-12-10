import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

// Same extra colours as the other FoodCharity screens.
const _card = Color(0xFFFFFDF8);
const _line = Color(0xFFE4DCCB);
const _mint = Color(0xFFE1ECD9);
const _thumb = Color(0xFFF1E7D2);
const _teal = Color(0xFF2A9D8F);

/// Stages of a pickup, in order.
enum PickupStage { scheduled, preparing, ready, collected }

class PickupOrder {
  final String itemName, itemMeta, when, method;
  final String? image;
  final String address;
  final PickupStage stage;

  const PickupOrder({
    required this.itemName,
    required this.itemMeta,
    required this.when,
    required this.method,
    this.image,
    this.address = 'Collect at the store customer service counter',
    this.stage = PickupStage.scheduled,
  });

  /// "75 packs · AEON Tebrau" -> "AEON Tebrau"
  String get store => itemMeta.contains(' · ') ? itemMeta.split(' · ').last : itemMeta;
}

class PickupTrackingScreen extends StatefulWidget {
  final PickupOrder order;
  final String foodBank;

  const PickupTrackingScreen({
    super.key,
    required this.order,
    this.foodBank = 'Johor Food Bank',
  });

  @override
  State<PickupTrackingScreen> createState() => _PickupTrackingScreenState();
}

class _PickupTrackingScreenState extends State<PickupTrackingScreen> {
  late PickupStage _stage = widget.order.stage;

  // title, helper text and icon for each stage
  static const _info = {
    PickupStage.scheduled: (
      'Pickup scheduled',
      'The supermarket will start preparing your items soon.',
      Icons.event_available
    ),
    PickupStage.preparing: (
      'Supermarket is preparing your items',
      'We\'ll notify you once your items are ready for pickup.',
      Icons.shopping_basket
    ),
    PickupStage.ready: (
      'Your items are ready for pickup',
      'Please collect them during your pickup slot.',
      Icons.local_shipping
    ),
    PickupStage.collected: (
      'Items collected',
      'Thank you for helping reduce food waste!',
      Icons.check_circle
    ),
  };

  static const _stepIcons = [
    Icons.event_available,
    Icons.shopping_basket_outlined,
    Icons.local_shipping_outlined,
    Icons.home_outlined,
  ];

  BoxDecoration _box(double r) => BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: _line));

  // DEMO ONLY: moves to the next status. In the real app this should be
  // updated by your database (e.g. Firebase) when the supermarket changes it.
  void _advance() {
    if (_stage.index < PickupStage.values.length - 1) {
      setState(() => _stage = PickupStage.values[_stage.index + 1]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = _info[_stage]!;
    final o = widget.order;
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            _header(),
            const SizedBox(height: 14),
            const Text('Pickup Details',
                style: TextStyle(
                    fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.dark)),
            const SizedBox(height: 12),

            // Status card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: _box(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Pickup slot: ${o.when}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textGrey)),
                      const SizedBox(height: 6),
                      Text(info.$1,
                          style: const TextStyle(
                              fontSize: 18,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                              color: AppColors.dark)),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 56,
                    height: 56,
                    decoration:
                        const BoxDecoration(color: _mint, shape: BoxShape.circle),
                    child: Icon(info.$3, size: 28, color: AppColors.green),
                  ),
                ]),
                const SizedBox(height: 16),
                _stepper(),
                const SizedBox(height: 8),
                Text(info.$2,
                    style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
              ]),
            ),
            const SizedBox(height: 12),

            // Take from / deliver to
            Container(
              padding: const EdgeInsets.all(16),
              decoration: _box(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _dotLabel('Take from', AppColors.green),
                const SizedBox(height: 6),
                Text(o.store,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.dark)),
                const SizedBox(height: 2),
                Text(o.address,
                    style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
                const SizedBox(height: 16),
                _dotLabel('Deliver to', _teal),
                const SizedBox(height: 6),
                Text(widget.foodBank,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.dark)),
                const SizedBox(height: 2),
                Text('Collection method: ${o.method}',
                    style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
              ]),
            ),
            const SizedBox(height: 12),

            // Item details
            Container(
              padding: const EdgeInsets.all(16),
              decoration: _box(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Item Details',
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.dark)),
                const SizedBox(height: 10),
                Row(children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                        color: _thumb, borderRadius: BorderRadius.circular(10)),
                    clipBehavior: Clip.antiAlias,
                    child: o.image != null
                        ? Image.asset(o.image!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.fastfood, color: AppColors.dark))
                        : const Icon(Icons.fastfood, color: AppColors.dark),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(o.itemName,
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.dark)),
                      const SizedBox(height: 2),
                      Text(o.itemMeta,
                          style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
                    ]),
                  ),
                ]),
                const Divider(height: 24, color: _line),
                const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('Total items',
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.dark)),
                  Text('1 item',
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.dark)),
                ]),
              ]),
            ),
            const SizedBox(height: 16),

            // Actions
            if (_stage == PickupStage.ready)
              _primaryButton('Confirm Collected', _advance),
            if (_stage == PickupStage.collected)
              _primaryButton(
                  'Back to Dashboard', () => Navigator.of(context).popUntil((r) => r.isFirst)),
            if (_stage != PickupStage.collected)
              Center(
                child: TextButton(
                  onPressed: _advance,
                  child: const Text('Demo: simulate next status update',
                      style: TextStyle(fontSize: 10, color: AppColors.textGrey)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ---------- pieces ----------

  Widget _header() => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                  color: _card, shape: BoxShape.circle, border: Border.all(color: _line)),
              child: const Icon(Icons.arrow_back, size: 18, color: AppColors.dark),
            ),
          ),
          Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _line),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset('assets/images/logo.jpg', fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: 6),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              const Text('SapuHabis!',
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.green)),
              Text(widget.foodBank,
                  style: const TextStyle(fontSize: 8, color: AppColors.textGrey)),
            ]),
          ]),
        ],
      );

  /// Four icons joined by three bars; completed steps are green.
  Widget _stepper() {
    final current = _stage.index;
    final children = <Widget>[];
    for (int i = 0; i < _stepIcons.length; i++) {
      children.add(Icon(_stepIcons[i],
          size: 22, color: i <= current ? AppColors.green : _line));
      if (i < _stepIcons.length - 1) {
        children.add(Expanded(
          child: Container(
            height: 4,
            margin: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: i < current ? AppColors.green : _mint,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ));
      }
    }
    return Row(children: children);
  }

  Widget _dotLabel(String text, Color color) => Row(children: [
        Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Text(text, style: const TextStyle(fontSize: 11, color: AppColors.textGrey)),
      ]);

  Widget _primaryButton(String label, VoidCallback onTap) => SizedBox(
        height: 46,
        child: ElevatedButton(
          onPressed: onTap,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.green,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ),
      );
}