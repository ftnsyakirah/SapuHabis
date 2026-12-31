import 'package:flutter/material.dart';

import '../service/order_api.dart' show PaymentMethod;
import '../service/profile_api.dart';
import '../service/profile_store.dart';
import '../theme/app_colors.dart';
import '../widgets/fc_common.dart';

/// Charity profile: who you are, where you collect from, how you pay and what you hear about.
/// Saved to the shared database so shops can see who is coming to collect.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static final _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _phoneRe = RegExp(r'^[+0-9 ()-]{7,20}$');

  final _store = ProfileStore.instance;
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _contact;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _address;
  late final TextEditingController _billingName;
  late final TextEditingController _billingEmail;
  late double _distance;
  late String _payment;
  late bool _notifyItems;
  late bool _notifyOrders;

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = _store.profile;
    _name = TextEditingController(text: p?.name ?? '');
    _contact = TextEditingController(text: p?.contactPerson ?? '');
    _phone = TextEditingController(text: p?.phone ?? '');
    _email = TextEditingController(text: p?.email ?? '');
    _address = TextEditingController(text: p?.address ?? '');
    _billingName = TextEditingController(text: p?.billingName ?? '');
    _billingEmail = TextEditingController(text: p?.billingEmail ?? '');
    _distance = (p?.maxDistanceKm ?? 15).clamp(1, 50).toDouble();
    _payment = p?.preferredPayment ?? 'any';
    _notifyItems = p?.notifyNewItems ?? true;
    _notifyOrders = p?.notifyOrderUpdates ?? true;
  }

  @override
  void dispose() {
    for (final c in [_name, _contact, _phone, _email, _address, _billingName, _billingEmail]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v, String label) =>
      (v == null || v.trim().length < 2) ? 'Enter $label' : null;
  String? _optionalEmail(String? v) =>
      (v == null || v.trim().isEmpty || _emailRe.hasMatch(v.trim())) ? null : 'Enter a valid email';
  String? _optionalPhone(String? v) =>
      (v == null || v.trim().isEmpty || _phoneRe.hasMatch(v.trim())) ? null : 'Enter a valid phone number';

  /// Empty text boxes are sent as null so they clear the saved value.
  String? _v(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await _store.save({
        'name': _name.text.trim(),
        'contact_person': _v(_contact),
        'phone': _v(_phone),
        'email': _v(_email),
        'address': _v(_address),
        'max_distance_km': _distance.round(),
        'preferred_payment': _payment,
        'billing_name': _v(_billingName),
        'billing_email': _v(_billingEmail),
        'notify_new_items': _notifyItems,
        'notify_order_updates': _notifyOrders,
      });
      if (!mounted) return;
      final located = saved.hasLocation;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(located ? 'Profile saved. Nearby shops are now sorted by distance.' : 'Profile saved.'),
      ));
      Navigator.of(context).maybePop();
    } on ProfileApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.details.isNotEmpty ? e.details.join('\n') : e.message;
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Something went wrong. Please try again.';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _store.profile;
    return Scaffold(
      backgroundColor: fcCream,
      appBar: AppBar(
        backgroundColor: fcCream,
        elevation: 0,
        foregroundColor: AppColors.dark,
        title: Text(p == null ? 'Set up profile' : 'Profile',
            style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              _section('Charity details', Icons.volunteer_activism_rounded, [
                _field(_name, 'Charity / organisation name *', validator: (v) => _required(v, 'your charity name')),
                _field(_contact, 'Contact person'),
                _field(_phone, 'Phone', keyboard: TextInputType.phone, validator: _optionalPhone),
                _field(_email, 'Email', keyboard: TextInputType.emailAddress, validator: _optionalEmail),
              ]),
              _section('Pickup location', Icons.place_rounded, [
                const Text(
                  'Food is collected from the shop, so we use your address to show how far each shop is. '
                  'Shops also see it when you reserve.',
                  style: TextStyle(fontSize: 12, color: AppColors.textGrey, height: 1.4),
                ),
                const SizedBox(height: 10),
                _field(_address, 'Address (street, town, postcode)', lines: 3),
                _locationStatus(p),
                const SizedBox(height: 6),
                Text('How far can you travel? ${_distance.round()} km',
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.dark)),
                Slider(
                  value: _distance,
                  min: 1,
                  max: 50,
                  divisions: 49,
                  label: '${_distance.round()} km',
                  activeColor: AppColors.green,
                  onChanged: (v) => setState(() => _distance = v),
                ),
                const Text('Inventory will only list shops within this distance.',
                    style: TextStyle(fontSize: 11, color: AppColors.textGrey)),
              ]),
              _section('Payment preferences', Icons.payments_rounded, [
                const Text('Preferred way to pay',
                    style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.dark)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final m in PaymentMethod.values)
                    ChoiceChip(
                      label: Text(m == PaymentMethod.any ? 'Ask me each time' : m.label),
                      selected: _payment == m.apiValue,
                      selectedColor: AppColors.lime,
                      onSelected: (_) => setState(() => _payment = m.apiValue),
                    ),
                ]),
                const SizedBox(height: 14),
                _field(_billingName, 'Name on receipts'),
                _field(_billingEmail, 'Receipt email', keyboard: TextInputType.emailAddress, validator: _optionalEmail),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.softGreen, borderRadius: BorderRadius.circular(10)),
                  child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.lock_rounded, size: 16, color: AppColors.green),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Card and bank details are typed on the secure payment page when you pay. '
                        'SapuHabis never stores them.',
                        style: TextStyle(fontSize: 11, color: AppColors.dark, height: 1.4),
                      ),
                    ),
                  ]),
                ),
              ]),
              _section('Notifications', Icons.notifications_rounded, [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: AppColors.green,
                  title: const Text('New food near me'),
                  value: _notifyItems,
                  onChanged: (v) => setState(() => _notifyItems = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: AppColors.green,
                  title: const Text('Order updates'),
                  subtitle: const Text('When a shop confirms your order'),
                  value: _notifyOrders,
                  onChanged: (v) => setState(() => _notifyOrders = v),
                ),
                const Text('Your choices are saved. Push alerts will switch on in a later update.',
                    style: TextStyle(fontSize: 11, color: AppColors.textGrey)),
              ]),
              if (_error != null)
                Container(
                  margin: const EdgeInsets.only(top: 4, bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFCE8E6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(_error!, style: const TextStyle(color: Color(0xFFB3261E), fontSize: 13)),
                ),
              SizedBox(
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.green,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(p == null ? 'Create profile' : 'Save changes',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _locationStatus(CharityProfile? p) {
    final ok = p?.hasLocation ?? false;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(children: [
        Icon(ok ? Icons.check_circle_rounded : Icons.info_outline_rounded,
            size: 16, color: ok ? AppColors.green : AppColors.textGrey),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            ok
                ? 'Location found for your saved address.'
                : 'Location is worked out when you save an address.',
            style: TextStyle(fontSize: 11, color: ok ? AppColors.green : AppColors.textGrey),
          ),
        ),
      ]),
    );
  }

  Widget _section(String title, IconData icon, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: fcBox(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 18, color: AppColors.green),
          const SizedBox(width: 8),
          Text(title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.dark)),
        ]),
        const SizedBox(height: 12),
        ...children,
      ]),
    );
  }

  Widget _field(
    TextEditingController c,
    String label, {
    TextInputType? keyboard,
    int lines = 1,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: c,
        keyboardType: keyboard,
        minLines: lines,
        maxLines: lines,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: fcLine),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: fcLine),
          ),
        ),
      ),
    );
  }
}
