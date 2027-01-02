import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/session.dart';
import 'request_models.dart';

/// Every server call of the live request flow lives here.
/// Each one calls a function from supabase/dynamic_requests.sql.
class LiveRepository {
  LiveRepository._();

  static SupabaseClient get _db => Supabase.instance.client;

  static List<Map<String, dynamic>> _rows(Object? data) => [
        for (final r in (data as List? ?? const []))
          (r as Map).cast<String, dynamic>(),
      ];

  // ---------------- charity side ----------------

  static Future<List<FoodBusiness>> foodBusinesses() async {
    final data = await _db.rpc('list_food_businesses');
    return [for (final r in _rows(data)) FoodBusiness.fromMap(r)];
  }

  static Future<List<BusinessItem>> businessItems(
      int businessId, RequestType type) async {
    final data = await _db.rpc('list_business_items', params: {
      'p_business_id': businessId,
      'p_type': type.value,
    });
    return [for (final r in _rows(data)) BusinessItem.fromMap(r)];
  }

  /// [quantities] maps inventory item id -> how many the charity asks for.
  static Future<int> requestItems({
    required int businessId,
    required RequestType type,
    required Map<int, int> quantities,
  }) async {
    final items = [
      for (final e in quantities.entries)
        if (e.value > 0) {'item_id': e.key, 'quantity': e.value},
    ];
    final saved = await _db.rpc('request_items', params: {
      'p_charity_id': AppSession.userId,
      'p_business_id': businessId,
      'p_type': type.value,
      'p_items': items,
    });
    return (saved as num?)?.toInt() ?? items.length;
  }

  static Future<List<MyRequest>> myRequests() async {
    final data = await _db.rpc('my_requests', params: {
      'p_charity_id': AppSession.userId,
    });
    return [for (final r in _rows(data)) MyRequest.fromMap(r)];
  }

  static Future<void> cancelRequest(int requestId) async {
    await _db.rpc('cancel_request', params: {
      'p_charity_id': AppSession.userId,
      'p_request_id': requestId,
    });
  }

  static Future<PickupTicket> schedulePickup(
      int requestId, DateTime when) async {
    final data = await _db.rpc('schedule_pickup', params: {
      'p_charity_id': AppSession.userId,
      'p_request_id': requestId,
      'p_pickup_time': when.toUtc().toIso8601String(),
    });
    return PickupTicket.fromMap((data as Map).cast<String, dynamic>());
  }

  // ---------------- business side ----------------

  static Future<List<CharitySummary>> charitiesFor(RequestType type) async {
    final data = await _db.rpc('charities_for_business', params: {
      'p_business_id': AppSession.userId,
      'p_type': type.value,
    });
    return [for (final r in _rows(data)) CharitySummary.fromMap(r)];
  }

  static Future<List<RequestLine>> requestsFrom(
      int charityId, RequestType type) async {
    final data = await _db.rpc('requests_for_charity', params: {
      'p_business_id': AppSession.userId,
      'p_charity_id': charityId,
      'p_type': type.value,
    });
    return [for (final r in _rows(data)) RequestLine.fromMap(r)];
  }

  static Future<void> confirm(int requestId) async {
    await _db.rpc('confirm_request', params: {
      'p_business_id': AppSession.userId,
      'p_request_id': requestId,
    });
  }

  static Future<ReportData> generateReport(
      int charityId, RequestType type) async {
    final data = await _db.rpc('generate_report', params: {
      'p_business_id': AppSession.userId,
      'p_charity_id': charityId,
      'p_type': type.value,
    });
    return ReportData.fromMap((data as Map).cast<String, dynamic>());
  }
}
