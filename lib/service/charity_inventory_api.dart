import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

// Backend Food Business running on port 3000
String get kCharityInventoryBaseUrl {
  if (kIsWeb) {
    return 'http://localhost:3000';
  }

  if (defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:3000';
  }

  return 'http://localhost:3000';
}

// Model for Food Business inventory items
class CharityInventoryItem {
  final int id;
  final int ownerId;
  final String foodName;
  final String businessName;
  final int quantity;
  final String unit;
  final DateTime expiryDate;
  final double price;
  final int discountPercent;
  final double discountedPrice;
  final String? imageUrl;
  final String status;

  const CharityInventoryItem({
    required this.id,
    required this.ownerId,
    required this.foodName,
    required this.businessName,
    required this.quantity,
    required this.unit,
    required this.expiryDate,
    required this.price,
    required this.discountPercent,
    required this.discountedPrice,
    required this.imageUrl,
    required this.status,
  });

  factory CharityInventoryItem.fromJson(Map<String, dynamic> json) {
    return CharityInventoryItem(
      id: int.parse(json['id'].toString()),
      ownerId: int.parse(json['owner_id'].toString()),
      foodName: json['food_name'] ?? '',
      businessName: json['business_name'] ?? '',
      quantity: int.parse(json['quantity'].toString()),
      unit: json['unit'] ?? 'packs',
      expiryDate: DateTime.parse(json['expiry_date'].toString()),
      price: double.parse(json['price'].toString()),
      discountPercent:
          int.parse(json['discount_percent'].toString()),
      discountedPrice:
          double.parse(json['discounted_price'].toString()),
      imageUrl: json['image_url'],
      status: json['status'] ?? 'available',
    );
  }

  bool get isExpired => status == 'expired';

  bool get isSoldOut => status == 'sold_out';

  bool get canRequest => !isExpired && !isSoldOut;

  bool get isFree => discountedPrice <= 0;

  String get priceLabel =>
      isFree ? 'Free' : 'RM ${discountedPrice.toStringAsFixed(2)}';

  String get expiryLabel {
    return '${expiryDate.day}/${expiryDate.month}/${expiryDate.year}';
  }
}

// API service
class CharityInventoryService {
  final http.Client _client = http.Client();

  Future<List<CharityInventoryItem>> fetchInventory() async {
    final uri = Uri.parse(
      '$kCharityInventoryBaseUrl/api/charity/inventory',
    );

    final response = await _client.get(uri).timeout(
          const Duration(seconds: 15),
        );

    if (response.statusCode != 200) {
      throw Exception(
        'Failed to load inventory: ${response.statusCode}',
      );
    }

    final List<dynamic> data = jsonDecode(response.body);

    return data
        .map(
          (item) => CharityInventoryItem.fromJson(
            item as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  void dispose() {
    _client.close();
  }
}