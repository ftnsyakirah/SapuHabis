import 'dart:async';

import 'package:flutter/material.dart';
import '../service/catalog_api.dart';
import '../service/charity_inventory_api.dart';
import 'request_repository.dart' show kApiBaseUrl;
import '../theme/app_colors.dart';
import 'screen_myrequest.dart';
import 'screen_supermarket.dart';
import 'screen_pickup.dart';
import 'screen_pickup_tracking.dart';
import 'pickup_store.dart';
import '../screens/organisation_home_screen.dart';
import 'request_repository.dart' show kApiBaseUrl;
import '../widgets/impact_summary_widgets.dart';

// Put this file in e.g. lib/screens/foodcharity_dashboard.dart
// Use it from your existing app:
//   Navigator.push(context, MaterialPageRoute(builder: (_) => const FoodCharityDashboard()));
// or set it as a route / home page.

const _fcGreen =AppColors.green;
const _fcGreenDark = AppColors.dark;
const _fcCream = Color(0xFFFDF6E9);
const _fcCard = Color(0xFFFFFDF8);
const _fcLine = Color(0xFFE4DCCB);
const _fcMint = Color(0xFFE1ECD9);
const _fcMuted = AppColors.textGrey;

class FoodCharityDashboard extends StatefulWidget {
  final String subtitle;
  final String totalItems;
  final String totalPayment;
  final bool showBottomNav; // set false if your app already has a nav bar

  const FoodCharityDashboard({
    super.key,
    this.subtitle = 'Business · Tesco Skudai',
    this.totalItems = '120',
    this.totalPayment = 'RM 980',
    this.showBottomNav = true,
  });

  @override
  State<FoodCharityDashboard> createState() => _FoodCharityDashboardState();
}

class _FoodCharityDashboardState extends State<FoodCharityDashboard> {
  // The same shop listings as "Live from the shops", soonest expiry first.
 List<CharityInventoryItem> _items = [];
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _load();
    _refresh = Timer.periodic(const Duration(seconds: 30), (_) => _load());
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

Future<void> _load() async {
  final api = CharityInventoryService();

  try {
    final items = await api.fetchInventory();

    if (!mounted) return;

    final today = DateUtils.dateOnly(DateTime.now());
    final limit = today.add(const Duration(days: 3));

    final nearExpiryItems = items.where((item) {
      final expiry = DateUtils.dateOnly(item.expiryDate);

      return item.quantity > 0 &&
      !expiry.isBefore(today) &&
      !expiry.isAfter(limit);
    }).toList();
    nearExpiryItems.sort(
      (a, b) => a.expiryDate.compareTo(b.expiryDate),
    );

    setState(() {
      _items = nearExpiryItems.take(4).toList();
    });

  } catch (e) {
    debugPrint('Dashboard inventory error: $e');
  } finally {
    api.dispose();
  }
}

  void _openRequests() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const MyRequestsScreen()),
      );

  BoxDecoration _box(double r) => BoxDecoration(
      color: _fcCard,
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: _fcLine));

  Widget _title(String t, {String? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(t,
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800, color: _fcGreenDark)),
          if (trailing != null)
            InkWell(
              onTap: _openRequests,
              child: Text(trailing,
                  style: const TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w600, color: _fcGreen)),
            ),
        ]),
      );

  
  String _monthLabel() {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  final now = DateTime.now();
  return '${months[now.month - 1]} ${now.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _fcCream,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
          children: [
            // Header
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                    color: _fcCard,
                    shape: BoxShape.circle,
                    border: Border.all(color: _fcLine)),
                child: const Icon(Icons.notifications_none,
                    size: 18, color: _fcGreenDark),
              ),
              Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _fcLine),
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
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: _fcGreen)),
                  Text(widget.subtitle,
                      style: const TextStyle(fontSize: 8, color: _fcMuted)),
                ]),
              ]),
            ]),
            const SizedBox(height: 18),

            

            // Title
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Dashboard',
                  style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: _fcGreenDark)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: _box(10),
                child: Text('${_monthLabel()} 📅',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _fcGreenDark)),
                ),
            ]),
            const SizedBox(height: 4),
            const Text('Manage your surplus inventory and make a bigger impact.',
                style: TextStyle(fontSize: 11, color: _fcMuted)),
            const SizedBox(height: 14),

            // Search bar. Tapping it opens the catalog (search, filters, buy).
            GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => OrganisationHomeScreen(baseUrl: kApiBaseUrl)),
              ),
              child: Container(
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: _box(14),
                child: const Row(children: [
                  Icon(Icons.search, size: 20, color: _fcMuted),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text('Search surplus food',
                        style: TextStyle(fontSize: 12, color: _fcMuted)),
                  ),
                  Icon(Icons.tune_rounded, size: 20, color: _fcGreenDark),
                ]),
              ),
            ),
            const SizedBox(height: 14),

            // Stats
            Row(children: [
              Expanded(child: _stat(widget.totalItems, 'Total Items')),
              const SizedBox(width: 10),
              Expanded(child: _stat(widget.totalPayment, 'Total Payment')),
            ]),
            const SizedBox(height: 18),
            _title('Impact Summary'),
            ImpactSummaryWidgets(baseUrl: kApiBaseUrl),

            // Inventory
            _title('Near-Expiry Inventory', trailing: 'View All ›'),
            Container(
              decoration: _box(14),
              child: Column(children: [
                if (_items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('No items to show. Check that the server is running.',
                        style: TextStyle(fontSize: 11, color: _fcMuted)),
                  ),
                for (int i = 0; i < _items.length; i++) ...[
                  _row(_items[i]),
                  if (i < _items.length - 1)
                    const Divider(height: 1, color: _fcLine),
                ],
              ]),
            ),
            const SizedBox(height: 18),

            // AI recommendation
            _title('AI Recommendations'),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: _fcMint, borderRadius: BorderRadius.circular(12)),
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Discount Bread by 50%',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _fcGreenDark)),
                      SizedBox(height: 2),
                      Text('High demand, expires in 2 days.',
                          style: TextStyle(fontSize: 10, color: _fcMuted)),
                    ]),
                    Icon(Icons.north_east, size: 16, color: _fcGreen),
                  ]),
            ),
            const SizedBox(height: 18),

            // Active pickup
            // Active pickup (live, from the shared store)
