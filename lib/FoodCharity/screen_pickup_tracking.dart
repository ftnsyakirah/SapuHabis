import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../theme/app_colors.dart';

// Same extra colours as the other FoodCharity screens.
const _card = Color(0xFFFFFDF8);
const _line = Color(0xFFE4DCCB);
const _mint = Color(0xFFE1ECD9);
const _thumb = Color(0xFFF1E7D2);

/// Stages of a pickup, in order.
enum PickupStage { scheduled, preparing, ready, collected }

class PickupOrder {
  final String itemName, itemMeta, when, method, code, qrData;
  final String? image;
  final String address;
  final PickupStage stage;

  const PickupOrder({
    required this.itemName,
    required this.itemMeta,
    required this.when,
    this.method = 'Pickup',
    this.code = '',
    this.qrData = '',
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

  BoxDecoration _box(double r) => BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: _line));

  // title, subtitle, status chip text for each stage
  (String, String, String) get _text => switch (_stage) {
        PickupStage.scheduled => (
            'Pickup scheduled',
            'We\'ll notify you when your items are ready.',
            'Scheduled'
          ),
        PickupStage.preparing => (
            'Preparing your items',
            'We\'ll notify you when your items are ready.',
            'Preparing'
          ),
        PickupStage.ready => (
            'Your items are ready!',
            'Please collect them at the supermarket counter.',
            'Ready'
          ),
        PickupStage.collected => (
            'Thank you for your support!',
            'You have collected your items.',
            'Collected'
          ),
      };

  void _snack(String msg, {IconData icon = Icons.check_circle}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Row(children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(msg)),
        ]),
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.green,
      ));
  }

  // DEMO ONLY: moves the status forward until it is ready. In the real app,
  // your database changes the status when the supermarket has packed the items,
  // and the user gets a push notification (see the notes in the chat).
  void _simulateUpdate() {
    if (_stage.index >= PickupStage.ready.index) return;
    setState(() => _stage = PickupStage.values[_stage.index + 1]);
    if (_stage == PickupStage.ready) {
      _snack('Your items are ready for pickup!', icon: Icons.notifications_active);
    }
  }

  Future<void> _confirmCollected() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Order collected?',
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.dark)),
        content: const Text('Confirm that you have received all your items.',
            style: TextStyle(fontSize: 12, color: AppColors.textGrey)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Not yet',
                style: TextStyle(color: AppColors.textGrey, fontWeight: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes, collected',
                style: TextStyle(color: AppColors.green, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      setState(() => _stage = PickupStage.collected);
      _snack('Thank you for helping reduce food waste!');
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final t = _text;
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          children: [
            _topBar(),
            const SizedBox(height: 16),

            // Status card with pickup number
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: _mint, borderRadius: BorderRadius.circular(20)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.$1,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.green)),
                const SizedBox(height: 2),
                Text(t.$2,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.dark)),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  decoration: BoxDecoration(
                      color: _card, borderRadius: BorderRadius.circular(16)),
                  child: Column(children: [
                    const Text('Your Pickup No:',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textGrey)),
                    const SizedBox(height: 8),
                    Text(o.code.isEmpty ? '-' : o.code,
                        style: const TextStyle(
                            fontSize: 30,
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.green)),
                    if (o.qrData.isNotEmpty && _stage != PickupStage.collected) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _line),
                        ),
                        child: QrImageView(
                          data: o.qrData,
                          version: QrVersions.auto,
                          size: 130,
                          backgroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text('Show this QR at the counter',
                          style: TextStyle(fontSize: 10, color: AppColors.textGrey)),
                    ],
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 12),

            // Two-column summary
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: _box(18),
              child: IntrinsicHeight(
                child: Row(children: [
                  Expanded(child: _stat('Pickup slot', o.when)),
                  const VerticalDivider(width: 1, color: _line),
                  Expanded(child: _stat('Status', t.$3, highlight: true)),
                ]),
              ),
            ),
            const SizedBox(height: 18),

            _row('Receiver name:', widget.foodBank),
            _row('Your order from:', o.store),
            _row('Your pickup ID:', o.code.isEmpty ? '-' : o.code),
            const SizedBox(height: 14),

            const Text('Items:',
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.dark)),
            const SizedBox(height: 10),
            Row(children: [
              Container(
                width: 56,
                height: 56,
                decoration:
                    BoxDecoration(color: _thumb, borderRadius: BorderRadius.circular(14)),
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
                          fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.dark)),
                  const SizedBox(height: 2),
                  Text(o.itemMeta,
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textGrey)),
                ]),
              ),
              const Text('x1',
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textGrey)),
            ]),

            if (_stage.index < PickupStage.ready.index)
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Center(
                  child: TextButton(
                    onPressed: _simulateUpdate,
                    child: const Text('Demo: simulate next status update',
                        style: TextStyle(fontSize: 10, color: AppColors.textGrey)),
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: SizedBox(height: 50, child: _bottomButton()),
        ),
      ),
    );
  }

  // ---------- pieces ----------

  Widget _topBar() => SizedBox(
        height: 40,
        child: Stack(alignment: Alignment.center, children: [
          const Text('Track your pickup',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.dark)),
          Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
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
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                    color: _card, shape: BoxShape.circle, border: Border.all(color: _line)),
                child: const Icon(Icons.notifications_none,
                    size: 18, color: AppColors.dark),
              ),
              if (_stage == PickupStage.ready)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                        color: Color(0xFFE5483C), shape: BoxShape.circle),
                  ),
                ),
            ]),
          ),
        ]),
      );

  Widget _stat(String label, String value, {bool highlight = false}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textGrey)),
          const SizedBox(height: 6),
          Text(value,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: highlight ? AppColors.green : AppColors.dark)),
        ]),
      );

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.dark)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(value,
                textAlign: TextAlign.right,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textGrey)),
          ),
        ]),
      );

  Widget _bottomButton() {
    final style = ElevatedButton.styleFrom(
      backgroundColor: AppColors.green,
      foregroundColor: Colors.white,
      disabledBackgroundColor: _line,
      disabledForegroundColor: AppColors.textGrey,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
    const textStyle = TextStyle(fontSize: 14, fontWeight: FontWeight.w800);

    return switch (_stage) {
      PickupStage.ready => ElevatedButton(
          onPressed: _confirmCollected,
          style: style,
          child: const Text('Order Collected', style: textStyle),
        ),
      PickupStage.collected => ElevatedButton(
          onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
          style: style,
          child: const Text('Back to Dashboard', style: textStyle),
        ),
      _ => ElevatedButton(
          onPressed: null,
          style: style,
          child: const Text('Waiting for items to be ready', style: textStyle),
        ),
    };
  }
}