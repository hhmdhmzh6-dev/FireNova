// FireNova - shared building blocks: palette, settings, local auth, strings, widgets.

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math' as math;

// ───────────────────────── Palette ─────────────────────────

class C {
  static const red = Color(0xFFE51D26);
  static const redSoft = Color(0xFFFF4B52);
  static const muted = Color(0xFF9A8E90);
  static const light = Color(0xFFB8AEB0);
  static const green = Color(0xFF2ED47A);
  static const amber = Color(0xFFFFB020);
  static const blue = Color(0xFF4DA3FF);
  static const card = Color(0xFF140C0E);
  static const border = Color(0xFF4A1D22);
}

// ───────────────────────── Settings (persisted) ─────────────────────────

class AppData {
  AppData._();
  static final AppData instance = AppData._();

  SharedPreferences? _p;

  String? homeName;
  String? address;
  String? emergencyPhone;
  double? area;
  bool alertDialog = true;
  bool sound = true;
  bool vibration = true;
  bool arabic = false;

  Future<void> load() async {
    final p = _p = await SharedPreferences.getInstance();
    homeName = p.getString('homeName');
    address = p.getString('address');
    emergencyPhone = p.getString('emergencyPhone');
    area = p.getDouble('area');
    alertDialog = p.getBool('alertDialog') ?? true;
    sound = p.getBool('sound') ?? true;
    vibration = p.getBool('vibration') ?? true;
    arabic = p.getBool('arabic') ?? false;
  }

  Future<void> save() async {
    final p = _p;
    if (p == null) return;
    Future<void> str(String k, String? v) async {
      if (v == null) {
        await p.remove(k);
      } else {
        await p.setString(k, v);
      }
    }

    await str('homeName', homeName);
    await str('address', address);
    await str('emergencyPhone', emergencyPhone);
    if (area == null) {
      await p.remove('area');
    } else {
      await p.setDouble('area', area!);
    }
    await p.setBool('alertDialog', alertDialog);
    await p.setBool('sound', sound);
    await p.setBool('vibration', vibration);
    await p.setBool('arabic', arabic);
  }

  /// Package category used in the business model (by floor area).
  String? packageName(bool isAr) {
    final a = area;
    if (a == null || a <= 0) return null;
    if (a <= 60) return isAr ? 'أساسية' : 'Basic';
    if (a <= 120) return isAr ? 'قياسية' : 'Standard';
    if (a <= 250) return isAr ? 'كبيرة' : 'Large';
    return isAr ? 'تجارية' : 'Commercial';
  }
}

// ───────────────────────── Local auth (prototype) ─────────────────────────
// Accounts are stored on this phone only, with a salted, iterated SHA-256 hash.
// This is fine for a prototype. A real product needs a server (e.g. Firebase Auth).

class UserAccount {
  final String fullName;
  final String email;
  final String phone;
  final String salt;
  final String hash;
  final String role;

  const UserAccount({
    required this.fullName,
    required this.email,
    required this.phone,
    required this.salt,
    required this.hash,
    this.role = 'Home Owner',
  });

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'salt': salt,
        'hash': hash,
        'role': role,
      };

  factory UserAccount.fromJson(Map<String, dynamic> j) => UserAccount(
        fullName: j['fullName'] as String,
        email: j['email'] as String,
        phone: j['phone'] as String,
        salt: j['salt'] as String,
        hash: j['hash'] as String,
        role: (j['role'] as String?) ?? 'Home Owner',
      );
}

class AuthDatabase {
  static final List<UserAccount> _users = [];
  static UserAccount? currentUser;
  static SharedPreferences? _prefs;
  static int _failed = 0;
  static DateTime? _lockedUntil;

