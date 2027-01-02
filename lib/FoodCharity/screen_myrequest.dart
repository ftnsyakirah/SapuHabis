import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../screens/checkout_screen.dart';
import '../service/charity_cart_store.dart';
import '../service/charity_inventory_api.dart';
import '../service/catalog_api.dart';
import '../service/order_api.dart' show Order, OrderApiException, OrderService;
import '../service/order_store.dart';
import '../theme/app_colors.dart';
import '../widgets/fc_common.dart';
import 'request_repository.dart' show kApiBaseUrl;

// Colours that are not in AppColors yet.
const _card = Color(0xFFFFFDF8);
const _line = Color(0xFFE4DCCB);
const _mint = Color(0xFFE1ECD9);
const _thumb = Color(0xFFF1E7D2);

class NeedItem {
  final IconData icon;
  final String name, level; // High / Medium / Low
  const NeedItem(this.icon, this.name, this.level);
}

class Donation {
  final String name, meta, date;
  final String? image; // asset path, e.g. 'assets/images/bread.png'
  final IconData icon; // shown when image is null

  /// Set for items that come from the server catalog. Those can be paid for and
  /// are tracked as real orders. Items without it are demo items.
  final CatalogItem? catalogItem;

  const Donation(this.name, this.meta, this.date,
      {this.image, this.icon = Icons.fastfood, this.catalogItem});

  factory Donation.fromCatalog(CatalogItem i) => Donation(
        i.title,
        '${i.quantityLeft} left · ${i.business.name}',
        i.expiryLabel,
        catalogItem: i,
      );

  bool get isLive => catalogItem != null;

  /// Demo items and donations are free. Everything else must be paid first.
  bool get isFree {
    final c = catalogItem;
    return c == null || c.isDonation || c.price == 0;
  }

  double get unitPrice => isFree ? 0 : catalogItem!.price;

  /// The most that can be ordered at once (the server allows up to 10 per order).
  int get maxQty {
    final c = catalogItem;
    if (c == null) return 9999;
    return c.quantityLeft < 1 ? 1 : (c.quantityLeft > 10 ? 10 : c.quantityLeft);
  }

  String get priceLabel => isFree ? 'Free' : 'RM ${unitPrice.toStringAsFixed(2)}';
}

class _CartEntry {
  final Donation donation;
  int qty;
  _CartEntry(this.donation, {this.qty = 1});
}

class MyRequestsScreen extends StatefulWidget {
  final String subtitle;
  final List<NeedItem> needs;
  final bool showBottomNav;

  const MyRequestsScreen({
    super.key,
    this.subtitle = 'Food Bank · Johor Food Bank',
    this.showBottomNav = true,
    this.needs = const [
      NeedItem(Icons.local_drink_outlined, 'Milk', 'High'),
      NeedItem(Icons.eco_outlined, 'Vegetables', 'High'),
      NeedItem(Icons.bakery_dining_outlined, 'Bread', 'Medium'),
      NeedItem(Icons.inventory_2_outlined, 'Rice', 'Low'),
    ],
  });

  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
  int _tab = 0;
  final List<_CartEntry> _cart = [];
  bool _submitting = false;

  List<Map<String, dynamic>> _foodRequests = [];
  bool _loadingRequests = false;
  String? _requestError;

  // Real items from the shops, loaded from the server. Empty if it is unreachable.
  List<Donation> _live = [];
  List<CharityInventoryItem> _availableInventory = [];

  Future<void> _loadFoodRequests() async {
  final user = Supabase.instance.client.auth.currentUser;

  if (user == null) {
    setState(() {
      _foodRequests = [];
      _requestError = 'Please log in first.';
    });
    return;
  }

  setState(() {
    _loadingRequests = true;
    _requestError = null;
  });

  try {
    final data = await Supabase.instance.client
        .from('food_requests')
        .select('id, item_name, item_meta, quantity, status, created_at')
        .eq('charity_auth_uid', user.id)
        .order('created_at', ascending: false);

    if (!mounted) return;

    setState(() {
      _foodRequests = List<Map<String, dynamic>>.from(data);
    });
  } catch (e) {
    if (!mounted) return;

    setState(() {
      _requestError = e.toString();
    });
  } finally {
    if (mounted) {
      setState(() => _loadingRequests = false);
    }
  }
}

