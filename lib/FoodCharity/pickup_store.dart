import 'package:flutter/foundation.dart';

/// Stages of a pickup, in order.
enum PickupStage { scheduled, preparing, ready, collected }

extension PickupStageText on PickupStage {
  /// Short label for chips.
  String get chip => switch (this) {
        PickupStage.scheduled => 'Scheduled',
        PickupStage.preparing => 'Preparing',
        PickupStage.ready => 'Ready',
        PickupStage.collected => 'Collected',
      };

  /// Headline for cards.
  String get headline => switch (this) {
        PickupStage.scheduled => 'Pickup scheduled',
        PickupStage.preparing => 'Supermarket is preparing your items',
        PickupStage.ready => 'Your items are ready for pickup!',
        PickupStage.collected => 'Items collected',
      };
}

class PickupRecord {
  final String id, itemName, itemMeta, when, code, qrData;
  final String? image;
  PickupStage stage;

  PickupRecord({
    required this.id,
    required this.itemName,
    required this.itemMeta,
    required this.when,
    required this.code,
    required this.qrData,
    this.image,
    this.stage = PickupStage.scheduled,
  });

  /// "75 packs · AEON Tebrau" -> "AEON Tebrau"
  String get store => itemMeta.contains(' · ') ? itemMeta.split(' · ').last : itemMeta;
}

/// One shared list of pickups. Every screen reads from and writes to this,
/// so a change on one screen shows up everywhere straight away.
///
/// Later you can replace the inside of this class with Firebase/Firestore
/// without changing the screens.
class PickupStore extends ChangeNotifier {
  PickupStore._();
  static final PickupStore instance = PickupStore._();

  final List<PickupRecord> _items = [];

  List<PickupRecord> get all => List.unmodifiable(_items);

  /// Pickups that are not collected yet.
  List<PickupRecord> get active =>
      _items.where((p) => p.stage != PickupStage.collected).toList();

  PickupRecord add({
    required String itemName,
    required String itemMeta,
    required String when,
    String? image,
    String? pickupCode,
    String? pickupQrData,
  }) {
    final millis = DateTime.now().millisecondsSinceEpoch;
    final code = pickupCode ??
    'SH-${(millis % 1000000).toString().padLeft(6, '0')}';
    final record = PickupRecord(
      id: '$millis',
      itemName: itemName,
      itemMeta: itemMeta,
      when: when,
      code: code,
      qrData: pickupQrData ?? 'SAPUHABIS|$code|$itemName|$when',
      image: image,
    );
    _items.insert(0, record);
    notifyListeners();
    return record;
  }

  void setStage(PickupRecord record, PickupStage stage) {
    if (record.stage == stage) return;
    record.stage = stage;
    notifyListeners();
  }

  void remove(PickupRecord record) {
    _items.remove(record);
    notifyListeners();
  }
}