  static Future<void> load() async {
    final p = _prefs = await SharedPreferences.getInstance();
    final raw = p.getString('users');
    _users.clear();
    if (raw == null) return;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      for (final e in list) {
        _users.add(UserAccount.fromJson(e as Map<String, dynamic>));
      }
    } catch (_) {
      _users.clear();
    }
  }

  static Future<void> _persist() async {
    await _prefs?.setString(
        'users', jsonEncode(_users.map((u) => u.toJson()).toList()));
  }

  static String _newSalt() {
    final r = math.Random.secure();
    return base64Url.encode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  static String _hash(String password, String salt) {
    List<int> data = utf8.encode('$salt:$password');
    for (var i = 0; i < 5000; i++) {
      data = sha256.convert(data).bytes;
    }
    return base64.encode(data);
  }

  static String? get rememberedEmail => _prefs?.getString('rememberEmail');

  static Future<void> setRemembered(String? email) async {
    if (email == null) {
      await _prefs?.remove('rememberEmail');
    } else {
      await _prefs?.setString('rememberEmail', email);
    }
  }

  static bool emailExists(String email) {
    final e = email.trim().toLowerCase();
    return _users.any((u) => u.email == e);
  }

  /// Returns null on success, otherwise 'INVALID' or 'LOCKED'.
  static String? login(String email, String password) {
    final now = DateTime.now();
    if (_lockedUntil != null && now.isBefore(_lockedUntil!)) return 'LOCKED';
    final e = email.trim().toLowerCase();
    for (final u in _users) {
      if (u.email == e && u.hash == _hash(password, u.salt)) {
        _failed = 0;
        currentUser = u;
        return null;
      }
    }
    _failed++;
    if (_failed >= 5) {
      _failed = 0;
      _lockedUntil = now.add(const Duration(seconds: 30));
    }
    return 'INVALID';
  }

  /// Returns null on success, or 'EMAIL_EXISTS'.
  static Future<String?> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    final e = email.trim().toLowerCase();
    if (emailExists(e)) return 'EMAIL_EXISTS';
    final salt = _newSalt();
    final account = UserAccount(
      fullName: fullName.trim(),
      email: e,
      phone: phone.trim(),
      salt: salt,
      hash: _hash(password, salt),
    );
    _users.add(account);
    currentUser = account;
    await _persist();
    return null;
  }

  /// Returns null on success, or 'NO_USER' / 'WRONG_PASSWORD'.
  static Future<String?> changePassword(String current, String next) async {
    final user = currentUser;
    if (user == null) return 'NO_USER';
    if (user.hash != _hash(current, user.salt)) return 'WRONG_PASSWORD';
    final salt = _newSalt();
    final updated = UserAccount(
      fullName: user.fullName,
      email: user.email,
      phone: user.phone,
      salt: salt,
      hash: _hash(next, salt),
      role: user.role,
    );
    final i = _users.indexOf(user);
    if (i >= 0) _users[i] = updated;
    currentUser = updated;
    await _persist();
    return null;
  }

  static void logout() {
    currentUser = null;
  }
}

// ───────────────────────── Strings ─────────────────────────

class AppStrings {
  final bool isAr;
  const AppStrings(this.isAr);

  String t(String en, String ar) => isAr ? ar : en;

  String get appName => 'FireNova';
  String get appTitle => t('FireNova · Smart Fire Protection System',
      'FireNova · نظام الحماية الذكي من الحرائق');
  String get tagline => 'Smart Fire Protection System';

  String get emailHint => t('Email Address', 'البريد الإلكتروني');
  String get passwordHint => t('Password', 'كلمة المرور');
  String get confirmPasswordHint =>
      t('Confirm Password', 'تأكيد كلمة المرور');
  String get fullNameHint => t('Full Name', 'الاسم الكامل');
  String get phoneHint => t('Phone Number', 'رقم الهاتف');
  String get login => t('Login', 'تسجيل الدخول');
  String get signUp => t('Sign Up', 'إنشاء حساب');
  String get fillAll => t('Please fill in all fields', 'من فضلك املأ كل الحقول');
  String get invalidEmail => t('Invalid email address', 'بريد إلكتروني غير صالح');
  String get passwordShort => t('Password must be at least 8 characters',
      'كلمة المرور يجب ألا تقل عن 8 أحرف');
  String get passwordMismatch =>
      t('Passwords do not match', 'كلمتا المرور غير متطابقتين');
  String get cancel => t('Cancel', 'إلغاء');
  String get confirm => t('Confirm', 'تأكيد');
  String get comingSoon => t('Coming soon', 'قريباً');
  String get save => t('Save', 'حفظ');
  String get connectFirst => t('Connect to the device first',
      'اتصل بالجهاز أولاً');
}

// ───────────────────────── App scope (language) ─────────────────────────

class AppScope extends InheritedWidget {
  final bool isAr;
  final VoidCallback toggleLanguage;

  const AppScope({
    super.key,
    required this.isAr,
    required this.toggleLanguage,
    required super.child,
  });

  AppStrings get strings => AppStrings(isAr);

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope found in context');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => isAr != oldWidget.isAr;
}

Route<T> smoothRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0.08, 0), end: Offset.zero)
              .animate(curved),
          child: child,
        ),
      );
    },
  );
}

// ───────────────────────── Shared widgets ─────────────────────────

class LanguageSwitchButton extends StatelessWidget {
  const LanguageSwitchButton({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return GestureDetector(
      onTap: scope.toggleLanguage,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF180D10).withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: const Color(0xFFFF2E38).withValues(alpha: 0.65), width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.translate_rounded, size: 16, color: C.redSoft),
            const SizedBox(width: 5),
            Text(
              scope.isAr ? 'EN' : 'عربي',
              style: const TextStyle(
                  color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class FireShieldLogo extends StatelessWidget {
  final double size;
  const FireShieldLogo({super.key, this.size = 86});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF1F29).withValues(alpha: 0.45),
            blurRadius: 24,
            spreadRadius: 2,
          ),
        ],
      ),
      child: CustomPaint(painter: _FireShieldPainter()),
    );
  }
}

