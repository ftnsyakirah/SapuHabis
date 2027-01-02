// Data models for the Food Business screens.
// They are built from rows of the Supabase tables
// `inventory_items` and `donation_requests`.

import 'dashboard_models.dart' show RiskLevel;

const _monthShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// 12 Oct 2026
String formatDayMonthYear(DateTime d) =>
    '${d.day} ${_monthShort[d.month - 1]} ${d.year}';

/// 'bread.jpg'        -> 'assets/images/bread.jpg'
/// 'https://...'      -> kept as it is (e.g. a Supabase Storage link)
/// null or empty      -> '' (the screens then show an icon)
String resolveImagePath(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return '';
  if (v.startsWith('http://') || v.startsWith('https://') || v.startsWith('assets/')) {
    return v;
  }
  return 'assets/images/$v';
}

class InventoryItem {
  final int id;
  final String name;
  final int quantity;
  final String unit;
  final DateTime expiryDate;
  final double price;
  final int discountPercent;
  final String image;

  const InventoryItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.expiryDate,
    required this.price,
    required this.discountPercent,
    required this.image,
  });

  factory InventoryItem.fromMap(Map<String, dynamic> m) {
    return InventoryItem(
      id: (m['id'] as num).toInt(),
      name: (m['name'] ?? '') as String,
      quantity: ((m['quantity'] ?? 0) as num).toInt(),
      unit: (m['unit'] ?? 'packs') as String,
      expiryDate: DateTime.parse(m['expiry_date'] as String),
      price: ((m['price'] ?? 0) as num).toDouble(),
      discountPercent: ((m['discount_percent'] ?? 0) as num).toInt(),
      image: resolveImagePath(m['image_url'] as String?),
    );
  }

  /// "50 packs · 12 Oct 2026"
  String get detail => '$quantity $unit · ${formatDayMonthYear(expiryDate)}';

  /// Days from today until expiry (negative = already expired).
  int get daysLeft {
    final now = DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final expiry = DateTime.utc(expiryDate.year, expiryDate.month, expiryDate.day);
    return expiry.difference(today).inDays;
  }

  /// 2 days or less = high risk, 3 days = medium, more = low.
  RiskLevel get risk => daysLeft <= 2
      ? RiskLevel.high
      : daysLeft == 3
          ? RiskLevel.medium
          : RiskLevel.low;

  String get daysLabel {
    if (daysLeft < 0) return 'Expired';
    if (daysLeft == 0) return 'Today';
    if (daysLeft == 1) return '1 day';
    return '$daysLeft days';
  }

  InventoryItem withDiscount(int percent) => InventoryItem(
        id: id,
        name: name,
        quantity: quantity,
        unit: unit,
        expiryDate: expiryDate,
        price: price,
        discountPercent: percent,
        image: image,
      );
}

class DonationRequest {
  final int id;
  final int itemId;
  final String name;
  final String image;
  final String requestedBy;
  final int quantity;
  final String unit;

  const DonationRequest({
    required this.id,
    required this.itemId,
    required this.name,
    required this.image,
    required this.requestedBy,
    required this.quantity,
    required this.unit,
  });

  /// `m` is a donation_requests row, with the item joined in as `inventory_items`.
  factory DonationRequest.fromMap(Map<String, dynamic> m) {
    final joined = m['inventory_items'];
    final item = joined is Map<String, dynamic> ? joined : const <String, dynamic>{};

    return DonationRequest(
      id: (m['id'] as num).toInt(),
      itemId: (m['item_id'] as num).toInt(),
      name: (item['name'] ?? 'Item') as String,
      image: resolveImagePath(item['image_url'] as String?),
      requestedBy: (m['charity_name'] ?? '') as String,
      quantity: ((m['quantity'] ?? 0) as num).toInt(),
      unit: (item['unit'] ?? 'packs') as String,
    );
  }
}