  @override
  void initState() {
    super.initState();
    _loadLive();
    _loadAvailableInventory();
    _loadFoodRequests();
  }

  Widget _foodRequestCard(Map<String, dynamic> request) {
  final status = (request['status'] ?? 'pending').toString();

  final (label, bg, fg) = switch (status) {
    'approved' => (
        'Approved',
        _mint,
        AppColors.green,
      ),
    'rejected' => (
        'Rejected',
        const Color(0xFFF8DCD5),
        const Color(0xFFB3402D),
      ),
    'completed' => (
        'Completed',
        const Color(0xFFDDE8F3),
        const Color(0xFF2D5A8A),
      ),
    _ => (
        'Pending',
        const Color(0xFFFBE3A6),
        const Color(0xFF8A5D00),
      ),
  };

  return Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: _box(14),
    child: Row(
      children: [
        const Icon(
          Icons.fastfood,
          color: AppColors.dark,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (request['item_name'] ?? '').toString(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dark,
                ),
              ),
              Text(
                'Qty: ${request['quantity'] ?? 0}',
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.textGrey,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ),
      ],
    ),
  );
}

  Future<void> _loadAvailableInventory() async {
  final api = CharityInventoryService();

  try {
    final items = await api.fetchInventory();

    if (!mounted) return;

    setState(() {
      _availableInventory = items
          .where((item) => item.canRequest)
          .toList();
    });

    debugPrint(
      'My Requests inventory loaded: ${_availableInventory.length} items',
    );
  } catch (e) {
    debugPrint('Error loading My Requests inventory: $e');
  } finally {
    api.dispose();
  }
}

  Future<void> _loadLive() async {
    final api = CatalogService(baseUrl: kApiBaseUrl);
    try {
      final page = await api.search(pageSize: 20);
      if (!mounted) return;
      setState(() => _live = [
            for (final i in page.items)
              if (!i.isSoldOut) Donation.fromCatalog(i),
          ]);
    } catch (_) {
      // Offline or server not running: the demo items still work.
    } finally {
      api.dispose();
    }
  }

  BoxDecoration _box(double r) => BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: _line));

  bool _inCart(Donation d) => _cart.any((e) => d.isLive
      ? e.donation.catalogItem?.id == d.catalogItem!.id
      : e.donation.name == d.name);

  int get _cartCount => _cart.fold(0, (sum, e) => sum + e.qty);

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.green,
      ));
  }

  void _addToCart(Donation d) {
    setState(() => _cart.add(_CartEntry(d)));
    _snack('${d.name} added to cart');
  }

  /// Total still to pay for the paid items in the cart.
  double get _cartTotal =>
      _cart.fold(0.0, (sum, e) => sum + e.donation.unitPrice * e.qty);

  Future<Order?> _reserveFree(Donation d, int qty) async {
    final service = OrderService(baseUrl: kApiBaseUrl);
    try {
      return await service.createOrder(listingId: d.catalogItem!.id, quantity: qty);
    } on OrderApiException catch (e) {
      if (mounted) _snack(e.message);
      return null;
    } finally {
      service.dispose();
    }
  }

  /// Free items are reserved straight away. Paid items go through checkout
  /// first. An order only reaches Orders and History (as Pending) after it is
  /// paid. The shop then confirms it, and it becomes Scheduled.
  Future<void> _submit() async {
    if (_cart.isEmpty || _submitting) return;
    setState(() => _submitting = true);
    var placed = 0;
    var stopped = false;

    for (final e in List<_CartEntry>.from(_cart)) {
      final d = e.donation;

      if (!d.isLive) {
        // Demo item: no shop behind it, so it is only recorded here.
        final meta = d.meta;
        OrderStore.instance.request(
          item: d.name,
          partner: meta.contains(' · ') ? meta.split(' · ').last : 'Partner store',
          qty: e.qty,
          sourceKey: '${d.name}|$meta',
        );
        if (mounted) setState(() => _cart.remove(e));
        placed++;
        continue;
      }

      final Order? order;
      if (d.isFree) {
        order = await _reserveFree(d, e.qty);
      } else {
        order = await Navigator.of(context).push<Order?>(
          MaterialPageRoute(
            builder: (_) => CheckoutScreen(
              item: d.catalogItem!,
              baseUrl: kApiBaseUrl,
              initialQuantity: e.qty,
            ),
          ),
        );
      }
      if (!mounted) return;

      if (order != null && order.isPaid) {
        OrderStore.instance.addPaidOrder(order);
        setState(() => _cart.remove(e));
        placed++;
      } else {
        stopped = true; // not paid: this item and the rest stay in the cart
        break;
      }
    }

    setState(() {
      _submitting = false;
      if (placed > 0 && !stopped) _tab = 2;
    });
    if (stopped) {
      _snack(placed > 0
          ? '$placed placed. The rest are still in your cart (not paid).'
          : 'Not paid, so nothing was requested. Your items are still in the cart.');
    } else if (placed > 0) {
      _snack('Request submitted. The shop will confirm it in Orders.');
    }
  }

 @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        OrderStore.instance,
        CharityCartStore.instance,
      ]),
      builder: (context, _) => _page(context),
    );
}

  Widget _page(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          children: [
            _header(),
            const SizedBox(height: 14),
            const Text('My Requests',
                style: TextStyle(
                    fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.dark)),
            const SizedBox(height: 12),
            _tabBar(),
            const SizedBox(height: 14),
            if (_tab == 0)
              ..._availableTab()
            else if (_tab == 1)
              ..._cartTab()
            else
              ..._historyTab(),
          ],
        ),
      ),
      bottomNavigationBar: widget.showBottomNav
          ? BottomNavigationBar(
              currentIndex: 0,
              type: BottomNavigationBarType.fixed,
              backgroundColor: _card,
              selectedItemColor: AppColors.dark,
              unselectedItemColor: AppColors.textGrey,
              selectedFontSize: 10,
              unselectedFontSize: 10,
              onTap: (i) {
                // Tell the main screen which tab to show, then go back to it.
                fcShellTab.value = i;
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              items: const [
                BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: 'Dashboard'),
                BottomNavigationBarItem(icon: Icon(Icons.assignment_outlined), label: 'Orders'),
                BottomNavigationBarItem(icon: Icon(Icons.shopping_cart_outlined), label: 'Inventory'),
                BottomNavigationBarItem(icon: Icon(Icons.favorite_border), label: 'Favourite'),
                BottomNavigationBarItem(icon: Icon(Icons.more_horiz), label: 'More'),
              ],
            )
          : null,
    );
  }

  // ---------- header and tabs ----------

  Widget _header() => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.of(context).maybePop(), // back to dashboard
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
      child: Image.asset(
        'assets/images/logo.jpg',
        fit: BoxFit.cover,
      ),
    ),
  ),
  const SizedBox(width: 6),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              const Text('SapuHabis!',
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.green)),
              Text(widget.subtitle,
                  style: const TextStyle(fontSize: 8, color: AppColors.textGrey)),
            ]),
          ]),
        ],
      );

  Widget _tabBar() {
    final labels = [
      'Available Item',
      _cart.isEmpty ? 'Cart' : 'Cart ($_cartCount)',
      'History',
    ];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: _mint, borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        for (int i = 0; i < labels.length; i++)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _tab = i),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _tab == i ? _card : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(labels[i],
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: _tab == i ? FontWeight.w700 : FontWeight.w500,
                        color: AppColors.dark)),
              ),
            ),
          ),
      ]),
    );
  }

  // ---------- tab 1: available items ----------

  List<Widget> _availableTab() => [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: _mint, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Our Current Needs',
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.dark)),
            const SizedBox(height: 10),
            Row(children: [
              for (int i = 0; i < widget.needs.length; i++) ...[
                Expanded(child: _needTile(widget.needs[i])),
                if (i < widget.needs.length - 1) const SizedBox(width: 6),
              ],
            ]),
          ]),
        ),
        const SizedBox(height: 18),
        ...[
          const Text('Live from the shops',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.dark)),
          const SizedBox(height: 2),
          const Text('Free items are reserved straight away. Paid items are paid first.',
              style: TextStyle(fontSize: 10, color: AppColors.textGrey)),
          const SizedBox(height: 8),
          if (_availableInventory.isEmpty)
          const Text(
            'No available food items at the moment.',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textGrey,
    ),
          ),

          for (final item in _availableInventory)
          ListTile(
            leading: const Icon(
              Icons.fastfood,
              color: AppColors.green,
            ),
          title: Text(item.foodName),
          subtitle: Text(
            '${item.businessName} · ${item.quantity} ${item.unit} available',
          ),
trailing: Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    Text(
      item.priceLabel,
      style: const TextStyle(
        fontWeight: FontWeight.bold,
        color: AppColors.green,
      ),
    ),
    const SizedBox(height: 4),
    SizedBox(
      height: 28,
      child: ElevatedButton(
        onPressed: () {
          try {
            CharityCartStore.instance.addItem(item, 1);

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${item.foodName} added to cart!',
                ),
              ),
            );

            setState(() => _tab = 1);
          } catch (e) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  e.toString().replaceFirst('Exception: ', ''),
                ),
              ),
            );
          }
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.green,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        child: const Text(
          'Request',
          style: TextStyle(fontSize: 10),
        ),
      ),
    ),
  ],
),
        ),
        ],
      ];

  Widget _needTile(NeedItem n) {
    final colors = switch (n.level) {
      'High' => (const Color(0xFFF8DCD5), const Color(0xFFB3402D)),
      'Medium' => (const Color(0xFFFBE3A6), const Color(0xFF8A5D00)),
      _ => (_mint, AppColors.dark),
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        Icon(n.icon, size: 26, color: AppColors.dark),
        const SizedBox(height: 8),
        Text(n.name,
            style: const TextStyle(
                fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.dark)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: colors.$1, borderRadius: BorderRadius.circular(6)),
          child: Text(n.level,
              style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: colors.$2)),
        ),
      ]),
    );
  }

  Widget _thumbBox(Donation d) => Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: _thumb,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: d.image != null
          ? Image.asset(
              d.image!,
              fit: BoxFit.cover,
            )
          : Icon(
              d.icon,
              size: 28,
              color: AppColors.dark,
            ),
    );

  Widget _donationCard(Donation d) {
    final added = _inCart(d);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(8),
      decoration: _box(14),
      child: Row(children: [
        _thumbBox(d),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.name,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.dark)),
            const SizedBox(height: 2),
            Text(d.meta,
                style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
            if (d.date.isNotEmpty)
              Text(d.date,
                  style: const TextStyle(fontSize: 9, color: AppColors.textGrey)),
            if (d.isLive)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(d.priceLabel,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: d.isFree ? AppColors.green : AppColors.dark)),
              ),
          ]),
        ),
        ElevatedButton(
          onPressed: added ? null : () => _addToCart(d),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.green,
            foregroundColor: Colors.white,
            disabledBackgroundColor: _mint,
            disabledForegroundColor: AppColors.dark,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: Text(added ? 'In cart' : 'Request',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }

  // ---------- tab 2: cart ----------

  List<Widget> _cartTab() {
    if (_cart.isEmpty) {
      final sharedCart = CharityCartStore.instance;

if (!sharedCart.isEmpty) {
  return [
    for (final entry in sharedCart.items)
      ListTile(
        leading: const Icon(
          Icons.fastfood,
          color: AppColors.green,
        ),
        title: Text(entry.item.foodName),
        subtitle: Text(
          '${entry.quantity} × ${entry.item.priceLabel}',
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: () {
            sharedCart.removeItem(entry.item.id);
          },
        ),
      ),

    const SizedBox(height: 16),

    Text(
      'Total: RM ${sharedCart.total.toStringAsFixed(2)}',
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: AppColors.dark,
      ),
    ),
  ];
}
    }
    return [
      for (int i = 0; i < _cart.length; i++) _cartCard(i),
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: _mint, borderRadius: BorderRadius.circular(14)),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Total requested',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.dark)),
          Text('${_cart.length} items · $_cartCount lots',
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.dark)),
        ]),
      ),
      if (_cartTotal > 0) ...[
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _box(14),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('To pay now',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.dark)),
            Text('RM ${_cartTotal.toStringAsFixed(2)}',
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.dark)),
          ]),
        ),
        const SizedBox(height: 6),
        const Text(
            'Each paid item is paid one at a time. Your request is only placed after payment.',
            style: TextStyle(fontSize: 10, color: AppColors.textGrey)),
      ],
      const SizedBox(height: 14),
      SizedBox(
        height: 46,
        child: ElevatedButton(
          onPressed: _submitting ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.green,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: _submitting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : Text(_cartTotal > 0 ? 'Pay & Submit Request' : 'Submit Request',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ),
      ),
    ];
  }

  Widget _cartCard(int index) {
    final e = _cart[index];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(8),
      decoration: _box(14),
      child: Row(children: [
        _thumbBox(e.donation),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.donation.name,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.dark)),
            const SizedBox(height: 2),
            Text(e.donation.meta,
                style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
            if (e.donation.isLive)
              Text(
                  e.donation.isFree
                      ? 'Free'
                      : '${e.donation.priceLabel} each · RM ${(e.donation.unitPrice * e.qty).toStringAsFixed(2)}',
                  style: const TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.dark)),
            const SizedBox(height: 6),
            Row(children: [
              _qtyButton(Icons.remove, () {
                if (e.qty > 1) setState(() => e.qty--);
              }),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text('${e.qty}',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.dark)),
              ),
              _qtyButton(Icons.add, () {
                if (e.qty < e.donation.maxQty) {
                  setState(() => e.qty++);
                } else {
                  _snack('That is the most you can order at once.');
                }
              }),
            ]),
          ]),
        ),
        IconButton(
          onPressed: () => setState(() => _cart.removeAt(index)),
          icon: const Icon(Icons.delete_outline, size: 20, color: Color(0xFFB3402D)),
          tooltip: 'Remove',
        ),
      ]),
    );
  }

  Widget _qtyButton(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
              color: _mint, borderRadius: BorderRadius.circular(6)),
          child: Icon(icon, size: 14, color: AppColors.dark),
        ),
      );

  // ---------- tab 3: history ----------

  List<Widget> _historyTab() {
  final orders = OrderStore.instance.orders;

  return [
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Food Requests',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.dark,
          ),
        ),
        IconButton(
          onPressed: _loadFoodRequests,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),

    if (_loadingRequests)
      const Center(child: CircularProgressIndicator())
    else if (_requestError != null)
      Text('Unable to load requests: $_requestError')
    else if (_foodRequests.isEmpty)
      const Text('No food requests yet.')
    else
      for (final request in _foodRequests)
        _foodRequestCard(request),

    const SizedBox(height: 16),

    const Text(
      'Orders',
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w800,
        color: AppColors.dark,
      ),
    ),

    if (orders.isEmpty)
      const Text('No orders yet.')
    else
      for (final order in orders)
        _historyCard(order),
  ];
}
  Widget _historyCard(OrderEntry o) {
    final (label, bg, fg) = switch (o.status) {
      OrderStatus.pending => ('Pending', const Color(0xFFFBE3A6), const Color(0xFF8A5D00)),
      OrderStatus.scheduled => ('Scheduled', _mint, AppColors.green),
      OrderStatus.completed => ('Completed', const Color(0xFFDDE8F3), const Color(0xFF2D5A8A)),
      OrderStatus.cancelled => ('Cancelled', const Color(0xFFF8DCD5), const Color(0xFFB3402D)),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: _box(14),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: _thumb, borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.fastfood, size: 20, color: AppColors.dark),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(o.item,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.dark)),
            const SizedBox(height: 2),
            Text(o.partner,
                style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
            Text('Qty ${o.qty} · ${o.id} · ${fcDate(o.pickup)}',
                style: const TextStyle(fontSize: 9, color: AppColors.textGrey)),
            if (o.waitingForShop)
              const Text('Paid · waiting for the shop to confirm',
                  style: TextStyle(fontSize: 9, color: AppColors.textGrey)),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
          child: Text(label,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg)),
        ),
      ]),
    );
  }

  // ---------- shared ----------

  Widget _emptyState(IconData icon, String title, String text, {Widget? action}) =>
      Padding(
        padding: const EdgeInsets.only(top: 50),
        child: Column(children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(color: _mint, shape: BoxShape.circle),
            child: Icon(icon, size: 30, color: AppColors.dark),
          ),
          const SizedBox(height: 14),
          Text(title,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.dark)),
          const SizedBox(height: 4),
          Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: AppColors.textGrey)),
          if (action != null) ...[const SizedBox(height: 8), action],
        ]),
      );
}
