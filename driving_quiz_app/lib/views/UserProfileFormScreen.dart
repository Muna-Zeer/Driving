import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:driving_quiz_app/services/APIService.dart';
import 'package:driving_quiz_app/widgets/AppColors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:driving_quiz_app/kPresetCarModels.dart';

class UserProfileFormScreen extends StatefulWidget {
  final Map<String, dynamic>? initialProfile;
  final bool isUpdate;

  const UserProfileFormScreen({
    super.key,
    this.isUpdate = false,
    this.initialProfile,
  });

  @override
  State<UserProfileFormScreen> createState() => _UserProfileFormScreenState();
}

const List<String> kPresetDrivingSchools = [
  'مدرسة الوطن لتعليم السياقة',
  'مدرسة أبو معلا لتعليم السياقة',
  'مدرسة الزهراء لتعليم السياقة',
];

const String kOtherSchoolValue = '__other__';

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
  XFile? _pickedAvatarFile;
  Uint8List? _pickedavatarBytes;
  String? _existingAvatarUrl;
  String? _selectedSchoolOption;
  String? _selectedCarOption;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _customSchoolCtrl = TextEditingController();
  final _schoolCtrl = TextEditingController();
  final _licenseCategoryCtrl = TextEditingController(text: 'B');
  final _trainerIdCtrl = TextEditingController();
  final _carModelCtrl = TextEditingController();
  final _carPlateCtrl = TextEditingController();
  final _carsCountCtrl = TextEditingController(text: '0');
  final _healthNotesCtrl = TextEditingController();
  final _completedLessonsCtrl = TextEditingController(text: '0');
  final _totalLessonsCtrl = TextEditingController(text: '28');
  final TextEditingController _customCarCtrl = TextEditingController();

  String? get _safeSchoolValue {
    if (_selectedSchoolOption == kOtherSchoolValue ||
        kPresetDrivingSchools.contains(_selectedSchoolOption)) {
      return _selectedSchoolOption;
    }
    return null;
  }

  String? get _safeCarValue {
    if (_selectedCarOption == kOtherCarValue ||
        kPresetCarModels.contains(_selectedCarOption)) {
      return _selectedCarOption;
    }
    return null;
  }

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
    _customSchoolCtrl.dispose();
    _customCarCtrl.dispose();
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

  void _applyProfileData(Map<String, dynamic> data) {
    final rawRole = data['role']?.toString().toLowerCase().trim();
    if (rawRole == 'trainer' || rawRole == 'student') {
      _role = rawRole!;
    }

    _nameCtrl.text = data['name']?.toString() ?? _nameCtrl.text;
    _phoneCtrl.text = data['phone']?.toString() ?? '';
    _licenseCategoryCtrl.text = data['license_category']?.toString() ?? 'B';
    _trainerIdCtrl.text = data['trainer_id']?.toString() ?? '';
    _carPlateCtrl.text = data['car_plate_number']?.toString() ?? '';
    _carsCountCtrl.text = (data['cars_count'] ?? 0).toString();
    _healthNotesCtrl.text = data['health_notes']?.toString() ?? '';
    _completedLessonsCtrl.text = (data['completed_lessons'] ?? 0).toString();
    _totalLessonsCtrl.text = (data['total_lessons'] ?? 28).toString();

    final savedSchool = (data['driving_school_name']?.toString() ?? '').trim();
    if (savedSchool.isEmpty) {
      _selectedSchoolOption = null;
      _customSchoolCtrl.clear();
    } else if (kPresetDrivingSchools.contains(savedSchool)) {
      _selectedSchoolOption = savedSchool;
      _customSchoolCtrl.clear();
    } else {
      _selectedSchoolOption = kOtherSchoolValue;
      _customSchoolCtrl.text = savedSchool;
    }

    final savedCar = (data['car_make_model']?.toString() ?? '').trim();
    if (savedCar.isEmpty) {
      _selectedCarOption = null;
      _customCarCtrl.clear();
    } else if (kPresetCarModels.contains(savedCar)) {
      _selectedCarOption = savedCar;
      _customCarCtrl.clear();
    } else {
      _selectedCarOption = kOtherCarValue;
      _customCarCtrl.text = savedCar;
    }

    final trans = data['transmission_type']?.toString().toLowerCase().trim();
    if (trans == 'manual' || trans == 'automatic') {
      _transmission = trans!;
    }

    final rawSickness = data['has_sickness'];
    _hasSickness = rawSickness == true ||
        rawSickness == 1 ||
        rawSickness?.toString() == '1' ||
        rawSickness?.toString().toLowerCase() == 'true';

    _existingAvatarUrl = data['avatar_url']?.toString();
  }

  Future<void> _fetchCurrentProfile() async {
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

      if (response.statusCode == 404) {
        // New user has no saved profile yet; keep form defaults.
        return;
      }

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          decoded is Map &&
          decoded['status'] == true &&
          decoded['data'] is Map) {
        if (!mounted) return;
        setState(() {
          _applyProfileData(Map<String, dynamic>.from(decoded['data']));
        });
        return;
      }

      throw Exception(
        decoded is Map && decoded['message'] != null
            ? decoded['message'].toString()
            : 'Failed to load profile (HTTP ${response.statusCode}).',
      );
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

  Future<void> _pickAvatar() async {
    final XFile? file =
        await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    setState(() {
      _pickedAvatarFile = file;
      _pickedavatarBytes = bytes;
    });
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() => _isSaving = true);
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
      final String drivingSchoolName =
          _selectedSchoolOption == kOtherSchoolValue
              ? _customSchoolCtrl.text.trim()
              : (_safeSchoolValue ?? '').trim();

      final String carMakeModel = _selectedCarOption == kOtherCarValue
          ? _customCarCtrl.text.trim()
          : (_safeCarValue ?? '').trim();
      final fields = <String, String>{
        'name': _nameCtrl.text.trim(),
        'role': _role,
        'phone': _phoneCtrl.text.trim(),
        'driving_school_name': drivingSchoolName,
        'license_category': _licenseCategoryCtrl.text.trim(),
        'car_make_model': carMakeModel,
        'car_plate_number': _carPlateCtrl.text.trim(),
        'transmission_type': _transmission,
        'cars_count':
            (int.tryParse(_carsCountCtrl.text.trim()) ?? 0).toString(),
      };

      if (_role == 'student') {
        if (_trainerIdCtrl.text.trim().isNotEmpty) {
          fields['trainer_id'] = _trainerIdCtrl.text.trim();
        }
        fields['has_sickness'] = _hasSickness ? '1' : '0';
        fields['health_notes'] = _healthNotesCtrl.text.trim();
        fields['completed_lessons'] =
            (int.tryParse(_completedLessonsCtrl.text.trim()) ?? 0).toString();
        fields['total_lessons'] =
            (int.tryParse(_totalLessonsCtrl.text.trim()) ?? 28).toString();
      }
      request.fields.addAll(fields);
      if (_pickedAvatarFile != null) {
        request.files.add(await _buildAvatarMultiPartFile());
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

  Future<http.MultipartFile> _buildAvatarMultiPartFile() async {
    final file = _pickedAvatarFile!;
    final filename = file.name.isNotEmpty ? file.name : 'avatar.jpg';
    if (kIsWeb) {
      final bytes = _pickedavatarBytes ?? await file.readAsBytes();
      return http.MultipartFile.fromBytes('avatar', bytes, filename: filename);
    }

    return http.MultipartFile.fromPath(
      'avatar',
      File(file.path).path,
      filename: filename,
    );
  }

  ImageProvider? _avatarProvider() {
    if (_pickedavatarBytes != null) return MemoryImage(_pickedavatarBytes!);
    if (_existingAvatarUrl != null && _existingAvatarUrl!.isNotEmpty) {
      return NetworkImage(_existingAvatarUrl!);
    }
    return null;
  }

  Widget _card(
    String title,
    List<Widget> children, {
    double maxWidth = 720,
  }) {
    return Align(
      alignment: Alignment
          .center, // use AlignmentDirectional.centerStart for RTL left/start alignment
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData? icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon:
          icon != null ? Icon(icon, color: AppColors.primaryGreen) : null,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final avatar = _avatarProvider();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_role == 'trainer' ? 'Trainer Profile' : 'Student Profile'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.border, height: 1),
        ),
      ),
      body: _isLoadingProfile && _nameCtrl.text.isEmpty
          ? const Center(
              child: CircularProgressIndicator(
                valueColor:
                    AlwaysStoppedAnimation<Color>(AppColors.primaryGreen),
              ),
            )
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  if (_loadError != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Could not refresh previous data: $_loadError',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  Center(
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 46,
                          backgroundColor:
                              AppColors.secondarySage.withValues(alpha: 0.25),
                          backgroundImage: avatar,
                          child: avatar == null
                              ? const Icon(
                                  Icons.person_rounded,
                                  size: 48,
                                  color: AppColors.primaryGreen,
                                )
                              : null,
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: CircleAvatar(
                            radius: 17,
                            backgroundColor: AppColors.primaryGreen,
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              onPressed: _pickAvatar,
                              icon: const Icon(
                                Icons.camera_alt,
                                size: 16,
                                color: AppColors.textLight,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _card(
                    'Role & Basic Info',
                    [
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                              value: 'student', label: Text('Student')),
                          ButtonSegment(
                              value: 'trainer', label: Text('Trainer')),
                        ],
                        selected: {_role},
                        onSelectionChanged: (s) =>
                            setState(() => _role = s.first),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _nameCtrl,
                        decoration:
                            _inputDecoration('Full Name', Icons.person_outline),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Required' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration:
                            _inputDecoration('Phone', Icons.phone_outlined),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        key: ValueKey('school_${_safeSchoolValue ?? 'none'}'),
                        value: _safeSchoolValue,
                        decoration: _inputDecoration(
                            'Driving School', Icons.school_outlined),
                        items: [
                          ...kPresetDrivingSchools.map(
                            (school) => DropdownMenuItem<String>(
                              value: school,
                              child:
                                  Text(school, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                          const DropdownMenuItem<String>(
                            value: kOtherSchoolValue,
                            child: Text('Other (أخرى)'),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _selectedSchoolOption = value;
                            if (value != kOtherSchoolValue) {
                              _customSchoolCtrl.clear();
                            }
                          });
                        },
                      ),
                      SizedBox(height:12),
                      DropdownButtonFormField<String>(
                        key: ValueKey('car_${_safeCarValue ?? 'none'}'),
                        value: _safeCarValue,
                        decoration: _inputDecoration(
                            'Car Make & Model', Icons.directions_car_outlined),
                        items: [
                          ...kPresetCarModels.map(
                            (car) => DropdownMenuItem<String>(
                              value: car,
                              child: Text(car, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                          const DropdownMenuItem<String>(
                            value: kOtherCarValue,
                            child: Text('Other (أخرى)'),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _selectedCarOption = value;
                            if (value != kOtherCarValue) {
                              _customCarCtrl.clear();
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _carPlateCtrl,
                        decoration: _inputDecoration(
                            'Plate Number', Icons.confirmation_number_outlined),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _transmission,
                              decoration: _inputDecoration(
                                  'Transmission', Icons.settings_outlined),
                              items: const [
                                DropdownMenuItem(
                                    value: 'automatic',
                                    child: Text('Automatic')),
                                DropdownMenuItem(
                                    value: 'manual', child: Text('Manual')),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _transmission = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _carsCountCtrl,
                              keyboardType: TextInputType.number,
                              decoration:
                                  _inputDecoration('Cars Count', Icons.numbers),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (_role == 'student')
                    _card('Trainer, Lessons & Health', [
                      TextFormField(
                        controller: _trainerIdCtrl,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration(
                            'Trainer ID', Icons.support_agent_outlined),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _completedLessonsCtrl,
                              keyboardType: TextInputType.number,
                              decoration: _inputDecoration('Completed Lessons',
                                  Icons.check_circle_outline),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _totalLessonsCtrl,
                              keyboardType: TextInputType.number,
                              decoration: _inputDecoration(
                                  'Total Lessons', Icons.format_list_numbered),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        tileColor: AppColors.error,
                        title: const Text(
                            'Suffered from Sickness / Health Condition'),
                        value: _hasSickness,
                        onChanged: (v) => setState(() => _hasSickness = v),
                      ),
                      TextFormField(
                        controller: _healthNotesCtrl,
                        maxLines: 3,
                        decoration: _inputDecoration('Health / Sickness Notes',
                            Icons.health_and_safety_outlined),
                      ),
                    ]),
                  const SizedBox(height: 6),
                  Align(
                    alignment: AlignmentDirectional
                        .center, // or AlignmentDirectional.centerEnd
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _saveProfile,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryGreen,
                        foregroundColor: AppColors.textLight,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 40, vertical: 8),
                        minimumSize: const Size(0, 38),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        _isSaving
                            ? 'Saving...'
                            : (widget.isUpdate
                                ? 'Update Profile'
                                : 'Create Profile'),
                      ),
                    ),
                  )
                ],
              ),
            ),
    );
  }
}