ListenableBuilder(
  listenable: PickupStore.instance,
  builder: (context, _) {
    final active = PickupStore.instance.active;
    if (active.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('Active Pickup'),
      for (final p in active)
        GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => PickupTrackingScreen(record: p)),
          ),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: p.stage == PickupStage.ready
                ? BoxDecoration(
                    color: _fcMint,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.green, width: 1.5),
                  )
                : _box(14),
            child: Row(children: [
              Icon(
                p.stage == PickupStage.ready
                    ? Icons.notifications_active
                    : Icons.local_shipping_outlined,
                color: AppColors.green,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.stage.headline,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.dark)),
                  const SizedBox(height: 2),
                  Text('${p.itemName} · ${p.store}',
                      style: const TextStyle(
                          fontSize: 10, color: AppColors.textGrey)),
                ]),
              ),
              const Icon(Icons.chevron_right, size: 18, color: AppColors.textGrey),
            ]),
          ),
        ),
      const SizedBox(height: 10),
    ]);
  },
),
            
            // Quick actions
            Row(
              children: [
              Expanded(
                child: _action(
                  Icons.add,
                  'Add Request',
                  primary: true,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const MyRequestsScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),

              Expanded(
                child: _action(
                  Icons.storefront_outlined,
                  'View Supermarket',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SupermarketScreen(),
                    ),
                 ),
      ),
    ),
    const SizedBox(width: 10),

    Expanded(
      child: _action(
        Icons.local_shipping_outlined,
        'Schedule Pickup',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const SchedulePickupScreen(),
          ),
        ),
      ),
    ),
  ],
),
            
          ],
        ),
      ),

      bottomNavigationBar: widget.showBottomNav
          ? BottomNavigationBar(
              currentIndex: 0,
              type: BottomNavigationBarType.fixed,
              backgroundColor: _fcCard,
              selectedItemColor: _fcGreenDark,
              unselectedItemColor: _fcMuted,
              selectedFontSize: 10,
              unselectedFontSize: 10,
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

  Widget _stat(String value, String label) => Container(
        padding: const EdgeInsets.all(12),
        decoration: _box(14),
        child: Row(children: [
          ClipRRect(
  borderRadius: BorderRadius.circular(8),
  child: Image.asset(
    label == 'Total Items'
        ? 'assets/images/total_item.png'
        : 'assets/images/total_payment.png',
    width: 35,
    height: 35,
    fit: BoxFit.cover,
  ),
),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.dark)),
            Text(label,
                style: const TextStyle(fontSize: 10, color: _fcMuted)),
          ]),
        ]),
      );

  Widget _row(CharityInventoryItem item) {
  final today = DateUtils.dateOnly(DateTime.now());
  final expiry = DateUtils.dateOnly(item.expiryDate);
  final daysLeft = expiry.difference(today).inDays;

  final high = daysLeft <= 1;

  return InkWell(
    onTap: _openRequests,
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 9,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFF1E7D2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      item.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          const Icon(
                            Icons.fastfood,
                            size: 20,
                            color: _fcGreenDark,
                          ),
                    ),
                  )
                : const Icon(
                    Icons.fastfood,
                    size: 20,
                    color: _fcGreenDark,
                  ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.foodName,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${item.quantity} ${item.unit} left · '
                  '${item.businessName} · ${item.priceLabel}',
                  style: const TextStyle(
                    fontSize: 9,
                    color: _fcMuted,
                  ),
                ),
              ],
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: high
                      ? const Color(0xFFF8DCD5)
                      : const Color(0xFFFBE3A6),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  high ? 'High Risk' : 'Medium',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: high
                        ? const Color(0xFFB3402D)
                        : const Color(0xFF8A5D00),
                  ),
                ),
              ),

              const SizedBox(height: 2),

              Text(
                item.expiryLabel,
                style: const TextStyle(
                  fontSize: 9,
                  color: _fcMuted,
                ),
              ),
            ],
          ),

          const Icon(
            Icons.chevron_right,
            size: 16,
            color: _fcMuted,
          ),
        ],
      ),
    ),
  );
}

  Widget _action(IconData icon, String label,
        {bool primary = false, VoidCallback? onTap}) =>
    GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: primary ? _fcGreen : _fcCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: primary ? _fcGreen : _fcLine),
        ),
        child: Column(children: [
          Icon(icon, size: 22, color: primary ? Colors.white : _fcGreenDark),
          const SizedBox(height: 8),
          Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: primary ? Colors.white : _fcGreenDark)),
        ]),
      ),
    );
}
