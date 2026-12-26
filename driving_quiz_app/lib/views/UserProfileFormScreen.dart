import 'dart:convert';
import 'dart:io';
import 'package:driving_quiz_app/services/APIService.dart';
import 'package:driving_quiz_app/widgets/AppColors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';



class UserProfileFormScreen extends StatefulWidget {
  final Map<String, dynamic>? initialProfile;

  const UserProfileFormScreen({
    super.key,
    this.initialProfile,
  });

  @override
  State<UserProfileFormScreen> createState() => _UserProfileFormScreenState();
}

class _UserProfileFormScreenState extends State<UserProfileFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  final _picker = ImagePicker();
    final baseUrl = APIService.getBaseUrl();

  bool _isLoadingProfile = false;
  bool _isSaving = false;
  String? _loadError;

  String _role = 'student';
  String _transmission = 'automatic';
  bool _hasSickness = false;
  File? _pickedAvatarFile;
  String? _existingAvatarUrl;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _schoolCtrl = TextEditingController();
  final _licenseCategoryCtrl = TextEditingController(text: 'B');
  final _trainerIdCtrl = TextEditingController();
  final _carModelCtrl = TextEditingController();
  final _carPlateCtrl = TextEditingController();
  final _carsCountCtrl = TextEditingController(text: '0');
  final _healthNotesCtrl = TextEditingController();
  final _completedLessonsCtrl = TextEditingController(text: '0');
  final _totalLessonsCtrl = TextEditingController(text: '28');

@override
  void initState() {
    super.initState();
    if (widget.initialProfile != null) {
      _applyProfileData(widget.initialProfile!);
    }
    _fetchCurrentProfile();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _schoolCtrl.dispose();
    _licenseCategoryCtrl.dispose();
    _trainerIdCtrl.dispose();
    _carModelCtrl.dispose();
    _carPlateCtrl.dispose();
    _carsCountCtrl.dispose();
    _healthNotesCtrl.dispose();
    _completedLessonsCtrl.dispose();
    _totalLessonsCtrl.dispose();
    super.dispose();
  }

  void _applyProfileData(Map<String,dynamic> data){
    final rawRole =data['role']?toString().toLowerCase();
    if(rawRole =='trainer' || rawRole =='student'){
      _role = rawRole;
    }
    _nameCtrl.text =data['name']?toString() ?? _nameCtrl.text;
    _phoneCtrl.text =data['phone']?toString() ?? '';
    _schoolCtrl.text =data['driving_school_name']?toString() ?? '';
    _licenseCategoryCtrl.text = data['license_category']?.toString() ?? '';
    _trainerIdCtrl.text = data['trainer_id']?.toString() ?? '';
    _carModelCtrl.text = data['car_make_model']?.toString() ?? '';
    _carPlateCtrl.text = data['car_plate_number']?.toString() ?? '';
    _carsCountCtrl.text = (data['cars_count'] ?? 0).toString();
    _healthNotesCtrl.text = data['health_notes']?.toString() ?? '';
    _completedLessonsCtrl.text = (data['completed_lessons'] ?? 0).toString();
    _totalLessonsCtrl.text = (data['total_lessons'] ?? 28).toString();

        final trans =data['transmisson_type']?.toString();
        if(trans == 'manual' || trans == 'automatic'){
          _transmission =trans!;
        }

        _hasSickness = data['has_sickness'] == true ||data['has_sickness'] == 1;
        _existingAvatarUrl = data['avatar_url']?.toString();
  }

  Future<void> _fetchCurrentProfile() async{
    setState(() {
      _isLoadingProfile = true;
      _loadError = null;
    });
    try {
      final token = await _storage.read(key: 'auth_token');
      if (token == null || token.isEmpty) {
        throw Exception('Authentication token not found.');
      }

      final response = await http.get(
        Uri.parse('$baseUrl/user/profile'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
           final decoded = jsonDecode(response.body);
           if(response.statusCode == 200 || decoded is Map && decoded['status'] == true &&decoded['data'] is Map){
            if (!mounted) return;
            setState((){
              _applyProfileData(Map<String,dynamic>.from(decoded['data']));
            });
           
    } catch (e) {
      if (mounted) {
        setState(() => _loadError = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingProfile = false);
      }
    }
  }

  Future<void> _pickAvatar()async{
    final XFile? file = await _picker.pickImage(source:ImageSource.gallery,
    imageQuality:80
    );
    if(file == null || !mounted) return;
    
    setState(() => _pickedAvatarFile = File(file.path));
    
  }
  Future <void> _saveProfile ()async{
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(()=>_isSaving = true);
    try {
      final token = await _storage.read(key: 'auth_token');
      if (token == null || token.isEmpty) {
        throw Exception('Authentication token not found.');
      }

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/user/profile'),
      );

      request.headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      });


      final fields = <String,String>{
        'name': _nameCtrl.text.trim(),
        'role': _role,
        'phone': _phoneCtrl.text.trim(),
        'driving_school_name': _schoolCtrl.text.trim(),
        'license_category': _licenseCategoryCtrl.text.trim(),
        'car_make_model': _carModelCtrl.text.trim(),
        'car_plate_number': _carPlateCtrl.text.trim(),
        'transmission_type': _transmission,
        'cars_count': (int.tryParse(_carsCountCtrl.text.trim()) ?? 0).toString(),
      };

      if(_role == 'student'){
        if(_trainerIdCtrl.text.trim().isNotEmpty){
          fields['trainer_id'] = _trainerIdCtrl.text.trim();
        }
        fields['has_sickness'] = _hasSickness ? '1' :'0';
        fields['health_notes'] = _healthNotesCtrl.text.trim();
        fields['completed_lessons'] =
            (int.tryParse(_completedLessonsCtrl.text.trim()) ?? 0).toString();
        fields['total_lessons'] =
            (int.tryParse(_totalLessonsCtrl.text.trim()) ?? 28).toString();

      }
      request.fields.addAll(fields);
      if(_pickedAvatarFile != null){
        request.files.add(await http.MultipartFile.fromPath('avatar', _pickedAvatarFile!.path));
      }

      final streamed = await request.send();
      final body = await streamed.stream.bytesToString();
      final decoded = jsonDecode(body);
      if ((streamed.statusCode != 200 && streamed.statusCode != 201) ||
          decoded is! Map ||
          decoded['status'] != true) {
        throw Exception(
          decoded is Map
              ? (decoded['message']?.toString() ?? 'Failed to save profile.')
              : 'Failed to save profile.',
        );
      }
      if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(decoded['message']?.toString() ?? 'Profile saved.'),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.of(context).pop(decoded['data']);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  ImageProvider? _avatarProvider(){
    if(_pickedAvatarFile != null) return FileImage(_pickedAvatarFile!);
    if(_existingAvatarUrl != null && _existingAvatarUrl!.isEmpty){
      return NetworkImage(_existingAvatarUrl!);
    }
    return null;
  }
  
}
