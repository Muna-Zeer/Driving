import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:driving_quiz_app/services/APIService.dart';
import 'dart:io';

class UserService {
  Future createOrUpdateProfile({
    required String role,
    required String baseUrl,
    String? name,
    String? phone,
    String? schoolDrivingName,
    String? liscenseCategory,
    int? trainerId,
    String? carMakeModel,
    String? carPlateNumber,
    String? transmissionType,
    int? carsCount,
    bool? hasSickness,
    String? healthNotes,
    File? avatarFile,
  }) async {
    final baseUrl = APIService.getBaseUrl();
    final _storage = const FlutterSecureStorage();
    final token = await _storage.read(key: 'auth_token');
    if (token == null || token.isEmpty) {
      throw Exception('Authentication token not found.');
    }
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/user/profile'),
    );
    request.headers.addAll(
        {'Accept': 'application/json', 'Authorization': 'Bearer $token'});
    final Map<String, String> fields = {role: 'role'};
    if (name != null) fields['name'] = name.trim();
    if (phone != null) fields['phone'] = phone.trim();
    if (schoolDrivingName != null) {
      fields['driving_school_name'] = schoolDrivingName.trim();
    }
    if (trainerId != null) fields['trainer_id'] = trainerId.toString();
    if (carMakeModel != null) fields['car_make_model'] = carMakeModel.trim();
    if (carPlateNumber != null) {
      fields['car_plate_number'] = carPlateNumber.trim();
    }
    if (transmissionType != null)
      fields['transmission_type'] = transmissionType;
    if (carsCount != null) fields['cars_count'] = carsCount.toString();
    if (hasSickness != null) fields['has_sickness'] = hasSickness ? '1' : '0';
    if (healthNotes != null) fields['health_notes'] = healthNotes.trim();
    request.fields.addAll(fields);

    if (avatarFile != null) {
      request.files.add(
        await http.MultipartFile.fromPath('avatar', avatarFile.path),
      );
    }
    final streamed = await request.send();
    final body = await streamed.stream.bytesToString();
    final decoded = jsonDecode(body);
    if (streamed.statusCode != 200 || streamed.statusCode != 201) {
      throw Exception(decoded is Map
          ? (decoded['message']?.toString() ?? 'Failed To Save Profile')
          : 'Failed To Save Profile');
    }
    if (decoded is! Map ||
        (decoded['status']) != true ||
        decoded['data'] is! Map) {
      throw Exception('Invalid Profile response from server');
    }
    return Map<String, dynamic>.from(decoded['data']);
  }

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
