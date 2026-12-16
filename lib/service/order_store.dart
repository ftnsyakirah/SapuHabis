import 'package:flutter/foundation.dart';

import 'order_api.dart' show Order, OrderApiException, OrderService;

/// One shared list of orders, read by both the Orders tab and the
/// History / Cart tabs of My Requests, so they always show the same thing.
///
/// This is kept in memory for now (it resets when the app restarts). When the
/// server has an endpoint that lists a charity's orders, load them into
/// [OrderStore.instance] instead of the sample data below.

enum OrderStatus { pending, scheduled, completed, cancelled }

class OrderEntry {
  final String id;
  final String item;
  final String partner;
  final int qty;
  final double amount;
  final DateTime pickup;
  final String? code;

  /// Identifies the donation this order came from, so the same one cannot be
  /// requested twice while it is still active.
  final String? sourceKey;

  /// Set when this order came from a paid checkout on the server.
  final String? apiId;

  OrderStatus status;

  /// Orders paid or reserved through the server cannot be cancelled in the app
  /// yet (that needs refunds), so only local requests can be cancelled here.
  bool get canCancel => apiId == null;

  /// Paid, and still waiting for the shop to confirm.
  bool get waitingForShop => apiId != null && status == OrderStatus.pending;

  OrderEntry({
    required this.id,
    required this.item,
    required this.partner,
    required this.qty,
    required this.amount,
    required this.pickup,
    required this.status,
    this.code,
    this.sourceKey,
    this.apiId,
  });
}

class OrderStore extends ChangeNotifier {
  OrderStore._();
  static final OrderStore instance = OrderStore._();

  int _counter = 1043;
  String _nextId() => 'SH-${_counter++}';

  // Sample orders (moved here from the Orders screen). Newest first.
  final List<OrderEntry> _orders = [
    OrderEntry(
      id: 'SH-1042',
      item: 'Sliced Bread',
      partner: 'Tesco Skudai',
      qty: 50,
      amount: 125,
      pickup: DateTime.now().add(const Duration(days: 1)),
      status: OrderStatus.scheduled,
      code: 'K7Q2',
    ),
    OrderEntry(
      id: 'SH-1041',
      item: 'Fresh Milk',
      partner: 'AEON Tebrau',
      qty: 30,
      amount: 0,
      pickup: DateTime.now().add(const Duration(days: 2)),
      status: OrderStatus.pending,
    ),
    OrderEntry(
      id: 'SH-1037',
      item: 'Potato',
      partner: "Lotus's",
      qty: 75,
      amount: 210,
      pickup: DateTime.now().subtract(const Duration(days: 3)),
      status: OrderStatus.completed,
      code: 'M3X9',
    ),
    OrderEntry(
      id: 'SH-1030',
      item: 'Egg',
      partner: 'Jaya Grocer',
      qty: 40,
      amount: 96,
      pickup: DateTime.now().subtract(const Duration(days: 6)),
      status: OrderStatus.cancelled,
    ),
  ];

  List<OrderEntry> get orders => List.unmodifiable(_orders);

  /// Orders still in progress: waiting for the shop, or waiting for pickup.
  List<OrderEntry> get active => _orders
      .where((o) =>
          o.status == OrderStatus.pending || o.status == OrderStatus.scheduled)
      .toList();

  /// Orders that are finished: collected or cancelled.
  List<OrderEntry> get history => _orders
      .where((o) =>
          o.status == OrderStatus.completed || o.status == OrderStatus.cancelled)
      .toList();

  bool hasActiveRequest(String sourceKey) => active.any((o) => o.sourceKey == sourceKey);

  /// A charity asks for a donation. It starts as pending.
  OrderEntry request({
    required String item,
    required String partner,
    required int qty,
    required String sourceKey,
  }) {
    final entry = OrderEntry(
      id: _nextId(),
      item: item,
      partner: partner,
      qty: qty,
      amount: 0,
      pickup: DateTime.now().add(const Duration(days: 2)),
      status: OrderStatus.pending,
      sourceKey: sourceKey,
    );
    _orders.insert(0, entry);
    notifyListeners();
    return entry;
  }

  void cancel(OrderEntry entry) {
    if (entry.status == OrderStatus.completed || !entry.canCancel) return;
    entry.status = OrderStatus.cancelled;
    notifyListeners();
  }

  /// Adds an order that was paid (or reserved free) through the server checkout.
  /// It starts as Pending. It becomes Scheduled once the shop confirms it
  /// (see [syncWithServer]).
  void addPaidOrder(Order order) {
    if (!order.isPaid) return;
    if (_orders.any((o) => o.apiId == order.id)) return;
    _orders.insert(
      0,
      OrderEntry(
        id: _nextId(),
        item: order.listing.title,
        partner: order.listing.businessName,
        qty: order.quantity,
        amount: order.amount,
        pickup: order.listing.pickupEnd ?? DateTime.now().add(const Duration(days: 1)),
        status: order.isAccepted ? OrderStatus.scheduled : OrderStatus.pending,
        code: order.pickupCode,
        apiId: order.id,
      ),
    );
    notifyListeners();
  }

  bool _syncing = false;

  /// Asks the server about every order that is still waiting for its shop.
  /// Pending orders the shop has confirmed become Scheduled. Safe to call often.
  Future<void> syncWithServer(String baseUrl) async {
    if (_syncing) return;
    final waiting = _orders.where((o) => o.waitingForShop).toList();
    if (waiting.isEmpty) return;
    _syncing = true;
    final service = OrderService(baseUrl: baseUrl);
    var changed = false;
    try {
      for (final o in waiting) {
        try {
          final latest = await service.getOrder(o.apiId!);
          if (latest.isPaid && latest.isAccepted) {
            o.status = OrderStatus.scheduled;
            changed = true;
          } else if (const ['cancelled', 'expired', 'failed', 'refunded']
              .contains(latest.status)) {
            o.status = OrderStatus.cancelled;
            changed = true;
          }
        } on OrderApiException {
          // Server unreachable: leave it as it is and try again next time.
        }
      }
    } finally {
      service.dispose();
      _syncing = false;
    }
    if (changed) notifyListeners();
  }
}
