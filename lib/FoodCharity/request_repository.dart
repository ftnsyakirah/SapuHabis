import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Where the backend (backend/main.py) is running.
///  - Chrome / desktop:     localhost
///  - Android emulator:     10.0.2.2 (the emulator's name for your computer)
///  - Real phone:           your computer's Wi-Fi IP, e.g. http://192.168.1.20:8000
String get kApiBaseUrl {
  if (kIsWeb) return 'http://localhost:8000';
  if (defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:8000';
  return 'http://localhost:8000';
}

/// One line of a new request (an item from the cart).
class NewRequestItem {
  final String itemName, itemMeta;
  final String? image;
  final int qty;
  const NewRequestItem({
    required this.itemName,
    required this.itemMeta,
    required this.qty,
    this.image,
  });

  Map<String, dynamic> toJson() => {
        'item_name': itemName,
        'item_meta': itemMeta,
        'image': image,
        'qty': qty,
      };
}

/// One saved request, as read back from PostgreSQL.
class RequestModel {
  final int id;
  final String userId, itemName, itemMeta;
  final String? image;
  final int qty;
  final String status; // pending / approved / completed / rejected
  final DateTime? createdAt;

  const RequestModel({
    required this.id,
    required this.userId,
    required this.itemName,
    required this.itemMeta,
    required this.qty,
    required this.status,
    this.image,
    this.createdAt,
  });

  factory RequestModel.fromJson(Map<String, dynamic> j) => RequestModel(
        id: j['id'] as int,
        userId: j['user_id'] ?? '',
        itemName: j['item_name'] ?? '',
        itemMeta: j['item_meta'] ?? '',
        image: j['image'],
        qty: (j['qty'] ?? 1) as int,
        status: j['status'] ?? 'pending',
        createdAt: DateTime.tryParse(j['created_at'] ?? '')?.toLocal(),
      );

  /// "pending" -> "Pending" (the History tab colours use these words)
  String get statusLabel =>
      status.isEmpty ? 'Pending' : status[0].toUpperCase() + status.substring(1);

  String get dateLabel {
    final d = createdAt;
    if (d == null) return 'Just now';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]} ${d.year}';
  }
}

/// All server calls for requests live here, so the screens stay simple.
class RequestRepository {
  RequestRepository._();
  static final RequestRepository instance = RequestRepository._();

  static const _timeout = Duration(seconds: 8);
  static const _json = {'Content-Type': 'application/json'};

  /// Saves every cart item as its own request. Throws if the server fails.
  Future<void> submit({
    required String userId,
    required List<NewRequestItem> items,
  }) async {
    final res = await http
        .post(
          Uri.parse('$kApiBaseUrl/requests'),
          headers: _json,
          body: jsonEncode({
            'user_id': userId,
            'items': [for (final i in items) i.toJson()],
          }),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) {
      throw Exception('Server error ${res.statusCode}: ${res.body}');
    }
  }

  /// This user's requests, newest first.
  Future<List<RequestModel>> fetchHistory(String userId) async {
    final res = await http
        .get(Uri.parse('$kApiBaseUrl/requests').replace(queryParameters: {'user_id': userId}))
        .timeout(_timeout);
    if (res.statusCode != 200) {
      throw Exception('Server error ${res.statusCode}: ${res.body}');
    }
    final list = jsonDecode(res.body) as List;
    return [for (final j in list) RequestModel.fromJson(j as Map<String, dynamic>)];
  }
}