class _FireShieldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Rect.fromLTWH(0, 0, w, h);

    final shield = Path()
      ..moveTo(w * 0.5, h * 0.06)
      ..quadraticBezierTo(w * 0.82, h * 0.14, w * 0.86, h * 0.22)
      ..cubicTo(w * 0.88, h * 0.56, w * 0.72, h * 0.80, w * 0.5, h * 0.95)
      ..cubicTo(w * 0.28, h * 0.80, w * 0.12, h * 0.56, w * 0.14, h * 0.22)
      ..quadraticBezierTo(w * 0.18, h * 0.14, w * 0.5, h * 0.06)
      ..close();

    canvas.drawPath(
      shield,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF280B0E), Color(0xFF0D0506)],
        ).createShader(rect),
    );
    canvas.drawPath(
      shield,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.045
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF5A5F), Color(0xFFB80F18)],
        ).createShader(rect),
    );

    final flame = Path()
      ..moveTo(w * 0.50, h * 0.24)
      ..cubicTo(w * 0.65, h * 0.36, w * 0.72, h * 0.52, w * 0.62, h * 0.68)
      ..cubicTo(w * 0.57, h * 0.76, w * 0.43, h * 0.76, w * 0.38, h * 0.67)
      ..cubicTo(w * 0.32, h * 0.56, w * 0.38, h * 0.44, w * 0.44, h * 0.39)
      ..cubicTo(w * 0.43, h * 0.46, w * 0.46, h * 0.50, w * 0.49, h * 0.47)
      ..cubicTo(w * 0.52, h * 0.42, w * 0.49, h * 0.31, w * 0.50, h * 0.24)
      ..close();
    canvas.drawPath(
      flame,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFF6B4A), Color(0xFFD9111A)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class RedGlowButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final double height;
  final bool enabled;

  const RedGlowButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.height = 52,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              colors: [Color(0xFF960A12), Color(0xFFE61B24), Color(0xFF960A12)],
            ),
            border: Border.all(
                color: const Color(0xFFFF5A62).withValues(alpha: 0.7), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF1B24).withValues(alpha: 0.42),
                blurRadius: 18,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, color: Colors.white, size: 20),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DarkInputField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData prefixIcon;
  final bool obscureText;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;

  const DarkInputField({
    super.key,
    required this.controller,
    required this.hint,
    required this.prefixIcon,
    this.obscureText = false,
    this.suffixIcon,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF140D0F).withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: const Color(0xFF5A2328).withValues(alpha: 0.75), width: 1),
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: C.muted, fontSize: 14),
          prefixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 14),
              Icon(prefixIcon, color: C.light, size: 20),
              const SizedBox(width: 10),
              Container(width: 1.2, height: 22, color: const Color(0xFF7D2228)),
              const SizedBox(width: 10),
            ],
          ),
          suffixIcon: suffixIcon,
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
        ),
      ),
    );
  }
}

const _bgGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF2B080A), Color(0xFF0E0506), Color(0xFF1A0507)],
);

class AuthBackground extends StatelessWidget {
  final Widget child;
  const AuthBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: _bgGradient),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: child,
          ),
        ),
      ),
    );
  }
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color borderColor;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderColor = C.border,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: child,
    );
  }
}

class ScreenHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  const ScreenHeader({super.key, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
              const SizedBox(height: 4),
              Text(subtitle,
                  style: const TextStyle(color: C.muted, fontSize: 13)),
            ],
          ),
        ),
        const LanguageSwitchButton(),
      ],
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  const SectionTitle(this.title, {super.key, this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(
                fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(subtitle!, style: const TextStyle(color: C.muted, fontSize: 12)),
        ],
      ],
    );
  }
}

class SubPage extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const SubPage({super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: _bgGradient),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Colors.white),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                  ),
                  const LanguageSwitchButton(),
                ],
              ),
              const SizedBox(height: 18),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

class SwitchRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const SwitchRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          children: [
            Icon(icon, color: C.redSoft, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600)),
            ),
            Switch(
              value: value,
              activeTrackColor: C.red,
              thumbColor: WidgetStateProperty.all(Colors.white),
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class Segmented extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  const Segmented({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: GestureDetector(
              onTap: () => onSelect(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: i == selected ? C.red : C.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: C.border),
                ),
                child: Text(labels[i],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
      ],
    );
  }
}
