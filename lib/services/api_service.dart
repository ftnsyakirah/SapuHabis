import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;

import '../auth/account_type.dart';
import '../config/api_config.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ApiService {
  static const _timeout = Duration(seconds: 60);

  static String _accountTypeValue(AccountType type) =>
      type == AccountType.foodBusiness ? 'food_business' : 'charity';

  /// Sends the form fields + document files to POST /api/register.
  static Future<Map<String, dynamic>> register({
    required AccountType accountType,
    required Map<String, String> orgData,
    required List<DocSpec> docs,
    required List<PlatformFile?> files,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('${ApiConfig.baseUrl}/api/register'),
    )
      ..fields['account_type'] = _accountTypeValue(accountType)
      ..fields.addAll(orgData);

    for (var i = 0; i < docs.length; i++) {
      request.files.add(await _toMultipart(docs[i].key, files[i]!));
    }

    final streamed = await request.send().timeout(_timeout);
    final response = await http.Response.fromStream(streamed);
    return _decode(response);
  }

  /// POST /api/login
  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
    required AccountType accountType,
  }) async {
    final response = await http
        .post(
          Uri.parse('${ApiConfig.baseUrl}/api/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email.trim(),
            'password': password,
            'account_type': accountType.apiValue,
          }),
        )
        .timeout(_timeout);
    return _decode(response);
  }

  // On web the file bytes are in memory; on phone/desktop we send from the path.
  static Future<http.MultipartFile> _toMultipart(
      String field, PlatformFile file) async {
    final bytes = file.bytes;
    if (bytes != null) {
      return http.MultipartFile.fromBytes(field, bytes, filename: file.name);
    }
    return http.MultipartFile.fromPath(field, file.path!, filename: file.name);
  }

  static Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> body = {};
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) body = decoded;
    } catch (_) {}

    if (response.statusCode >= 200 && response.statusCode < 300) return body;

    throw ApiException(
      _errorMessage(body['detail']) ??
          'Something went wrong (code ${response.statusCode}). Please try again.',
      statusCode: response.statusCode,
    );
  }

  static String? _errorMessage(dynamic detail) {
    if (detail is String) return detail;
    if (detail is Map && detail.isNotEmpty) return detail.values.first.toString();
    if (detail is List && detail.isNotEmpty) {
      final first = detail.first;
      if (first is Map && first['msg'] != null) return first['msg'].toString();
    }
    return null;
  }
}