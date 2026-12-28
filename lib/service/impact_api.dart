import 'dart:convert';

import 'package:http/http.dart' as http;

class ImpactSummary {
  final double foodWastePreventedKg;
  final int mealsSecured;
  final double revenueRecoveredRm;
  final double carbonSavedTco2e;
  final int ordersCounted;
  final double kgPerMeal;
  final double kgCo2ePerKg;

  const ImpactSummary({
    required this.foodWastePreventedKg,
    required this.mealsSecured,
    required this.revenueRecoveredRm,
    required this.carbonSavedTco2e,
    required this.ordersCounted,
    required this.kgPerMeal,
    required this.kgCo2ePerKg,
  });

  factory ImpactSummary.fromJson(Map<String, dynamic> j) {
    final a = (j['assumptions'] as Map?)?.cast<String, dynamic>() ?? const {};
    return ImpactSummary(
      foodWastePreventedKg: (j['food_waste_prevented_kg'] as num).toDouble(),
      mealsSecured: (j['meals_secured'] as num).toInt(),
      revenueRecoveredRm: (j['revenue_recovered_rm'] as num).toDouble(),
      carbonSavedTco2e: (j['carbon_emissions_saved_tco2e'] as num).toDouble(),
      ordersCounted: (j['orders_counted'] as num?)?.toInt() ?? 0,
      kgPerMeal: (a['kg_per_meal'] as num?)?.toDouble() ?? 0.5,
      kgCo2ePerKg: (a['kgco2e_per_kg_food'] as num?)?.toDouble() ?? 2.5,
    );
  }
}

class ImpactApiException implements Exception {
  final String message;
  const ImpactApiException(this.message);
  @override
  String toString() => message;
}

class ImpactService {
  final String baseUrl;
  final http.Client _client;

  ImpactService({required this.baseUrl, http.Client? client})
      : _client = client ?? http.Client();

  Future<ImpactSummary> fetchSummary({int? days, int? businessId}) async {
    final query = <String, String>{
      if (days != null) 'days': '$days',
      if (businessId != null) 'business_id': '$businessId',
    };
    final uri = Uri.parse('$baseUrl/api/impact/summary')
        .replace(queryParameters: query.isEmpty ? null : query);
    try {
      final res = await _client.get(uri).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        throw const ImpactApiException('Could not load the impact summary.');
      }
      return ImpactSummary.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    } on ImpactApiException {
      rethrow;
    } catch (_) {
      throw const ImpactApiException('Could not reach the server. Check your connection.');
    }
  }
}
