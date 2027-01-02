import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../services/session.dart';
import 'food_models.dart';

/// Thrown when a write did not change any row (usually a missing policy).
class DatabaseWriteException implements Exception {
  final String message;
  DatabaseWriteException(this.message);

  @override
  String toString() => message;
}

/// Turns any error into a short message for the user.
String describeError(Object error) {
  if (!SupabaseConfig.isConfigured) {
    return 'Supabase is not set up yet. Add your project URL and anon key in '
        'lib/config/supabase_config.dart.';
  }
  if (error is DatabaseWriteException) return error.message;
  if (error is PostgrestException) return error.message;
  return 'Could not reach the database. Check your internet connection and try again.';
}

class DashboardData {
  final int totalItems;
  final int expiringSoon;
  final int donatedToday;
  final int pendingRequests;

  /// The items closest to their expiry date (soonest first).
  final List<InventoryItem> urgentItems;

  const DashboardData({
    required this.totalItems,
    required this.expiringSoon,
    required this.donatedToday,
    required this.pendingRequests,
    required this.urgentItems,
  });
}

class FoodRepository {
  FoodRepository._();

  static SupabaseClient get _db => Supabase.instance.client;

  // ---------------- inventory ----------------

  /// All items, soonest expiry first.
  static Future<List<InventoryItem>> fetchInventory() async {
    final rows = await _db
        .from('inventory_items')
        .select()
        .eq('owner_id', AppSession.userId) // only this business's own items
        .order('expiry_date', ascending: true);
    return [for (final r in rows) InventoryItem.fromMap(r)];
  }

  /// Saves the discount (0 = no discount) on one item.
  static Future<void> setDiscount({
    required int itemId,
    required int percent,
  }) async {
    final updated = await _db
        .from('inventory_items')
        .update({'discount_percent': percent})
        .eq('id', itemId)
        .eq('owner_id', AppSession.userId)
        .select();

    if (updated.isEmpty) {
      throw DatabaseWriteException(
        'The discount was not saved. Check the update policy on inventory_items.',
      );
    }
  }

  // ---------------- donations ----------------

  /// Donation requests that are still waiting for the business to confirm.
  static Future<List<DonationRequest>> fetchPendingDonations() async {
    final rows = await _db
        .from('donation_requests')
        .select(
          'id, item_id, charity_name, quantity, status, confirmed_at, '
          'inventory_items(name, unit, image_url)',
        )
        .eq('status', 'pending')
        .eq('business_id', AppSession.userId)
        .order('id', ascending: true);
    return [for (final r in rows) DonationRequest.fromMap(r)];
  }

  /// Confirms one request. The database function checks the stock, lowers it,
  /// and sets the status + time in one step.
  static Future<void> confirmDonation(int requestId) async {
    await _db.rpc('confirm_request', params: {
      'p_business_id': AppSession.userId,
      'p_request_id': requestId,
    });
  }

  /// Total quantity confirmed as donated since midnight today.
  static Future<int> fetchDonatedToday() async {
    final now = DateTime.now();
    final startOfDay =
        DateTime(now.year, now.month, now.day).toUtc().toIso8601String();

    final rows = await _db
        .from('donation_requests')
        .select('quantity')
        .eq('status', 'confirmed')
        .eq('business_id', AppSession.userId)
        .gte('confirmed_at', startOfDay);

    var total = 0;
    for (final r in rows) {
      total += ((r['quantity'] ?? 0) as num).toInt();
    }
    return total;
  }

  // ---------------- dashboard ----------------

  static Future<DashboardData> fetchDashboard() async {
    final items = await fetchInventory();
    final pending = await fetchPendingDonations();
    final donatedToday = await fetchDonatedToday();

    return DashboardData(
      totalItems: items.length,
      expiringSoon: items.where((i) => i.daysLeft <= 3).length,
      donatedToday: donatedToday,
      pendingRequests: pending.length,
      urgentItems: items.take(4).toList(), // already sorted by expiry date
    );
  }
}
