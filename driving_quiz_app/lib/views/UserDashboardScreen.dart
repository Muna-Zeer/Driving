import 'dart:convert';
import 'package:driving_quiz_app/services/APIService.dart';
import 'package:driving_quiz_app/widgets/AppColors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class UserDashboardScreen extends StatefulWidget {
  final VoidCallback? onOpenMistakeBank;
  final VoidCallback? onOpenQuiz;
  const UserDashboardScreen({
    super.key,
    this.onOpenMistakeBank,
    this.onOpenQuiz,
  });

  @override
  State<UserDashboardScreen> createState() => _UserDashboardScreenState();
}

class _UserDashboardScreenState extends State<UserDashboardScreen> {
  final baseUrl = APIService.getBaseUrl();
  final _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
  );
  bool _isLoading = true;
  String? error;
  Map<String, dynamic> _data = {};
  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _isLoading = true;
      error = null;
    });
    try {
      final token = await _storage.read(key: 'auth_token');
      if (token == null || token.isEmpty) {
        throw Exception('Authentication token not found.');
      }
      final headers = {
        'Accept': 'Application/json',
        'Athorization': 'Bearer $token'
      };
      final dashRes = await http.get(Uri.parse('$baseUrl/user/dashboard'),
          headers: headers);
      if (dashRes.statusCode == 200) {
        final decoded = jsonDecode(dashRes.body);
        if (decoded is Map &&
            decoded['status'] == true &&
            decoded['data'] is Map) {
          if (!mounted) return;
          setState(() {
            _data = Map<String, dynamic>.from(decoded['data']);
            _isLoading = false;
          });
          return;
        }
      }
      final profUser =
          await http.get(Uri.parse('$baseUrl/user/profile'), headers: headers);
      if (profUser.statusCode != 200) {
        throw Exception('Failed to load user Profile(${profUser.statusCode})');
      }

      final profDecoded = jsonDecode(profUser.body);
      if (profDecoded is! Map ||
          profDecoded['status'] != true ||
          profDecoded['data'] is! Map) {
        throw Exception('Invalid Profile response');
      }
      final profile = Map<String, dynamic>.from(profDecoded['data']);
      if (!mounted) return;
      setState(() {
        _data = {
          'profile': profile,
          'trainer': profile['trainer'],
          'health': {
            'has_sickness': profile['has_sickness'] == true,
            'health_notes': profile['health_notes'],
          },
          'progress': {
            'completed_lessons': profile['completed_lessons'] ?? 0,
            'total_lessons': profile['total_lessons'] ?? 28,
            'percentage': _calcPercent(
              profile['completed_lessons'],
              profile['total_lessons'],
            ),
          },
          'vehicles': {
            'cars_count': profile['cars_count'] ?? 0,
            'car_make_model': profile['car_make_model'],
            'car_plate_number': profile['car_plate_number'],
            'transmission_type': profile['transmission_type'],
          },
          'appointments': {'items': []},
          'traffic_violations': {'items': []},
          'notifications': {'items': []},
        };
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.toString();
        _isLoading = false;
      });
    }
  }

  int _calcPercent(dynamic completedVal, dynamic totalVal) {
    final completed = (completedVal as num?)?.toInt() ?? 0;
    final total = (totalVal as num?)?.toInt() ?? 28;

    if (total <= 0) return 0;
    return ((completed / total) * 100).round().clamp(0, 100);
  }

  Map<String, dynamic> _mapAt(String key) {
    final val = _data[key];
    return val is Map ? Map<String, dynamic>.from(val) : {};
  }

  List _listAt(String parentKey, String listKey) {
    final parent = _mapAt(parentKey);
    final raw = parent[listKey];
    if (raw is! List) return [];
    return raw.whereType().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Map<String, dynamic> _flatProfilePayload() {
    final profile = _mapAt('profile');
    final trainer = _mapAt('trainer');
    final health = _mapAt('health');
    final vehicles = _mapAt('vehicles');
    final progress = _mapAt('progress');
    return {
      ...profile,
      'trainer_id': profile['trainer_id'] ?? trainer['id'],
      'trainer_name': profile['trainer_name'] ?? trainer['name'],
      'trainer_phone': profile['trainer_phone'] ?? trainer['phone'],
      'has_sickness':
          profile['has_sickness'] ?? health['has_sickness'] ?? false,
      'health_notes': profile['health_notes'] ?? health['health_notes'],
      'cars_count': profile['cars_count'] ?? vehicles['cars_count'] ?? 0,
      'car_make_model': profile['car_make_model'] ?? vehicles['car_make_model'],
      'car_plate_number':
          profile['car_plate_number'] ?? vehicles['car_plate_number'],
      'transmission_type':
          profile['transmission_type'] ?? vehicles['transmission_type'],
      'completed_lessons':
          profile['completed_lessons'] ?? progress['completed_lessons'] ?? 0,
      'total_lessons':
          profile['total_lessons'] ?? progress['total_lessons'] ?? 28,
    };
  }

  Future<void> _openProfileEditior() async {
    // final updated = await Navigator.of(context).push(MaterialPageRoute(
    //     builder: (_) =>
    //         SharedProfileFormScreen(initialProfile: _flatProfilePayload())));
    // if (updated != null && mounted) {
    //   await _loadDashboard();
    // }
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border),
      boxShadow: [
        BoxShadow(
          color: AppColors.deepForest.withValues(alpha: 0.04),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  Widget _pillTag(String label, {Color? bg, Color? fg, Color? border}) {
    final background = bg ?? AppColors.secondarySage.withValues(alpha: 0.18);
    final foreground = fg ?? AppColors.primaryGreen;
    return Container(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(10),
          border: border != null ? Border.all(color: border) : null,
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w700, color: foreground)));
  }

  Widget _buildHeaderCard() {
    final profile = _mapAt('profile');
    final name = (profile['name']?.toString().trim().isNotEmpty == true)
        ? profile['name'].toString().trim()
        : 'User';
    final role = (profile['role']?.toString().toLowerCase() == 'trainer')
        ? 'trainer'
        : 'student';
    final email = profile['email']?.toString() ?? '';
    final phone = profile['phone']?.toString() ?? '';
    final school = profile['driving_school_name']?.toString() ?? '';
    final category = profile['license_category']?.toString() ?? 'B';
    final xp = (profile['xp_points'] as num?)?.toInt() ?? 0;
    final avatarUrl = profile['avatar_url']?.toString();
    return Container(
        decoration: _cardDecoration(),
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(
            children: [
              Container(
                  padding: EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.primaryGreen, width: 2),
                  ),
                  child: CircleAvatar(
                      radius: 43,
                      backgroundColor:
                          AppColors.secondarySage.withValues(alpha: 0.2),
                      backgroundImage:
                          (avatarUrl != null && avatarUrl.isNotEmpty)
                              ? NetworkImage(avatarUrl)
                              : null,
                      child: (avatarUrl == null || avatarUrl.isEmpty)
                          ? const Icon(Icons.person_rounded,
                              size: 36, color: AppColors.primaryGreen)
                          : null)),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        _pillTag(role == 'trainer' ? 'Trainer' : 'Student',
                            bg: role == 'trainer'
                                ? AppColors.primaryGreen
                                : AppColors.secondarySage
                                    .withValues(alpha: 0.2),
                            fg: role == 'trainer'
                                ? AppColors.textLight
                                : AppColors.deepForest),
                        if (email.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(email,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              )),
                          if (phone.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              phone,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(spacing: 6, runSpacing: 6, children: [
                              _pillTag('License $category'),
                              if (school.isNotEmpty)
                                _pillTag(
                                  school,
                                  bg: AppColors.background,
                                  fg: AppColors.textPrimary,
                                  border: AppColors.border,
                                ),
                              _pillTag(
                                '$xp XP',
                                bg: AppColors.warning.withValues(alpha: 0.16),
                                fg: AppColors.textPrimary,
                              )
                            ])
                          ]
                        ]
                      ],
                    )
                  ]))
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                  onPressed: _openProfileEditior,
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text('Create / Edit Profile'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryGreen,
                    side: const BorderSide(color: AppColors.primaryGreen),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  )))
        ]));
  }

  Widget _buildRoleCarandTrainerCard() {
    final profile = _mapAt('rprofile');
    final isTrainer = profile['role']?.toString().toLowerCase() == 'trainer';
    final trainer = _mapAt('trainer');
    final vehicles = _mapAt('vehicles');
    final carCount = (vehicles['cars_count'] as num?)?.toInt() ?? 0;
    final carModel = vehicles['car_make_model']?.toString() ?? '';
    final carPlate = vehicles['car_plate_number']?.toString() ?? '';
    final carTransmission = vehicles['car_type_transmission']?.toString() ?? '';

    final trainerName = trainer['name']?.toString() ??
        profile['trainer_name']?.toiString() ??
        'Not assigned';
    final trainerPhone =
        trainer['phone']?.toString() ?? profile['phone']?.toiString() ?? '';

    final carSummery = [
      if (carModel.isNotEmpty) carModel,
      if (carPlate.isNotEmpty) '($carPlate)',
      if (carTransmission.isNotEmpty) '.transmission',
    ].join(' ');

    return Container(
        decoration: _cardDecoration(),
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            isTrainer ? 'trainer fleet vehicle ' : 'Trainer & vehicle Info',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          if (isTrainer) ...[
            _detailRow(
              icon: Icons.support_agent_rounded,
              title: 'Assignd Trainer',
              value: trainerPhone.isNotEmpty
                  ? '$trainerName ($trainerPhone)'
                  : trainerName,
            ),
            const Divider(color: AppColors.border, height: 18),
            _detailRow(
                icon: Icons.directions_car_rounded,
                title: isTrainer ? 'Assigned Cars Count' : 'Cars Count',
                value: '$carCount ${carCount == 1 ? 'car' : 'cars'}'),
            if (carSummery.isNotEmpty) ...[
              const SizedBox(height: 10),
              _detailRow(
                icon: Icons.car_rental_rounded,
                title: 'Vehicle Details',
                value: carSummery,
              ),
            ]
          ]
        ]));
  }

  Widget _detailRow(
      {required IconData icon, required String title, required String value}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.primaryGreen),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHealthCard() {
    final health = _mapAt('health');
    final hasSickness = health['health_sickness'] == true;
    final notes = health['health_notes']?.toString().trim() ?? '';
    final bannerBg = hasSickness
        ? AppColors.error.withValues(alpha: 0.8)
        : AppColors.success.withValues(alpha: 0.8);

    final bannerBorder = hasSickness
        ? AppColors.error.withValues(alpha: 0.35)
        : AppColors.success.withValues(alpha: 0.35);
    final statusColor = hasSickness ? AppColors.error : AppColors.success;
    return Container(
        decoration: _cardDecoration(),
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.health_and_safety_rounded, color: statusColor),
            const SizedBox(width: 8),
            const Expanded(
                child: Text(
              'Health &sickness Record',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            )),
            _pillTag(
              hasSickness ? 'Sickness Noted ' : 'no sickness',
              bg: bannerBg,
              fg: statusColor,
              border: bannerBorder,
            ),
          ]),
          const SizedBox(height: 10),
          Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: bannerBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: bannerBorder),
              ),
              child: Text(
                notes.isNotEmpty
                    ? notes
                    : (hasSickness
                        ? 'Sickness/health condition recorded on profile.'
                        : 'No sickness or health restrictions recorded.'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: hasSickness ? AppColors.error : AppColors.deepForest,
                ),
              ))
        ]));
  }

  Widget _buildProgressCard() {
    final progress = _mapAt('progress');
    final completed = (progress['completed_lessons'] as num?)?.toInt() ?? 0;
    final total = (progress['total_lesson'] as num?)?.toInt() ?? 0;
    final pct = ((progress['percentage'] as num?)?.toInt() ??
        _calcPercent(completed, total).clamp(0, 100));
    return Container(
        decoration: _cardDecoration(),
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Driving  lessons Progress ',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                '$completed / $total ($pct%)',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                  value: pct / 100.0,
                  minHeight: 8,
                  backgroundColor: AppColors.border,
                  valueColor:
                      const AlwaysStoppedAnimation(AppColors.primaryGreen))),
          if (widget.onOpenMistakeBank != null ||
              widget.onOpenQuiz != null) ...[
            const SizedBox(height: 14),
            Row(children: [
              if (widget.onOpenMistakeBank != null)
                Expanded(
                    child: OutlinedButton.icon(
                  onPressed: widget.onOpenMistakeBank,
                  icon: const Icon(Icons.menu_book_rounded, size: 18),
                  label: const Text('Mistake Bank'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryGreen,
                    side: const BorderSide(color: AppColors.border),
                  ),
                )),
              if (widget.onOpenMistakeBank != null && widget.onOpenQuiz != null)
                const SizedBox(width: 10),
              if (widget.onOpenQuiz != null)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: widget.onOpenQuiz,
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('Start Quiz'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryGreen,
                      foregroundColor: AppColors.textLight,
                    ),
                  ),
                ),
            ]),
          ]
        ]));
  }

  Widget _buildActivitySection({
    required String title,
    required IconData icon,
    required Color accentColor,
    required List items,
    required String emptyMessage,
    required String Function(Map<String, dynamic>) itemTitle,
    required String Function(Map<String, dynamic>) itemSubtitle,
  }) {
    return Container(
        decoration: _cardDecoration(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, color: accentColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              _pillTag(
                '{$items.length}',
                bg: accentColor.withValues(alpha: 0.12),
                fg: accentColor,
              )
            ]),
            const SizedBox(height: 10),
            if (items.isEmpty)
              Text(
                emptyMessage,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              )
            else
              ...items.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(itemTitle(item),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                )),
                            const SizedBox(height: 2),
                            Text(
                              itemSubtitle(item),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ]))))
          ],
        ));
  }

  @override
  Widget build(BuildContext context) {
    final appointments = _listAt('appointments', 'items');
    final violations = _listAt('traffic_violation', 'items');
    final notifications = _listAt('notification', 'items');
    return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
            title: const Text('User Dashboard'),
            backgroundColor: AppColors.surface,
            foregroundColor: AppColors.textPrimary,
            elevation: 0,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(color: AppColors.border, height: 1),
            ),
            actions: [
              IconButton(
                onPressed: _openProfileEditior,
                icon: Icon(Icons.edit_rounded),
                tooltip: 'Edit Profile',
              ),
              IconButton(
                onPressed: _loadDashboard,
                icon: Icon(Icons.refresh_rounded),
                tooltip: 'Refresh',
              ),
            ]),
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor:
                      AlwaysStoppedAnimation<Color>(AppColors.primaryGreen),
                ),
              )
            : error != null
                ? Center(
                    child: Padding(
                        padding: const EdgeInsets.all(20),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(
                            error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.error),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                              onPressed: _loadDashboard,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryGreen,
                                foregroundColor: AppColors.textLight,
                              ),
                              child: Text('Retry')),
                        ])))
                : RefreshIndicator(
                    color: AppColors.primaryGreen,
                    onRefresh: _loadDashboard,
                    child:
                        ListView(padding: const EdgeInsets.all(14), children: [
                      _buildHeaderCard(),
                      const SizedBox(height: 12),
                      _buildRoleCarandTrainerCard(),
                      const SizedBox(height: 12),
                      _buildHeaderCard(),
                      const SizedBox(height: 12),
                      _buildProgressCard(),
                      const SizedBox(height: 12),
                      _buildActivitySection(
                        title: 'Appointments',
                        icon: Icons.event_available_rounded,
                        accentColor: AppColors.primaryGreen,
                        items: appointments,
                        emptyMessage: 'No appointments scheduled.',
                        itemTitle: (a) =>
                            a['title']?.toString() ?? 'Driving Appointment',
                        itemSubtitle: (a) =>
                            '${a['scheduled_at'] ?? ''} ${a['location'] != null ? '• ${a['location']}' : ''}'
                                .trim(),
                      ),
                      const SizedBox(height: 12),
                      const SizedBox(height: 12),
                      _buildActivitySection(
                        title: 'Traffic Violations',
                        icon: Icons.report_problem_rounded,
                        accentColor: AppColors.error,
                        items: violations,
                        emptyMessage: 'No traffic violations recorded.',
                        itemTitle: (v) =>
                            v['title']?.toString() ?? 'Traffic Violation',
                        itemSubtitle: (v) =>
                            'Points: ${v['points'] ?? 0} • Fine: ${v['fine_amount'] ?? 0} • ${v['date'] ?? ''}',
                      ),
                      const SizedBox(height: 12),
                      _buildActivitySection(
                        title: 'Notifications',
                        icon: Icons.notifications_rounded,
                        accentColor: AppColors.warning,
                        items: notifications,
                        emptyMessage: 'No notifications yet.',
                        itemTitle: (n) =>
                            n['title']?.toString() ?? 'Notification',
                        itemSubtitle: (n) => n['message']?.toString() ?? '',
                      ),
                    ])));
  }
}
