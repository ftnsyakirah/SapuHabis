import 'package:flutter/cupertino.dart' show CupertinoDatePicker, CupertinoDatePickerMode;
import 'package:flutter/material.dart';
import '../widgets/fc_common.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_colors.dart';
import 'pickup_store.dart';
import 'screen_pickup_tracking.dart';

// Same extra colours as screen_myrequest.dart.
const _card = Color(0xFFFFFDF8);
const _line = Color(0xFFE4DCCB);
const _mint = Color(0xFFE1ECD9);
const _thumb = Color(0xFFF1E7D2);

class ApprovedRequest {
  final int? foodRequestId;
  final int? supermarketId;
  final String name, meta;
  final int quantity;
  final String? image;
  final IconData icon;

  const ApprovedRequest(
    this.name,
    this.meta, {
    this.foodRequestId,
    this.supermarketId,
    this.quantity = 1,
    this.image,
    this.icon = Icons.fastfood,
  });
}

class _Picked {
  final DateTime date;
  final TimeOfDay? time;
  const _Picked(this.date, this.time);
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
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  int _tab = 0;
  int? _request; // selected approved request
  DateTime? _date;
  TimeOfDay? _time; // null = any time
  final _notes = TextEditingController();

  // Approved requests from Supabase
  List<ApprovedRequest> _approvedRequests = [];
  bool _isLoading = false;
  String? _error;
  bool _isSubmitting = false;

  // Pickups come from the shared store, so every screen sees the same data.
  List<PickupRecord> get _upcoming => PickupStore.instance.active;

  Future<List<Map<String, dynamic>>> _fetchApprovedRequests() async {
  final user = Supabase.instance.client.auth.currentUser;

  if (user == null) {
    return [];
  }

  final data = await Supabase.instance.client
      .from('food_requests')
      .select('id, supermarket_id, item_name, item_meta, quantity, image_url')
      .eq('status', 'approved')
      .eq('charity_auth_uid', user.id);

  return List<Map<String, dynamic>>.from(data);
}

Future<void> _loadApprovedRequests() async {
  setState(() {
    _isLoading = true;
    _error = null;
  });

  try {
    final data = await _fetchApprovedRequests();

    if (!mounted) return;

    setState(() {
      _approvedRequests = data.map((row) {
        return ApprovedRequest(
      (row['item_name'] ?? '').toString(),
        (row['item_meta'] ?? '').toString(),
        foodRequestId: (row['id'] as num).toInt(),
        supermarketId: (row['supermarket_id'] as num).toInt(),
        quantity: (row['quantity'] as num?)?.toInt() ?? 1,
        );
      }).toList();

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

  @override
  void initState() {
    super.initState();
    PickupStore.instance.addListener(_onStoreChanged);
    _loadApprovedRequests();
}

  @override
  void dispose() {
    PickupStore.instance.removeListener(_onStoreChanged);
    _notes.dispose();
    super.dispose();
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }

  BoxDecoration _box(double r, {Color? border}) => BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: border ?? _line, width: border != null ? 1.5 : 1));

  String _dateLabel(DateTime d) =>
      '${_days[d.weekday - 1]} ${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]} ${d.year}';

  String _timeLabel(TimeOfDay t) {
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.period == DayPeriod.am ? 'AM' : 'PM'}';
  }

  String get _whenLabel => _date == null
      ? 'Choose date and time'
      : '${_dateLabel(_date!)} · ${_time == null ? 'Any time' : _timeLabel(_time!)}';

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

  // ---------- Date & Time picker sheet ----------

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day);
    DateTime tempDate = _date ?? first;
    TimeOfDay tempTime = _time ?? const TimeOfDay(hour: 9, minute: 0);
    bool timeOn = _time != null;

