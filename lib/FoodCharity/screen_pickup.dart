import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'screen_pickup_tracking.dart';

// Same extra colours as screen_myrequest.dart.
const _card = Color(0xFFFFFDF8);
const _line = Color(0xFFE4DCCB);
const _mint = Color(0xFFE1ECD9);
const _thumb = Color(0xFFF1E7D2);

class ApprovedRequest {
  final String name, meta;
  final String? image; // asset path
  final IconData icon;
  const ApprovedRequest(this.name, this.meta, {this.image, this.icon = Icons.fastfood});
}

class _Pickup {
  final ApprovedRequest request;
  final String when, method;
  const _Pickup(this.request, this.when, this.method);
}

class SchedulePickupScreen extends StatefulWidget {
  final String subtitle;
  final List<ApprovedRequest> approved;
  final bool showBottomNav;

  const SchedulePickupScreen({
    super.key,
    this.subtitle = 'Food Bank · Johor Food Bank',
    this.showBottomNav = true,
    this.approved = const [
      ApprovedRequest('Potato', '75 packs · AEON Tebrau', image: 'assets/images/POTATO.jpg'),
      ApprovedRequest('Sliced Bread', '50 packs · Tesco Skudai', image: 'assets/images/Bread.jpg'),
      ApprovedRequest('Egg', '40 packs · Jaya Grocer', image: 'assets/images/eggs_gredC.jpg'),
    ],
  });

  @override
  State<SchedulePickupScreen> createState() => _SchedulePickupScreenState();
}

class _SchedulePickupScreenState extends State<SchedulePickupScreen> {
  static const _tabs = ['Schedule', 'Upcoming'];
  static const _slots = ['9:00 AM', '11:00 AM', '1:00 PM', '3:00 PM', '5:00 PM'];
  static const _methods = ['Self pickup', 'Volunteer driver'];
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  int _tab = 0;
  int? _request; // selected approved request
  int _day = 0;
  int? _slot;
  int _method = 0;
  final _notes = TextEditingController();
  final List<_Pickup> _upcoming = [];

