import 'dart:convert';

import 'package:http/http.dart' as http;

/// A charity's saved profile, as stored in the shared SapuHabis database.
class CharityProfile {
  final String id;
  final String name;
  final String? contactPerson;
  final String? phone;
  final String? email;
  final String? address;
  final double? lat;
  final double? lng;
  final int maxDistanceKm;
  final String preferredPayment; // any | fpx | card | grabpay
  final String? billingName;
  final String? billingEmail;
  final bool notifyNewItems;
  final bool notifyOrderUpdates;

  const CharityProfile({
    required this.id,
    required this.name,
    this.contactPerson,
    this.phone,
    this.email,
    this.address,
    this.lat,
    this.lng,
    this.maxDistanceKm = 15,
    this.preferredPayment = 'any',
    this.billingName,
    this.billingEmail,
    this.notifyNewItems = true,
    this.notifyOrderUpdates = true,
  });

  bool get hasLocation => lat != null && lng != null;

  factory CharityProfile.fromJson(Map<String, dynamic> j) => CharityProfile(
        id: j['id'] as String,
        name: j['name'] as String,
        contactPerson: j['contact_person'] as String?,
        phone: j['phone'] as String?,
        email: j['email'] as String?,
        address: j['address'] as String?,
        lat: (j['lat'] as num?)?.toDouble(),
        lng: (j['lng'] as num?)?.toDouble(),
        maxDistanceKm: (j['max_distance_km'] as num?)?.toInt() ?? 15,
        preferredPayment: j['preferred_payment'] as String? ?? 'any',
        billingName: j['billing_name'] as String?,
        billingEmail: j['billing_email'] as String?,
        notifyNewItems: j['notify_new_items'] as bool? ?? true,
        notifyOrderUpdates: j['notify_order_updates'] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'contact_person': contactPerson,
        'phone': phone,
        'email': email,
        'address': address,
        'lat': lat,
        'lng': lng,
        'max_distance_km': maxDistanceKm,
        'preferred_payment': preferredPayment,
        'billing_name': billingName,
        'billing_email': billingEmail,
        'notify_new_items': notifyNewItems,
        'notify_order_updates': notifyOrderUpdates,
      };
}

class ProfileApiException implements Exception {
  /// Server error code such as `address_not_found`, `invalid_profile`, `invalid_charity_token`,
  /// or `network` when the server could not be reached.
  final String code;
  final String message;
  final List<String> details;
  const ProfileApiException(this.code, this.message, [this.details = const []]);

  bool get tokenRejected => code == 'invalid_charity_token';

  @override
  String toString() => message;
}

class ProfileService {
  final String baseUrl;
  final http.Client _client;

  ProfileService({required this.baseUrl, http.Client? client})
      : _client = client ?? http.Client();

  Future<({CharityProfile profile, String token})> create(Map<String, dynamic> fields) async {
    final json = await _send('POST', '/api/charities', body: fields);
    return (profile: CharityProfile.fromJson(json), token: json['token'] as String);
  }

  Future<CharityProfile> fetch(String id, String token) async =>
      CharityProfile.fromJson(await _send('GET', '/api/charities/$id', token: token));

  Future<CharityProfile> update(String id, String token, Map<String, dynamic> fields) async =>
      CharityProfile.fromJson(await _send('PUT', '/api/charities/$id', token: token, body: fields));

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    String? token,
    Map<String, dynamic>? body,
  }) async {
    try {
      final request = http.Request(method, Uri.parse('$baseUrl$path'))
        ..headers['Content-Type'] = 'application/json'
        ..headers['Accept'] = 'application/json';
      if (token != null) request.headers['X-Charity-Token'] = token;
      if (body != null) request.body = jsonEncode(body);

      final streamed = await _client.send(request).timeout(const Duration(seconds: 20));
      final res = await http.Response.fromStream(streamed);
      Map<String, dynamic> data = {};
      try {
        data = jsonDecode(res.body) as Map<String, dynamic>;
      } catch (_) {}

      if (res.statusCode >= 200 && res.statusCode < 300) return data;
      throw ProfileApiException(
        data['error'] as String? ?? 'error',
        data['message'] as String? ?? 'Something went wrong. Please try again.',
        ((data['details'] as List?) ?? const []).map((e) => '$e').toList(),
      );
    } on ProfileApiException {
      rethrow;
    } catch (_) {
      throw const ProfileApiException('network', 'Could not reach the server. Check your connection.');
    }
  }
}
