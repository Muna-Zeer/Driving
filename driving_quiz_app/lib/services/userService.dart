import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:driving_quiz_app/services/APIService.dart';

class UserService {
  Future fetchUserOrTrainerData() async {
    final baseUrl = APIService.getBaseUrl();
    final _storage = const FlutterSecureStorage();
    final token = await _storage.read(key: 'auth_token');
    if (token == null || token.isEmpty) {
      throw Exception('Authentication token not found.');
    }
    final response = await http.get(Uri.parse('$baseUrl/user/dashboard'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token'
        });
    final decoded = jsonDecode(response.body);
    if (response.statusCode != 200 ||
        decoded is! Map ||
        decoded['status'] != true ||
        decoded['data'] is! Map) {
      throw Exception(decoded is Map
          ? (decoded['message']?.toString() ?? 'failed fetch user Data')
          : 'Failed to fetch user Data');
    }
    return Map<String, dynamic>.from(decoded['data']);
  }
}