  late final List<DateTime> _dates = List.generate(
      7, (i) => DateTime.now().add(Duration(days: i + 1))); // from tomorrow

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  BoxDecoration _box(double r, {Color? border}) => BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: border ?? _line, width: border != null ? 1.5 : 1));

  String _label(DateTime d) =>
      '${_days[d.weekday - 1]} ${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]}';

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

  void _confirm() {
    if (_request == null) return _snack('Please choose an item to collect');
    if (_slot == null) return _snack('Please choose a pickup time');
    setState(() {
      _upcoming.insert(
        0,
        _Pickup(widget.approved[_request!],
            '${_label(_dates[_day])} · ${_slots[_slot!]}', _methods[_method]),
      );
      _request = null;
      _slot = null;
      _day = 0;
      _method = 0;
      _notes.clear();
      _tab = 1;
    });
    _snack('Pickup scheduled');
    _track(_upcoming.first); // open the tracking page
  }

  void _track(_Pickup p) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PickupTrackingScreen(
          order: PickupOrder(
            itemName: p.request.name,
            itemMeta: p.request.meta,
            image: p.request.image,
            when: p.when,
            method: p.method,
          ),
        ),
      ),
    );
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
            const Text('Schedule Pickup',
                style: TextStyle(
                    fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.dark)),
            const SizedBox(height: 4),
            const Text('Choose when to collect your approved donations.',
                style: TextStyle(fontSize: 11, color: AppColors.textGrey)),
            const SizedBox(height: 12),
            _tabBar(),
            const SizedBox(height: 14),
            if (_tab == 0) ..._scheduleTab() else ..._upcomingTab(),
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

  // ---------- header and tabs (same as My Requests) ----------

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

  Widget _tabBar() {
    final labels = [
      _tabs[0],
      _upcoming.isEmpty ? _tabs[1] : '${_tabs[1]} (${_upcoming.length})',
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

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(t,
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.dark)),
      );

  Widget _thumbBox(ApprovedRequest r) => Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(color: _thumb, borderRadius: BorderRadius.circular(10)),
        clipBehavior: Clip.antiAlias,
        child: r.image != null
            ? Image.asset(r.image!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    Icon(r.icon, color: AppColors.dark))
            : Icon(r.icon, color: AppColors.dark),
      );

  // ---------- tab 1: schedule ----------

  List<Widget> _scheduleTab() => [
        _sectionTitle('1. Choose item to collect'),
        if (widget.approved.isEmpty)
          const Text('No approved requests yet.',
              style: TextStyle(fontSize: 11, color: AppColors.textGrey)),
        for (int i = 0; i < widget.approved.length; i++) _requestCard(i),
        const SizedBox(height: 14),
        _sectionTitle('2. Pickup date'),
        SizedBox(
          height: 62,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _dates.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => _dateChip(i),
          ),
        ),
        const SizedBox(height: 14),
        _sectionTitle('3. Pickup time'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (int i = 0; i < _slots.length; i++)
            _choiceChip(_slots[i], _slot == i, () => setState(() => _slot = i)),
        ]),
        const SizedBox(height: 14),
        _sectionTitle('4. How will you collect?'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (int i = 0; i < _methods.length; i++)
            _choiceChip(_methods[i], _method == i, () => setState(() => _method = i)),
        ]),
        const SizedBox(height: 14),
        _sectionTitle('Notes (optional)'),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: _box(12),
          child: TextField(
            controller: _notes,
            maxLines: 2,
            style: const TextStyle(fontSize: 12, color: AppColors.dark),
            decoration: const InputDecoration(
              hintText: 'e.g. Please call when you arrive',
              hintStyle: TextStyle(fontSize: 12, color: AppColors.textGrey),
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 46,
          child: ElevatedButton(
            onPressed: _confirm,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.green,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Confirm Pickup',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ),
      ];

  Widget _requestCard(int i) {
    final r = widget.approved[i];
    final selected = _request == i;
    return GestureDetector(
      onTap: () => setState(() => _request = i),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(8),
        decoration: _box(14, border: selected ? AppColors.green : null),
        child: Row(children: [
          _thumbBox(r),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.name,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.dark)),
              const SizedBox(height: 2),
              Text(r.meta,
                  style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
            ]),
          ),
          Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 22, color: selected ? AppColors.green : AppColors.textGrey),
        ]),
      ),
    );
  }

  Widget _dateChip(int i) {
    final d = _dates[i];
    final selected = _day == i;
    return GestureDetector(
      onTap: () => setState(() => _day = i),
      child: Container(
        width: 54,
        decoration: BoxDecoration(
          color: selected ? AppColors.green : _card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? AppColors.green : _line),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(_days[d.weekday - 1],
              style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : AppColors.textGrey)),
          const SizedBox(height: 2),
          Text('${d.day}',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : AppColors.dark)),
          Text(_months[d.month - 1],
              style: TextStyle(
                  fontSize: 8, color: selected ? Colors.white : AppColors.textGrey)),
        ]),
      ),
    );
  }

  Widget _choiceChip(String label, bool selected, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.green : _card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: selected ? AppColors.green : _line),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppColors.dark)),
        ),
      );

  // ---------- tab 2: upcoming ----------

  List<Widget> _upcomingTab() {
    if (_upcoming.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 50),
          child: Column(children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: _mint, shape: BoxShape.circle),
              child: const Icon(Icons.local_shipping_outlined,
                  size: 30, color: AppColors.dark),
            ),
            const SizedBox(height: 14),
            const Text('No pickups scheduled',
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.dark)),
            const SizedBox(height: 4),
            const Text('Schedule a pickup and it will appear here.',
                style: TextStyle(fontSize: 11, color: AppColors.textGrey)),
            TextButton(
              onPressed: () => setState(() => _tab = 0),
              child: const Text('Schedule now',
                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.green)),
            ),
          ]),
        ),
      ];
    }
    return [
      for (int i = 0; i < _upcoming.length; i++) _pickupCard(i),
    ];
  }

  Widget _pickupCard(int i) {
    final p = _upcoming[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(8),
      decoration: _box(14),
      child: Row(children: [
        _thumbBox(p.request),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.request.name,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.dark)),
            const SizedBox(height: 2),
            Text(p.when,
                style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
            Text(p.request.meta,
                style: const TextStyle(fontSize: 9, color: AppColors.textGrey)),
            const SizedBox(height: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration:
                  BoxDecoration(color: _mint, borderRadius: BorderRadius.circular(6)),
              child: Text(p.method,
                  style: const TextStyle(
                      fontSize: 8, fontWeight: FontWeight.w700, color: AppColors.dark)),
            ),
          ]),
        ),
        Column(mainAxisSize: MainAxisSize.min, children: [
          ElevatedButton(
            onPressed: () => _track(p),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Track',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () {
              setState(() => _upcoming.removeAt(i));
              _snack('Pickup cancelled');
            },
            child: const Text('Cancel',
                style: TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFB3402D))),
          ),
        ]),
      ]),
    );
  }
}