// FireNova - Smart Fire Protection System (prototype app)
// Files: main.dart (app + auth + shell), core.dart (shared), tabs.dart (screens),
//        bluetooth_link.dart (HC-06 link).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bluetooth_link.dart';
import 'core.dart';
import 'tabs.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppData.instance.load();
  await AuthDatabase.load();
  runApp(const FireNovaApp());
}

class FireNovaApp extends StatefulWidget {
  const FireNovaApp({super.key});

  @override
  State<FireNovaApp> createState() => _FireNovaAppState();
}

class _FireNovaAppState extends State<FireNovaApp> {
  bool _isAr = AppData.instance.arabic;

  void _toggleLanguage() {
    setState(() => _isAr = !_isAr);
    AppData.instance.arabic = _isAr;
    AppData.instance.save();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      isAr: _isAr,
      toggleLanguage: _toggleLanguage,
      child: MaterialApp(
        title: 'FireNova',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF090506),
          colorScheme: const ColorScheme.dark(
            primary: C.red,
            secondary: Color(0xFFFF4D32),
            surface: C.card,
          ),
        ),
        builder: (context, child) => Directionality(
          textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const LoginScreen(),
      ),
    );
  }
}

// ───────────────────────── Login ─────────────────────────

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final TextEditingController _email =
      TextEditingController(text: AuthDatabase.rememberedEmail ?? '');
  final _password = TextEditingController();
  late bool _remember = AuthDatabase.rememberedEmail != null;
  bool _obscure = true;
  String? _error;

  Future<void> _login() async {
    final s = AppScope.of(context).strings;
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = s.fillAll);
      return;
    }
    final result = AuthDatabase.login(_email.text, _password.text);
    if (result == null) {
      await AuthDatabase.setRemembered(
          _remember ? _email.text.trim().toLowerCase() : null);
      if (!mounted) return;
      Navigator.of(context)
          .pushReplacement(smoothRoute(const MainShellScreen()));
    } else {
      setState(() {
        _error = result == 'LOCKED'
            ? s.t('Too many attempts. Try again in 30 seconds.',
                'محاولات كثيرة. حاول بعد 30 ثانية.')
            : s.t('Invalid email or password', 'البريد الإلكتروني أو كلمة المرور غير صحيحة');
      });
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    return AuthBackground(
      child: Column(
        children: [
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: LanguageSwitchButton(),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              const FireShieldLogo(size: 74),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'FireNova\n${s.t('Smart Fire Protection', 'الحماية الذكية من الحرائق')}',
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                      color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 36),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(s.t('Login to your account', 'سجّل الدخول إلى حسابك'),
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.white)),
          ),
          const SizedBox(height: 16),
          DarkInputField(
            controller: _email,
            hint: s.emailHint,
            prefixIcon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 12),
          DarkInputField(
            controller: _password,
            hint: s.passwordHint,
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: _obscure,
            suffixIcon: IconButton(
              icon: Icon(
                _obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: C.light,
                size: 20,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Checkbox(
                value: _remember,
                activeColor: C.red,
                onChanged: (v) => setState(() => _remember = v ?? false),
              ),
              Text(s.t('Remember my email', 'تذكّر بريدي'),
                  style: const TextStyle(color: C.light, fontSize: 13)),
              const Spacer(),
              TextButton(
                onPressed: () => Navigator.of(context)
                    .push(smoothRoute(const ForgotPasswordScreen())),
                child: Text(s.t('Forgot Password?', 'نسيت كلمة المرور؟'),
                    style: const TextStyle(color: C.redSoft, fontSize: 13)),
              ),
            ],
          ),
          if (_error != null) ...[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(_error!,
                  style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 13)),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
          RedGlowButton(label: s.login, onTap: _login),
          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(child: Divider(color: Color(0xFF3A1519))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(s.t('or', 'أو'),
                    style: const TextStyle(color: C.muted)),
              ),
              const Expanded(child: Divider(color: Color(0xFF3A1519))),
            ],
          ),
          const SizedBox(height: 18),
          GestureDetector(
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                  content: Text(
                      '${s.t('Google sign-in', 'الدخول بـ Google')}: ${s.comingSoon}')),
            ),
            child: Opacity(
              opacity: 0.6,
              child: Container(
                height: 52,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: Colors.white24),
                  color: const Color(0xFF140D0F),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('G',
                        style: TextStyle(
                            color: Color(0xFFFF6B4A),
                            fontSize: 20,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(width: 10),
                    Text(s.t('Continue with Google', 'المتابعة باستخدام Google'),
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(s.t("Don't have an account? ", 'ليس لديك حساب؟ '),
                  style: const TextStyle(color: C.light)),
              GestureDetector(
                onTap: () => Navigator.of(context)
                    .push(smoothRoute(const RegisterScreen())),
                child: Text(s.signUp,
                    style: const TextStyle(
                        color: C.redSoft, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            s.t('Prototype version · accounts are stored on this phone only',
                'نسخة تجريبية · الحسابات محفوظة على هذا الهاتف فقط'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF6E6264), fontSize: 11),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Register ─────────────────────────

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  String? _error;

  Future<void> _submit() async {
    final s = AppScope.of(context).strings;
    final name = _name.text.trim();
    final email = _email.text.trim();
    final phone = _phone.text.trim();

    String? error;
    if (name.isEmpty || email.isEmpty || phone.isEmpty || _password.text.isEmpty) {
      error = s.fillAll;
    } else if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      error = s.invalidEmail;
    } else if (_password.text.length < 8) {
      error = s.passwordShort;
    } else if (_password.text != _confirm.text) {
      error = s.passwordMismatch;
    } else {
      final result = await AuthDatabase.register(
        fullName: name,
        email: email,
        phone: phone,
        password: _password.text,
      );
      if (result == 'EMAIL_EXISTS') {
        error = s.t('This email is already registered', 'هذا البريد مسجّل بالفعل');
      }
    }
    if (!mounted) return;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      smoothRoute(const MainShellScreen()),
      (route) => false,
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    return AuthBackground(
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              ),
              const Spacer(),
              const LanguageSwitchButton(),
            ],
          ),
          const SizedBox(height: 8),
          const FireShieldLogo(size: 68),
          const SizedBox(height: 16),
          Text(s.t('Create Account', 'إنشاء حساب'),
              style: const TextStyle(
                  fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 6),
          Text(s.t('Join FireNova', 'انضم إلى FireNova'),
              style: const TextStyle(color: C.muted)),
          const SizedBox(height: 24),
          DarkInputField(
              controller: _name,
              hint: s.fullNameHint,
              prefixIcon: Icons.person_outline_rounded),
          const SizedBox(height: 12),
          DarkInputField(
              controller: _email,
              hint: s.emailHint,
              prefixIcon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress),
          const SizedBox(height: 12),
          DarkInputField(
              controller: _phone,
              hint: s.phoneHint,
              prefixIcon: Icons.phone_outlined,
              keyboardType: TextInputType.phone),
          const SizedBox(height: 12),
          DarkInputField(
            controller: _password,
            hint: s.passwordHint,
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: _obscure,
            suffixIcon: IconButton(
              icon: Icon(
                _obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: C.light,
                size: 20,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          const SizedBox(height: 12),
          DarkInputField(
              controller: _confirm,
              hint: s.confirmPasswordHint,
              prefixIcon: Icons.lock_reset_rounded,
              obscureText: _obscure),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(_error!,
                  style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 13)),
            ),
          ],
          const SizedBox(height: 22),
          RedGlowButton(label: s.signUp, onTap: _submit),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(s.t('Already have an account? ', 'لديك حساب بالفعل؟ '),
                  style: const TextStyle(color: C.light)),
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Text(s.login,
                    style: const TextStyle(
                        color: C.redSoft, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Forgot password ─────────────────────────

class ForgotPasswordScreen extends StatelessWidget {
  const ForgotPasswordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    return AuthBackground(
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              ),
              const Spacer(),
              const LanguageSwitchButton(),
            ],
          ),
          const SizedBox(height: 30),
          const FireShieldLogo(size: 80),
          const SizedBox(height: 24),
          Text(s.t('Reset Password', 'إعادة تعيين كلمة المرور'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 14),
          GlassCard(
            child: Text(
              s.t(
                'This prototype stores accounts on this phone only, so passwords cannot be reset by email yet. Email reset will come with the Cloud version. Until then, create a new account or use Settings > Security to change your password while logged in.',
                'هذه النسخة التجريبية تحفظ الحسابات على هذا الهاتف فقط، لذلك لا يمكن استعادة كلمة المرور بالبريد حالياً. ستتوفر الاستعادة مع نسخة Cloud. حتى ذلك الحين أنشئ حساباً جديداً أو غيّر كلمة المرور من الإعدادات > الأمان بعد الدخول.',
              ),
              style: const TextStyle(color: C.light, height: 1.5),
            ),
          ),
          const SizedBox(height: 22),
          RedGlowButton(
            label: s.t('Back to Login', 'العودة لتسجيل الدخول'),
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Main shell ─────────────────────────

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _index = 0;
  bool _wasFire = false;
  final _link = DeviceLink.instance;

  static const List<Widget> _pages = [
    HomeTab(),
    MonitoringTab(),
    HistoryTab(),
    SettingsTab(),
  ];

  @override
  void initState() {
    super.initState();
    _link.addListener(_onLink);
  }

  @override
  void dispose() {
    _link.removeListener(_onLink);
    super.dispose();
  }

  void _onLink() {
    final fire = _link.last?.fire ?? false;
    if (fire && !_wasFire) _fireAlert();
    _wasFire = fire;
  }

  Future<void> _fireAlert() async {
    final d = AppData.instance;
    if (d.sound) {
      try {
        SystemSound.play(SystemSoundType.alert);
      } catch (_) {}
    }
    if (d.vibration) {
      for (var i = 0; i < 3; i++) {
        HapticFeedback.heavyImpact();
        await Future<void>.delayed(const Duration(milliseconds: 350));
      }
    }
    if (!mounted || !d.alertDialog) return;
    final s = AppScope.of(context).strings;
    final r = _link.last;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A0E10),
        title: Row(
          children: [
            const Icon(Icons.local_fire_department_rounded,
                color: C.redSoft, size: 28),
            const SizedBox(width: 8),
            Expanded(
              child: Text(s.t('FIRE DETECTED', 'تم رصد حريق'),
                  style: const TextStyle(
                      color: C.redSoft, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
        content: Text(
          '${s.t('Smoke level', 'مستوى الدخان')}: ${r?.smokePercent ?? '--'} %\n'
          '${s.t('Flame', 'اللهب')}: ${r?.flame == true ? s.t('Detected', 'مكتشف') : s.t('None', 'لا يوجد')}\n'
          '${s.t('Sprinklers', 'الرشاش')}: ${r?.pump == true ? s.t('Running', 'يعمل') : s.t('Off', 'متوقف')}\n\n'
          '${s.t('Civil Protection', 'الحماية المدنية')}: 180',
          style: const TextStyle(height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.t('OK', 'حسناً')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    return Scaffold(
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: KeyedSubtree(key: ValueKey(_index), child: _pages[_index]),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFF3A1519))),
        ),
        child: BottomNavigationBar(
          currentIndex: _index,
          onTap: (i) => setState(() => _index = i),
          type: BottomNavigationBarType.fixed,
          backgroundColor: const Color(0xFF0F0809),
          selectedItemColor: C.redSoft,
          unselectedItemColor: const Color(0xFF8A7E80),
          elevation: 0,
          items: [
            BottomNavigationBarItem(
                icon: const Icon(Icons.home_rounded), label: s.t('Home', 'الرئيسية')),
            BottomNavigationBarItem(
                icon: const Icon(Icons.sensors_rounded),
                label: s.t('Monitoring', 'المراقبة')),
            BottomNavigationBarItem(
                icon: const Icon(Icons.history_rounded), label: s.t('History', 'السجل')),
            BottomNavigationBarItem(
                icon: const Icon(Icons.settings_rounded),
                label: s.t('Settings', 'الإعدادات')),
          ],
        ),
      ),
    );
  }
}
