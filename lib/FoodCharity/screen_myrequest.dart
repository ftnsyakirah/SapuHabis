import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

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
  const Donation(this.name, this.meta, this.date,
      {this.image, this.icon = Icons.fastfood});
}

class _CartEntry {
  final Donation donation;
  int qty;
  _CartEntry(this.donation, {this.qty = 1});
}

class _Record {
  final Donation donation;
  final int qty;
  final String date;
  final String status; // Pending / Approved / Completed / Rejected
  const _Record(this.donation, this.qty, this.date, this.status);
}

class MyRequestsScreen extends StatefulWidget {
  final String subtitle;
  final List<NeedItem> needs;
  final List<Donation> donations;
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
    this.donations = const [
  Donation(
    'Sliced Bread',
    '50 packs · Tesco Skudai',
    '12 Oct 2025',
    image: 'assets/images/Bread.jpg',
  ),
  Donation(
    'Fresh Milk',
    '30 bottles · Lotus\'s',
    '11 Oct 2025',
    image: 'assets/images/food.jpg',
  ),
  Donation(
    'Potato',
    '75 packs · AEON Tebrau',
    '14 Oct 2025',
    image: 'assets/images/POTATO.jpg',
  ),
  Donation(
    'Egg',
    '40 packs · Jaya Grocer',
    '13 Oct 2025',
    image: 'assets/images/eggs_gredC.jpg',
  ),
],
  });

  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
  int _tab = 0;
  final List<_CartEntry> _cart = [];

  // Sample history so the tab is not empty. Replace with your database later.
  final List<_Record> _history = [
  const _Record(
    Donation(
      'Request 1',
      'Potato · 2 lots',
      '',
      image: 'assets/images/POTATO.jpg',
    ),
    2,
    '08 Oct 2025',
    'Approved',
  ),

  const _Record(
    Donation(
      'Request 2',
      'Bread · 1 lot',
      '',
      image: 'assets/images/Bread.jpg',
    ),
    1,
    '05 Oct 2025',
    'Completed',
  ),

  const _Record(
    Donation(
      'Request 3',
      'Egg · 1 lot',
      '',
      image: 'assets/images/eggs_gredC.jpg',
    ),
    1,
    '01 Oct 2025',
    'Rejected',
  ),

  const _Record(
    Donation(
      'Request 4',
      'Milk · 3 lots',
      '',
      image: 'assets/images/food.jpg',
    ),
    3,
    '10 Oct 2025',
    'Pending',
  ),
];

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  BoxDecoration _box(double r) => BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: _line));

  bool _inCart(Donation d) => _cart.any((e) => e.donation.name == d.name);

  int get _cartCount => _cart.fold(0, (sum, e) => sum + e.qty);

  String _today() {
    final n = DateTime.now();
    return '${n.day.toString().padLeft(2, '0')} ${_months[n.month - 1]} ${n.year}';
  }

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

  void _submit() {
    if (_cart.isEmpty) return;
    final date = _today();
    setState(() {
      for (final e in _cart.reversed) {
        _history.insert(0, _Record(e.donation, e.qty, date, 'Pending'));
      }
      _cart.clear();
      _tab = 2;
    });
    _snack('Request submitted');
  }

  @override
  Widget build(BuildContext context) {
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
                if (i == 0) Navigator.of(context).maybePop(); // back to dashboard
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
        const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Matched Donations',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.dark)),
          Text('View All ›',
              style: TextStyle(
                  fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.green)),
        ]),
        const SizedBox(height: 8),
        for (final d in widget.donations) _donationCard(d),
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
      return [
        _emptyState(
          Icons.shopping_cart_outlined,
          'Your cart is empty',
          'Tap Request on an available item to add it here.',
          action: TextButton(
            onPressed: () => setState(() => _tab = 0),
            child: const Text('Browse items',
                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.green)),
          ),
        ),
      ];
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
      const SizedBox(height: 14),
      SizedBox(
        height: 46,
        child: ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.green,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('Submit Request',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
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
              _qtyButton(Icons.add, () => setState(() => e.qty++)),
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
    if (_history.isEmpty) {
      return [
        _emptyState(Icons.history, 'No requests yet',
            'Your submitted requests will appear here.'),
      ];
    }
    return [for (final r in _history) _historyCard(r)];
  }

  Widget _historyCard(_Record r) {
    final colors = switch (r.status) {
      'Pending' => (const Color(0xFFFBE3A6), const Color(0xFF8A5D00)),
      'Approved' => (_mint, AppColors.green),
      'Rejected' => (const Color(0xFFF8DCD5), const Color(0xFFB3402D)),
      _ => (const Color(0xFFDDE8F3), const Color(0xFF2D5A8A)), // Completed
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(8),
      decoration: _box(14),
      child: Row(children: [
        _thumbBox(r.donation),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.donation.name,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.dark)),
            const SizedBox(height: 2),
            Text(r.donation.meta,
                style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
            Text('Qty ${r.qty} · ${r.date}',
                style: const TextStyle(fontSize: 9, color: AppColors.textGrey)),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: colors.$1, borderRadius: BorderRadius.circular(8)),
          child: Text(r.status,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: colors.$2)),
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