import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../FoodCharity/request_repository.dart' show kApiBaseUrl;
import '../widgets/fc_common.dart' show fcInventoryRefresh;
import 'catalog_api.dart';
import 'order_api.dart' show PaymentMethod;
import 'profile_api.dart';

/// The signed-in charity's profile. One shared copy for the whole app.
///
/// The profile lives in the server database (so shops can see who is collecting). This phone keeps
/// the profile id + a secret token (and a copy of the profile for offline use) in local storage.
class ProfileStore extends ChangeNotifier {
  ProfileStore._() {
    load();
  }
  static final ProfileStore instance = ProfileStore._();

  static const _kId = 'charity_id';
  static const _kToken = 'charity_token';
  static const _kCache = 'charity_profile_cache';

  final ProfileService _service = ProfileService(baseUrl: kApiBaseUrl);
  CharityProfile? profile;
  String? _token;
  bool loaded = false;

  bool get hasProfile => profile != null;
  String? get charityId => profile?.id;
  double? get lat => (profile?.hasLocation ?? false) ? profile!.lat : null;
  double? get lng => (profile?.hasLocation ?? false) ? profile!.lng : null;
  String? get billingEmail {
    final e = profile?.billingEmail ?? profile?.email;
    return (e == null || e.isEmpty) ? null : e;
  }

  PaymentMethod get preferredMethod => PaymentMethod.values.firstWhere(
        (m) => m.apiValue == profile?.preferredPayment,
        orElse: () => PaymentMethod.any,
      );

  /// Applies the "how far will you travel" setting when the user has not chosen their own distance.
  /// Only used when the profile has a location, otherwise distance cannot be worked out.
  CatalogFilters withRadius(CatalogFilters f) {
    final km = profile?.maxDistanceKm;
    if (lat == null || km == null || f.maxDistanceKm != null) return f;
    return f.copy()..maxDistanceKm = km.toDouble();
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = prefs.getString(_kId);
      _token = prefs.getString(_kToken);
      final cached = prefs.getString(_kCache);
      if (cached != null) {
        profile = CharityProfile.fromJson(jsonDecode(cached) as Map<String, dynamic>);
      }
      loaded = true;
      notifyListeners();

      if (id != null && _token != null) {
        try {
          profile = await _service.fetch(id, _token!);
          await prefs.setString(_kCache, jsonEncode(profile!.toJson()));
        } on ProfileApiException catch (e) {
          if (e.tokenRejected) await _forget(prefs); // profile was removed on the server
          // any other error (offline): keep showing the cached copy
        }
        notifyListeners();
        fcInventoryRefresh.value++;
      }
    } catch (_) {
      loaded = true;
      notifyListeners();
    }
  }

  /// Creates the profile the first time, updates it afterwards. Throws [ProfileApiException].
  Future<CharityProfile> save(Map<String, dynamic> fields) async {
    final CharityProfile saved;
    if (profile == null || _token == null) {
      final created = await _service.create(fields);
      saved = created.profile;
      _token = created.token;
    } else {
      saved = await _service.update(profile!.id, _token!, fields);
    }
    profile = saved;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kId, saved.id);
      await prefs.setString(_kToken, _token!);
      await prefs.setString(_kCache, jsonEncode(saved.toJson()));
    } catch (_) {}
    notifyListeners();
    fcInventoryRefresh.value++; // the Inventory list reloads with the new location
    return saved;
  }

  Future<void> _forget(SharedPreferences prefs) async {
    profile = null;
    _token = null;
    await prefs.remove(_kId);
    await prefs.remove(_kToken);
    await prefs.remove(_kCache);
  }
}
