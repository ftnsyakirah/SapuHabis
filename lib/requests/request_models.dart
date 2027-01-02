// Data models for the live request flow (charity <-> food business).
// Every class is built from one row returned by a function in
// supabase/dynamic_requests.sql.

/// The two kinds of request in the flowchart.
enum RequestType { donate, discount }

extension RequestTypeText on RequestType {
  /// Value stored in donation_requests.request_type.
  String get value => name;

  String get label => this == RequestType.donate ? 'Donate' : 'Discount';

  static RequestType parse(String? v) =>
      v == 'discount' ? RequestType.discount : RequestType.donate;
}

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double _dbl(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
String _str(Object? v) => v == null ? '' : '$v';
DateTime? _time(Object? v) =>
    v == null ? null : DateTime.tryParse('$v')?.toLocal();

String money(num v) => 'RM ${v.toStringAsFixed(2)}';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// 14 Oct · 3:05 PM
String formatDateTime(DateTime? d) {
  if (d == null) return '';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  final ap = d.hour >= 12 ? 'PM' : 'AM';
  return '${d.day} ${_months[d.month - 1]} · $h:$m $ap';
}

/// A food business a charity can request from.
class FoodBusiness {
  final int id;
  final String name, address, phone;
  final int donateItems, discountItems;

  const FoodBusiness({
    required this.id,
    required this.name,
    required this.address,
    required this.phone,
    required this.donateItems,
    required this.discountItems,
  });

  factory FoodBusiness.fromMap(Map<String, dynamic> m) => FoodBusiness(
        id: _int(m['id']),
        name: _str(m['name']),
        address: _str(m['address']),
        phone: _str(m['phone']),
        donateItems: _int(m['donate_items']),
        discountItems: _int(m['discount_items']),
      );

  int itemsFor(RequestType t) =>
      t == RequestType.donate ? donateItems : discountItems;
}

/// An inventory item the charity can ask for.
class BusinessItem {
  final int id, quantity, discountPercent;
  final String name, unit, image;
  final DateTime expiry;
  final double price, discountedPrice;

  const BusinessItem({
    required this.id,
    required this.name,
    required this.unit,
    required this.quantity,
    required this.expiry,
    required this.price,
    required this.discountPercent,
    required this.discountedPrice,
    required this.image,
  });

  factory BusinessItem.fromMap(Map<String, dynamic> m) => BusinessItem(
        id: _int(m['id']),
        name: _str(m['name']),
        unit: _str(m['unit']),
        quantity: _int(m['quantity']),
        expiry: DateTime.tryParse(_str(m['expiry_date'])) ?? DateTime.now(),
        price: _dbl(m['price']),
        discountPercent: _int(m['discount_percent']),
        discountedPrice: _dbl(m['discounted_price']),
        image: _str(m['image_url']),
      );

  int get daysLeft {
    final n = DateTime.now();
    return DateTime(expiry.year, expiry.month, expiry.day)
        .difference(DateTime(n.year, n.month, n.day))
        .inDays;
  }

  String get daysLabel => daysLeft <= 0
      ? 'Expires today'
      : daysLeft == 1
          ? '1 day left'
          : '$daysLeft days left';
}

/// One row of the business's list: a charity that has requested from them.
class CharitySummary {
  final int charityId, pendingLines, pendingUnits, confirmedLines;
  final String name, address;
  final DateTime? lastRequestAt;

  const CharitySummary({
    required this.charityId,
    required this.name,
    required this.address,
    required this.pendingLines,
    required this.pendingUnits,
    required this.confirmedLines,
    required this.lastRequestAt,
  });

  factory CharitySummary.fromMap(Map<String, dynamic> m) => CharitySummary(
        charityId: _int(m['charity_id']),
        name: _str(m['charity_name']),
        address: _str(m['address']),
        pendingLines: _int(m['pending_lines']),
        pendingUnits: _int(m['pending_units']),
        confirmedLines: _int(m['confirmed_lines']),
        lastRequestAt: _time(m['last_request_at']),
      );
}

/// One requested food line, as the business sees it.
class RequestLine {
  final int id, itemId, quantity, stock, discountPercent;
  final String itemName, unit, image, status;
  final double listPrice;
  final double? unitPrice;
  final DateTime? createdAt, confirmedAt;

  const RequestLine({
    required this.id,
    required this.itemId,
    required this.itemName,
    required this.unit,
    required this.image,
    required this.quantity,
    required this.stock,
    required this.status,
    required this.discountPercent,
    required this.listPrice,
    required this.unitPrice,
    required this.createdAt,
    required this.confirmedAt,
  });

  factory RequestLine.fromMap(Map<String, dynamic> m) => RequestLine(
        id: _int(m['id']),
        itemId: _int(m['item_id']),
        itemName: _str(m['item_name']),
        unit: _str(m['unit']),
        image: _str(m['image_url']),
        quantity: _int(m['quantity']),
        stock: _int(m['stock']),
        status: _str(m['status']),
        discountPercent: _int(m['discount_percent']),
        listPrice: _dbl(m['price']),
        unitPrice: m['unit_price'] == null ? null : _dbl(m['unit_price']),
        createdAt: _time(m['created_at']),
        confirmedAt: _time(m['confirmed_at']),
      );

  bool get isPending => status == 'pending';
  bool get enoughStock => stock >= quantity;

  /// What the charity pays for this line (0 for a donation).
  double get lineTotal => (unitPrice ?? 0) * quantity;
}

/// One request as the charity sees it (with pickup details when scheduled).
class MyRequest {
  final int id, quantity, businessId, discountPercent;
  final RequestType type;
  final String status, itemName, unit, image, businessName;
  final double? unitPrice;
  final DateTime? createdAt, confirmedAt, pickupTime;
  final int? pickupId;
  final String? pickupStatus, pickupCode, qrData;

  const MyRequest({
    required this.id,
    required this.type,
    required this.status,
    required this.quantity,
    required this.itemName,
    required this.unit,
    required this.image,
    required this.businessId,
    required this.businessName,
    required this.discountPercent,
    required this.unitPrice,
    required this.createdAt,
    required this.confirmedAt,
    required this.pickupId,
    required this.pickupTime,
    required this.pickupStatus,
    required this.pickupCode,
    required this.qrData,
  });

  factory MyRequest.fromMap(Map<String, dynamic> m) => MyRequest(
        id: _int(m['id']),
        type: RequestTypeText.parse(_str(m['request_type'])),
        status: _str(m['status']),
        quantity: _int(m['quantity']),
        itemName: _str(m['item_name']),
        unit: _str(m['unit']),
        image: _str(m['image_url']),
        businessId: _int(m['business_id']),
        businessName: _str(m['business_name']),
        discountPercent: _int(m['discount_percent']),
        unitPrice: m['unit_price'] == null ? null : _dbl(m['unit_price']),
        createdAt: _time(m['created_at']),
        confirmedAt: _time(m['confirmed_at']),
        pickupId: m['pickup_id'] == null ? null : _int(m['pickup_id']),
        pickupTime: _time(m['pickup_time']),
        pickupStatus: m['pickup_status'] as String?,
        pickupCode: m['pickup_code'] as String?,
        qrData: m['qr_data'] as String?,
      );

  bool get isWaiting => status == 'pending';
  bool get isCancelled => status == 'cancelled';
  bool get hasPickup => pickupId != null;
  bool get needsPickup => status == 'confirmed' && !hasPickup;
}

/// The report the business generates for one charity.
class ReportData {
  final int reportId, requests, confirmedLines, pendingLines, confirmedUnits;
  final double confirmedValue, confirmedSavings;
  final RequestType type;
  final String charityName;
  final DateTime? generatedAt;
  final List<ReportLine> lines;

  const ReportData({
    required this.reportId,
    required this.type,
    required this.charityName,
    required this.generatedAt,
    required this.requests,
    required this.confirmedLines,
    required this.pendingLines,
    required this.confirmedUnits,
    required this.confirmedValue,
    required this.confirmedSavings,
    required this.lines,
  });

  factory ReportData.fromMap(Map<String, dynamic> m) {
    final totals = (m['totals'] as Map?)?.cast<String, dynamic>() ?? const {};
    final lines = (m['lines'] as List?) ?? const [];
    return ReportData(
      reportId: _int(m['report_id']),
      type: RequestTypeText.parse(_str(m['type'])),
      charityName: _str(m['charity_name']),
      generatedAt: _time(m['generated_at']),
      requests: _int(totals['requests']),
      confirmedLines: _int(totals['confirmed_lines']),
      pendingLines: _int(totals['pending_lines']),
      confirmedUnits: _int(totals['confirmed_units']),
      confirmedValue: _dbl(totals['confirmed_value']),
      confirmedSavings: _dbl(totals['confirmed_savings']),
      lines: [
        for (final l in lines)
          ReportLine.fromMap((l as Map).cast<String, dynamic>()),
      ],
    );
  }

  /// Plain text version, for copying into a message or email.
  String toText() {
    final b = StringBuffer()
      ..writeln('SapuHabis! report #$reportId')
      ..writeln('${type.label} requests from $charityName')
      ..writeln('Generated: ${formatDateTime(generatedAt)}')
      ..writeln();
    for (final l in lines) {
      b.writeln('- ${l.item}: ${l.quantity} ${l.unit} (${l.status})'
          '${type == RequestType.discount ? ' · ${money(l.lineValue)}' : ''}');
    }
    b
      ..writeln()
      ..writeln('Confirmed: $confirmedLines lines, $confirmedUnits units')
      ..writeln('Waiting: $pendingLines lines');
    if (type == RequestType.discount) {
      b.writeln('Sales value: ${money(confirmedValue)}');
      b.writeln('Charity saved: ${money(confirmedSavings)}');
    } else {
      b.writeln('Value donated: ${money(confirmedValue)}');
    }
    return b.toString();
  }
}

class ReportLine {
  final String item, unit, status;
  final int quantity, discountPercent;
  final double lineValue;

  const ReportLine({
    required this.item,
    required this.unit,
    required this.status,
    required this.quantity,
    required this.discountPercent,
    required this.lineValue,
  });

  factory ReportLine.fromMap(Map<String, dynamic> m) => ReportLine(
        item: _str(m['item']),
        unit: _str(m['unit']),
        status: _str(m['status']),
        quantity: _int(m['quantity']),
        discountPercent: _int(m['discount_percent']),
        lineValue: _dbl(m['line_value']),
      );
}

/// Result of scheduling a pickup.
class PickupTicket {
  final String code, qrData;
  final DateTime? time;

  const PickupTicket({required this.code, required this.qrData, this.time});

  factory PickupTicket.fromMap(Map<String, dynamic> m) => PickupTicket(
        code: _str(m['pickup_code']),
        qrData: _str(m['qr_data']),
        time: _time(m['pickup_time']),
      );
}
