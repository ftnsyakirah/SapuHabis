import 'package:flutter/material.dart';
import '../widgets/fc_common.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_colors.dart';
import 'screen_myrequest.dart';

// Same extra colours as screen_myrequest.dart.
const _card = Color(0xFFFFFDF8);
const _line = Color(0xFFE4DCCB);
const _mint = Color(0xFFE1ECD9);
const _thumb = Color(0xFFF1E7D2);

class Supermarket {
  final String name, area, hours;
  final double distanceKm;
  final List<String> items; // what they currently have to donate
  final String? image; // asset path, e.g. 'assets/images/tesco.jpg'
  const Supermarket(this.name, this.area, this.distanceKm, this.hours, this.items,
      {this.image});
}

class SupermarketScreen extends StatefulWidget {
  final String subtitle;
  final List<Supermarket> stores;
  final bool showBottomNav;

  const SupermarketScreen({
    super.key,
    this.subtitle = 'Food Bank · Johor Food Bank',
    this.showBottomNav = true,
    this.stores = const [
      Supermarket('Tesco Skudai', 'Skudai', 2.4, 'Open until 10 PM',
          ['Sliced Bread', 'Chicken Sandwich', 'Yogurt', 'Fresh Milk']),
      Supermarket('AEON Tebrau', 'Tebrau', 6.8, 'Open until 10 PM',
          ['Potato', 'Vegetables Box', 'Rice']),
      Supermarket('Lotus\'s', 'Johor Bahru', 4.1, 'Open until 11 PM',
          ['Fresh Milk', 'Bread', 'Canned Food']),
      Supermarket('Jaya Grocer', 'Mount Austin', 7.5, 'Open until 9 PM',
          ['Egg', 'Fruits']),
      Supermarket('Giant Tebrau', 'Tebrau', 6.2, 'Open until 10 PM',
          ['Rice', 'Cooking Oil']),
      Supermarket('Mydin', 'Taman Universiti', 3.3, 'Open until 12 AM',
          ['Canned Food', 'Noodles', 'Bread', 'Egg', 'Potato']),
    ],
  });

  @override
  State<SupermarketScreen> createState() => _SupermarketScreenState();
}

class _SupermarketScreenState extends State<SupermarketScreen> {
  static const _filters = ['All', 'Nearby', 'Most Items'];
  int _filter = 0;
  String _query = '';
  List<Supermarket> _stores = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
  super.initState();
  _loadSupermarkets();
  }

  Future<void> _loadSupermarkets() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await Supabase.instance.client
        .from('supermarkets')
        .select();

      final stores = response.map((row) {
        return Supermarket(
          (row['name'] ?? '').toString(),
          (row['address'] ?? '').toString(),
          0.0,
          (row['hours'] ?? 'Hours not available').toString(),
          const [],
        );
      }).toList();

    if (!mounted) return;

    setState(() {
      _stores = stores;
      _isLoading = false;
    });
  } catch (e) {
    if (!mounted) return;

    setState(() {
      _error = e.toString();
      _isLoading = false;
    });
  }
}


  BoxDecoration _box(double r) => BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: _line));

  List<Supermarket> get _visible {
    var list = _stores
        .where((s) => s.name.toLowerCase().contains(_query.toLowerCase()) ||
            s.area.toLowerCase().contains(_query.toLowerCase()))
        .toList();
    if (_filter == 1) {
      list = list.where((s) => s.distanceKm <= 5).toList();
      list.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    } else if (_filter == 2) {
      list.sort((a, b) => b.items.length.compareTo(a.items.length));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final stores = _visible;
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          children: [
            _header(),
            const SizedBox(height: 14),
            const Text('Supermarkets',
                style: TextStyle(
                    fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.dark)),
            const SizedBox(height: 4),
            const Text('Find partner stores with surplus food to donate.',
                style: TextStyle(fontSize: 11, color: AppColors.textGrey)),
            const SizedBox(height: 14),
            _searchBar(),
            const SizedBox(height: 12),
            _filterTabs(),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Partner Stores',
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.dark)),
              Text('${stores.length} found',
                  style: const TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.green)),
            ]),
            const SizedBox(height: 8),
            if (_isLoading)
  const Center(
    child: CircularProgressIndicator(),
  )
else if (_error != null)
  Column(
    children: [
      const Text('Failed to load supermarkets'),
      TextButton(
        onPressed: _loadSupermarkets,
        child: const Text('Retry'),
      ),
    ],
  )
else if (stores.isEmpty)
  const Padding(
    padding: EdgeInsets.only(top: 50),
    child: Center(
      child: Text(
        'No supermarket matches your search.',
        style: TextStyle(
          fontSize: 12,
          color: AppColors.textGrey,
        ),
      ),
    ),
  )
else
  for (final s in stores) _storeCard(s),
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

  // ---------- header (same as My Requests) ----------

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
              Text(widget.subtitle,
                  style: const TextStyle(fontSize: 8, color: AppColors.textGrey)),
            ]),
          ]),
        ],
      );

  // ---------- search and filter ----------

  Widget _searchBar() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: _box(12),
        child: Row(children: [
          const Icon(Icons.search, size: 18, color: AppColors.textGrey),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              style: const TextStyle(fontSize: 12, color: AppColors.dark),
              decoration: const InputDecoration(
                hintText: 'Search supermarket or area',
                hintStyle: TextStyle(fontSize: 12, color: AppColors.textGrey),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ]),
      );

  Widget _filterTabs() => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: _mint, borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          for (int i = 0; i < _filters.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _filter = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _filter == i ? _card : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(_filters[i],
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: _filter == i ? FontWeight.w700 : FontWeight.w500,
                          color: AppColors.dark)),
                ),
              ),
            ),
        ]),
      );

  // ---------- store card ----------

  Widget _thumbBox(Supermarket s) => Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(color: _thumb, borderRadius: BorderRadius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: s.image != null
            ? Image.asset(s.image!, fit: BoxFit.cover)
            : const Icon(Icons.storefront_outlined, size: 28, color: AppColors.dark),
      );

  Widget _storeCard(Supermarket s) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(8),
        decoration: _box(14),
        child: Row(children: [
          _thumbBox(s),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.dark)),
              const SizedBox(height: 2),
              Text('${s.area} · ${s.distanceKm} km',
                  style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
              Text(s.hours,
                  style: const TextStyle(fontSize: 9, color: AppColors.textGrey)),
              const SizedBox(height: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration:
                    BoxDecoration(color: _mint, borderRadius: BorderRadius.circular(6)),
                child: Text('${s.items.length} items available',
                    style: const TextStyle(
                        fontSize: 8, fontWeight: FontWeight.w700, color: AppColors.dark)),
              ),
            ]),
          ),
          ElevatedButton(
            onPressed: () => _showStore(s),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('View',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        ]),
      );

  // ---------- details sheet ----------

  void _showStore(Supermarket s) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              _thumbBox(s),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.name,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.dark)),
                  Text('${s.area} · ${s.distanceKm} km · ${s.hours}',
                      style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
                ]),
              ),
            ]),
            const SizedBox(height: 18),
            const Text('Available items',
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.dark)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final item in s.items)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: _box(10),
                  child: Text(item,
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.dark)),
                ),
            ]),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MyRequestsScreen()),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: Colors.white,
                  shape:
                      RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Request items',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