    final result = await showModalBottomSheet<_Picked>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final isToday = tempDate == first;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                // Cancel | title | Apply
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  TextButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('Cancel',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textGrey)),
                  ),
                  const Text('Date & Time',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.dark)),
                  TextButton(
                    onPressed: () => Navigator.pop(
                        sheetContext, _Picked(tempDate, timeOn ? tempTime : null)),
                    child: const Text('Apply',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.green)),
                  ),
                ]),
                const SizedBox(height: 8),
                Container(
                  decoration: _box(16),
                  child: Column(children: [
                    // Date row + calendar
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                      child: Row(children: [
                        _iconBox(Icons.calendar_month, const Color(0xFFE5483C)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Date',
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.dark)),
                                Text(isToday ? 'Today' : _dateLabel(tempDate),
                                    style: const TextStyle(
                                        fontSize: 11, color: AppColors.green)),
                              ]),
                        ),
                      ]),
                    ),
                    Theme(
                      data: Theme.of(ctx).copyWith(
                        colorScheme: const ColorScheme.light(
                          primary: AppColors.green,
                          onPrimary: Colors.white,
                          onSurface: AppColors.dark,
                        ),
                      ),
                      child: CalendarDatePicker(
                        initialDate: tempDate,
                        firstDate: first,
                        lastDate: DateTime(now.year + 1, now.month, now.day),
                        onDateChanged: (d) => setSheet(() => tempDate = d),
                      ),
                    ),
                    const Divider(height: 1, color: _line),
                    // Time row
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        _iconBox(Icons.access_time_filled, const Color(0xFF2D7FF9)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Time',
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.dark)),
                                if (timeOn)
                                  Text(_timeLabel(tempTime),
                                      style: const TextStyle(
                                          fontSize: 11, color: AppColors.green)),
                              ]),
                        ),
                        Switch(
                          value: timeOn,
                          activeTrackColor: AppColors.green,
                          onChanged: (v) => setSheet(() => timeOn = v),
                        ),
                      ]),
                    ),
                    if (timeOn)
                      SizedBox(
                        height: 150,
                        child: CupertinoDatePicker(
                          mode: CupertinoDatePickerMode.time,
                          initialDateTime:
                              DateTime(2000, 1, 1, tempTime.hour, tempTime.minute),
                          onDateTimeChanged: (d) => setSheet(
                              () => tempTime = TimeOfDay(hour: d.hour, minute: d.minute)),
                        ),
                      ),
                  ]),
                ),
              ]),
            ),
          );
        },
      ),
    );

    if (result != null) {
      setState(() {
        _date = result.date;
        _time = result.time;
      });
    }
  }

  Widget _iconBox(IconData icon, Color color) => Container(
        width: 34,
        height: 34,
        decoration:
            BoxDecoration(color: color, borderRadius: BorderRadius.circular(9)),
        child: Icon(icon, size: 20, color: Colors.white),
      );

  Future<void> _savePickupToSupabase({
  required ApprovedRequest request,
  required DateTime pickupDateTime,
  required String pickupCode,
  required String qrData,
  }) async {
  final supabase = Supabase.instance.client;
  final user = supabase.auth.currentUser;

  if (user == null) {
    throw Exception('Please log in before scheduling pickup');
  }

  await supabase.from('pickup_schedules').insert({
    'food_request_id': request.foodRequestId,
    'supermarket_id': request.supermarketId,
    'charity_auth_uid': user.id,
    'food_bank_name': 'Johor Food Bank',
    'item_name': request.name,
    'item_meta': request.meta,
    'quantity': request.quantity,
    'pickup_time': pickupDateTime.toUtc().toIso8601String(),
    'status': 'scheduled',
    'pickup_code': pickupCode,
    'qr_data': qrData,
  });
}

  // ---------- confirm + QR ----------
  Future<void> _confirm() async {
  if (_isSubmitting) return;

  final user = Supabase.instance.client.auth.currentUser;

  if (user == null) {
    return _snack('Please log in before scheduling pickup');
  }

  if (_request == null ||
      _request! < 0 ||
      _request! >= _approvedRequests.length) {
    return _snack('Please choose an available request');
  }

  if (_date == null) {
    return _snack('Please choose a pickup date');
  }

  if (_time == null) {
    return _snack('Please choose a pickup time');
  }

  final r = _approvedRequests[_request!];

  if (r.foodRequestId == null || r.supermarketId == null) {
    return _snack('Invalid request or supermarket ID');
  }

  final pickupDateTime = DateTime(
    _date!.year,
    _date!.month,
    _date!.day,
    _time!.hour,
    _time!.minute,
  );

  if (!pickupDateTime.isAfter(DateTime.now())) {
    return _snack('Please choose a future pickup date and time');
  }

  final when = _whenLabel;

  // Generate pickup code and QR data
  final code = 'SH-${DateTime.now().microsecondsSinceEpoch}';
  final qrData = 'SAPUHABIS|$code|${r.name}|$when';

  setState(() {
    _isSubmitting = true;
  });

  try {
    // Save to Supabase first
    await _savePickupToSupabase(
      request: r,
      pickupDateTime: pickupDateTime,
      pickupCode: code,
      qrData: qrData,
    );

    if (!mounted) return;

    // Only save locally after Supabase succeeds
    final pickup = PickupStore.instance.add(
      itemName: r.name,
      itemMeta: r.meta,
      image: r.image,
      when: when,
      pickupCode: code,
      pickupQrData: qrData,
    );

    setState(() {
      _request = null;
      _date = null;
      _time = null;
      _notes.clear();
      _tab = 1;
    });

    _showQr(pickup, confirmed: true);
  } catch (e) {
    if (!mounted) return;

    debugPrint('Pickup save error: $e');
    _snack('Failed to save pickup. Please try again.');
  } finally {
    if (mounted) {
      setState(() {
        _isSubmitting = false;
      });
    }
  }
}

  void _showQr(PickupRecord p, {bool confirmed = false}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (confirmed)
              const Icon(Icons.check_circle, size: 36, color: AppColors.green),
            const SizedBox(height: 6),
            Text(confirmed ? 'Pickup Confirmed' : 'Pickup QR Code',
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.dark)),
            const SizedBox(height: 4),
            const Text('Show this QR code at the supermarket counter.',
                style: TextStyle(fontSize: 11, color: AppColors.textGrey)),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _line),
              ),
              child: QrImageView(
                data: p.qrData,
                version: QrVersions.auto,
                size: 190,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Text(p.code,
                style: const TextStyle(
                    fontSize: 16,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.dark)),
            const SizedBox(height: 4),
            Text('${p.itemName} · ${p.itemMeta}',
                style: const TextStyle(fontSize: 11, color: AppColors.textGrey)),
            Text(p.when,
                style: const TextStyle(fontSize: 11, color: AppColors.textGrey)),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _track(p);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: Colors.white,
                  shape:
                      RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Track Pickup',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(sheetContext),
              child: const Text('Done',
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: AppColors.textGrey)),
            ),
          ]),
        ),
      ),
    );
  }

  void _track(PickupRecord p) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PickupTrackingScreen(record: p)),
    );
  }

  // ---------- build ----------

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
                errorBuilder: (_, __, ___) => Icon(r.icon, color: AppColors.dark))
            : Icon(r.icon, color: AppColors.dark),
      );

  // ---------- tab 1: schedule ----------

  List<Widget> _scheduleTab() => [
        _sectionTitle('1. Choose item to collect'),
        if (_isLoading)
  const Center(
    child: CircularProgressIndicator(),
  )
else if (_error != null)
  Text(
    'Failed to load approved requests: $_error',
    style: const TextStyle(
      fontSize: 11,
      color: Color(0xFFB3402D),
    ),
  )
else if (_approvedRequests.isEmpty)
  const Text(
    'No approved requests yet.',
    style: TextStyle(
      fontSize: 11,
      color: AppColors.textGrey,
    ),
  )
else
  for (int i = 0; i < _approvedRequests.length; i++)
    _requestCard(i),
        const SizedBox(height: 14),
        _sectionTitle('2. Pickup date & time'),
        GestureDetector(
          onTap: _pickDateTime,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
            decoration: _box(14, border: _date != null ? AppColors.green : null),
            child: Row(children: [
              Expanded(
                child: Text(_whenLabel,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _date == null ? AppColors.textGrey : AppColors.dark)),
              ),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: _mint, borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.calendar_month, color: AppColors.green),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        _sectionTitle('3. Notes (optional)'),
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
            onPressed: _isSubmitting ? null : _confirm,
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
    final r = _approvedRequests[i];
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
    return [for (int i = 0; i < _upcoming.length; i++) _pickupCard(i)];
  }

  Widget _pickupCard(int i) {
    final p = _upcoming[i];
    return GestureDetector(
      onTap: () => _showQr(p), // tap the card to show its QR code again
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(8),
        decoration: _box(14),
        child: Row(children: [
          _thumbBox(ApprovedRequest(p.itemName, p.itemMeta, image: p.image)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.itemName,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.dark)),
              const SizedBox(height: 2),
              Text(p.when,
                  style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
              Text(p.itemMeta,
                  style: const TextStyle(fontSize: 9, color: AppColors.textGrey)),
              const SizedBox(height: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration:
                    BoxDecoration(color: _mint, borderRadius: BorderRadius.circular(6)),
                child: Text(p.stage.chip,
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
                PickupStore.instance.remove(p);
                _snack('Pickup cancelled');
              },
              child: const Text('Cancel',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB3402D))),
            ),
          ]),
        ]),
      ),
    );
  }
}
