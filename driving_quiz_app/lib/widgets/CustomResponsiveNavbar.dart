import 'package:driving_quiz_app/widgets/AppColors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class CustomResponsiveNavbar extends StatefulWidget
    implements PreferredSizeWidget {
  const CustomResponsiveNavbar({Key? key}) : super(key: key);

  @override
  State<CustomResponsiveNavbar> createState() => _CustomResponsiveNavbarState();

  @override
  Size get preferredSize => const Size.fromHeight(70.0);
}

class _CustomResponsiveNavbarState extends State<CustomResponsiveNavbar> {
  final _storage = const FlutterSecureStorage();
  bool _isLoggedIn = false;
  bool _hasProfile = false;
  String _userRole = '';
  String _userName = '';

  @override
  void initState() {
    super.initState();
    _loadAuthStatus();
  }

  Future<void> _loadAuthStatus() async {
    String? token = await _storage.read(key: 'auth_token');
    String? role = await _storage.read(key: 'user_role');
    String? name = await _storage.read(key: 'user_name');
    String? hasProfile = await _storage.read(key: 'has_profile');

    if (token != null) {
      setState(() {
        _isLoggedIn = true;
        _userRole = role ?? 'guest';
        _userName = name ?? '';
        _hasProfile = hasProfile == 'true';
      });
    }
  }

  Future<void> logOut() async {
    await _storage.delete(key: 'auth_token');
    await _storage.delete(key: 'user_role');
    await _storage.delete(key: 'user_name');
    await _storage.delete(key: 'has_profile');
    setState(() {
      _isLoggedIn = false;
      _hasProfile = false;
      _userRole = '';
      _userName = '';
    });
    if (mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
    }
  }

  Widget _buildProfileAvatarWithPlus() {
    return InkWell(
      onTap: () {
        Navigator.pushNamed(context, '/user/profile');
      },
      customBorder: const CircleBorder(),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: Colors.green[50],
            child: const Icon(
              Icons.person_outline,
              color: AppColors.primaryGreen,
              size: 20,
            ),
          ),
          if (!_hasProfile)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 15,
                height: 15,
                decoration: BoxDecoration(
                  color: AppColors.primaryGreen,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: const Icon(
                  Icons.add,
                  size: 10,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    bool isDesktop = screenWidth > 900;

    return AppBar(
      backgroundColor: Colors.white,
      elevation: 1,
      automaticallyImplyLeading: false,
      title: Row(
        children: [
          const Icon(Icons.directions_car,
              color: AppColors.primaryGreen, size: 28),
          const SizedBox(width: 8),
          const Text(
            'موقعي',
            style: TextStyle(
              color: AppColors.deepForest,
              fontWeight: FontWeight.bold,
              fontSize: 22,
              fontFamily: 'Tajawal',
            ),
          ),
          if (_isLoggedIn) ...[
            const SizedBox(width: 8),
            _buildProfileAvatarWithPlus(),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: _userRole == 'admin' ? Colors.red[50] : Colors.green[50],
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                _userRole == 'admin' ? 'مسؤول' : 'زائر مسجل',
                style: TextStyle(
                  color: _userRole == 'admin'
                      ? Colors.red[700]
                      : AppColors.primaryGreen,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ]
        ],
      ),
      actions: isDesktop
          ? [Row(children: _buildNavbarItems(isMobile: false))]
          : [
              IconButton(
                icon: const Icon(Icons.menu,
                    color: AppColors.deepForest, size: 28),
                onPressed: () => Scaffold.of(context).openEndDrawer(),
              ),
              const SizedBox(width: 10),
            ],
    );
  }

  List<Widget> _buildNavbarItems({required bool isMobile}) {
    List<Widget> items = [];

    items.add(_buildItem('الرئيسية',
        icon: Icons.home_outlined, isMobile: isMobile, onTap: () {
      Navigator.pushNamed(context, '/');
    }));

    if (!_isLoggedIn) {
      items.add(_buildItem('تسجيل الدخول',
          icon: Icons.login_outlined, isMobile: isMobile, onTap: () {
        Navigator.pushNamed(context, '/login');
      }));
      items.add(_buildItem('إنشاء حساب',
          icon: Icons.person_add_alt_outlined, isMobile: isMobile, onTap: () {
        Navigator.pushNamed(context, '/signup');
      }));
    } else {
      items.add(_buildItem('تسجيل الخروج',
          icon: Icons.logout_outlined,
          isMobile: isMobile,
          textColor: Colors.redAccent,
          onTap: logOut));
    }

    return items;
  }

  Widget _buildItem(String title,
      {required IconData icon,
      required bool isMobile,
      Color? textColor,
      VoidCallback? onTap}) {
    if (isMobile) {
      return ListTile(
        leading: Icon(icon, color: textColor ?? AppColors.deepForest),
        title: Text(
          title,
          style: TextStyle(
            color: textColor ?? AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w500,
            fontFamily: 'Tajawal',
          ),
        ),
        onTap: () {
          Navigator.pop(context);
          if (onTap != null) onTap();
        },
      );
    } else {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6.0),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
            child: Text(
              title,
              style: TextStyle(
                color: textColor ?? AppColors.deepForest,
                fontWeight: FontWeight.bold,
                fontSize: 15,
                fontFamily: 'Tajawal',
              ),
            ),
          ),
        ),
      );
    }
  }
}