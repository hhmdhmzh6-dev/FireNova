// FireNova - main tabs and settings screens.

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart'
    show BluetoothDevice;

import 'bluetooth_link.dart';
import 'core.dart';
import 'main.dart' show LoginScreen;

// ───────────────────────── Status helper ─────────────────────────

enum Safety { offline, waiting, warming, safe, fire }

Safety safetyOf(DeviceLink l) {
  if (!l.isConnected) return Safety.offline;
  final r = l.last;
  if (r == null) return Safety.waiting;
  if (r.fire) return Safety.fire;
  if (r.warmingUp) return Safety.warming;
  return Safety.safe;
}

String fmtTime(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  final now = DateTime.now();
  final hm = '${two(t.hour)}:${two(t.minute)}';
  if (t.year == now.year && t.month == now.month && t.day == now.day) return hm;
  return '${two(t.day)}/${two(t.month)} $hm';
}

// ───────────────────────── Sensor widgets ─────────────────────────

class SensorCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const SensorCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: C.muted, fontSize: 12)),
                const SizedBox(height: 2),
                Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SensorGrid extends StatelessWidget {
  const SensorGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    return ListenableBuilder(
      listenable: DeviceLink.instance,
      builder: (context, _) {
        final r = DeviceLink.instance.last;
        final onOff = (bool v) => v ? s.t('ON', 'تشغيل') : s.t('OFF', 'إيقاف');
        return GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.9,
          children: [
            SensorCard(
              icon: Icons.cloud_outlined,
              label: s.t('Smoke / gas', 'دخان / غاز'),
              value: r == null ? '--' : '${r.smokePercent} %',
              color: (r?.smokePercent ?? 0) >= 39 ? C.amber : C.light,
            ),
            SensorCard(
              icon: Icons.local_fire_department_rounded,
              label: s.t('Flame', 'اللهب'),
              value: r == null
                  ? '--'
                  : (r.flame ? s.t('Detected', 'مكتشف') : s.t('None', 'لا يوجد')),
              color: r?.flame == true ? C.redSoft : C.green,
            ),
            SensorCard(
              icon: Icons.water_rounded,
              label: s.t('Sprinklers', 'الرشاش'),
              value: r == null ? '--' : onOff(r.pump),
              color: r?.pump == true ? C.blue : C.muted,
            ),
            SensorCard(
              icon: Icons.notifications_active_rounded,
              label: s.t('Alarm', 'الإنذار'),
              value: r == null ? '--' : onOff(r.alarm),
              color: r?.alarm == true ? C.amber : C.muted,
            ),
          ],
        );
      },
    );
  }
}

// ───────────────────────── Home tab ─────────────────────────

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    final fullName = AuthDatabase.currentUser?.fullName ?? '';
    final firstName = fullName.trim().split(' ').first;
    final d = AppData.instance;

    return ListenableBuilder(
      listenable: DeviceLink.instance,
      builder: (context, _) {
        final link = DeviceLink.instance;
        final st = safetyOf(link);
        final (color, icon, title, sub) = switch (st) {
          Safety.offline => (
              C.muted,
              Icons.bluetooth_disabled_rounded,
              s.t('Not connected', 'غير متصل'),
              s.t('Connect to your FireNova device to see live status',
                  'اتصل بجهاز FireNova لعرض الحالة اللحظية'),
            ),
          Safety.waiting => (
              C.amber,
              Icons.hourglass_top_rounded,
              s.t('Connected', 'متصل'),
              s.t('Waiting for data…', 'في انتظار البيانات…'),
            ),
          Safety.warming => (
              C.amber,
              Icons.thermostat_rounded,
              s.t('Sensors warming up', 'الحساسات تسخّن'),
              s.t('The smoke sensor needs about 20 seconds to stabilise',
                  'حساس الدخان يحتاج حوالي 20 ثانية ليستقر'),
            ),
          Safety.safe => (
              C.green,
              Icons.check_circle_rounded,
              s.t('Your home is safe', 'منزلك آمن'),
              s.t('No fire detected', 'لم يتم رصد حريق'),
            ),
          Safety.fire => (
              C.redSoft,
              Icons.local_fire_department_rounded,
              s.t('FIRE DETECTED', 'تم رصد حريق'),
              (link.last?.pump ?? false)
                  ? s.t('Sprinklers are running', 'الرشاش يعمل')
                  : s.t('Check your home now', 'تفقّد منزلك الآن'),
            ),
        };
        final package = d.packageName(s.isAr);

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ScreenHeader(
              title: '${s.t('Hello,', 'مرحباً،')} $firstName',
              subtitle: s.appTitle,
            ),
            const SizedBox(height: 20),
            GlassCard(
              padding: const EdgeInsets.all(18),
              borderColor: color.withValues(alpha: 0.6),
              child: Row(
                children: [
                  const FireShieldLogo(size: 70),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: Colors.white)),
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(icon, color: color, size: 16),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(sub,
                                  style: TextStyle(color: color, fontSize: 13)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (st == Safety.offline) ...[
              const SizedBox(height: 14),
              RedGlowButton(
                label: s.t('Connect device', 'اتصل بالجهاز'),
                icon: Icons.bluetooth_rounded,
                onTap: () => Navigator.of(context)
                    .push(smoothRoute(const DeviceConnectionScreen())),
              ),
            ],
            const SizedBox(height: 20),
            const SensorGrid(),
            const SizedBox(height: 20),
            SectionTitle(s.t('My Home', 'منزلي')),
            const SizedBox(height: 10),
            GlassCard(
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: C.red.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.home_rounded, color: C.redSoft),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(d.homeName ?? s.t('My Home', 'منزلي'),
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 16)),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(Icons.location_on_outlined,
                                size: 14, color: C.muted),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                d.address ??
                                    s.t('Add your address in Settings',
                                        'أضف عنوانك من الإعدادات'),
                                style: const TextStyle(color: C.muted, fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (package != null)
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: C.red.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: C.redSoft.withValues(alpha: 0.5)),
                      ),
                      child: Text(package,
                          style: const TextStyle(
                              color: C.redSoft,
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// ───────────────────────── Monitoring tab ─────────────────────────

class MonitoringTab extends StatelessWidget {
  const MonitoringTab({super.key});

  Future<void> _run(BuildContext context, Future<bool> Function() action) async {
    final s = AppScope.of(context).strings;
    final messenger = ScaffoldMessenger.of(context);
    if (!DeviceLink.instance.isConnected) {
      messenger.showSnackBar(SnackBar(content: Text(s.connectFirst)));
      return;
    }
    final ok = await action();
    if (!ok) {
      messenger.showSnackBar(SnackBar(
          content: Text(s.t('Command failed. Check the connection.',
              'فشل إرسال الأمر. تحقق من الاتصال.'))));
    }
  }

  Future<void> _togglePump(BuildContext context, bool on) async {
    final s = AppScope.of(context).strings;
    if (on) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1A0E10),
          title: Text(s.t('Start sprinklers', 'تشغيل الرشاش')),
          content: Text(s.t(
              'The pump will start spraying water. Make sure nothing electrical is in the spray area.',
              'ستبدأ المضخة برش المياه. تأكد أنه لا توجد أجهزة كهربائية في منطقة الرش.')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true), child: Text(s.confirm)),
          ],
        ),
      );
      if (ok != true) return;
    }
    if (!context.mounted) return;
    await _run(context, () => DeviceLink.instance.setPump(on));
  }

  Widget _tile(BuildContext context, IconData icon, String label, bool? value,
      ValueChanged<bool> onChanged) {
    final s = AppScope.of(context).strings;
    final on = value ?? false;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            Icon(icon, color: C.redSoft),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600)),
            ),
            Text(
              value == null ? '--' : (on ? s.t('ON', 'تشغيل') : s.t('OFF', 'إيقاف')),
              style: TextStyle(
                  color: on ? C.green : C.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 6),
            Switch(
              value: on,
              activeTrackColor: C.red,
              thumbColor: WidgetStateProperty.all(Colors.white),
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    return ListenableBuilder(
      listenable: DeviceLink.instance,
      builder: (context, _) {
        final link = DeviceLink.instance;
        final r = link.last;
        final values = link.recent.map((e) => e.smokePercent.toDouble()).toList();

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ScreenHeader(
              title: s.t('Live Monitoring', 'المراقبة المباشرة'),
              subtitle: link.isConnected
                  ? '${s.t('Connected to', 'متصل بـ')} ${link.deviceName ?? ''}'
                  : s.t('Not connected', 'غير متصل'),
            ),
            const SizedBox(height: 18),
            if (!link.isConnected) ...[
              RedGlowButton(
                label: s.t('Connect device', 'اتصل بالجهاز'),
                icon: Icons.bluetooth_rounded,
                onTap: () => Navigator.of(context)
                    .push(smoothRoute(const DeviceConnectionScreen())),
              ),
              const SizedBox(height: 18),
            ],
            const SensorGrid(),
            const SizedBox(height: 18),
            SectionTitle(s.t('Smoke level trend', 'منحنى مستوى الدخان'),
                subtitle: s.t('Last readings, %', 'آخر القراءات، %')),
            const SizedBox(height: 10),
            GlassCard(
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
              child: SizedBox(
                height: 150,
                width: double.infinity,
                child: values.length < 2
                    ? Center(
                        child: Text(s.t('No data yet', 'لا توجد بيانات بعد'),
                            style: const TextStyle(color: C.muted)),
                      )
                    : CustomPaint(painter: _TrendPainter(values)),
              ),
            ),
            const SizedBox(height: 24),
            SectionTitle(s.t('Manual control', 'التحكم اليدوي'),
                subtitle: s.t(
                    'The system also reacts automatically to fire',
                    'النظام يتصرف تلقائياً عند رصد الحريق')),
            const SizedBox(height: 12),
            _tile(context, Icons.shower_rounded, s.t('Sprinklers (pump)', 'الرشاش (المضخة)'),
                r?.pump, (v) => _togglePump(context, v)),
            _tile(context, Icons.notifications_active_rounded,
                s.t('Alarm buzzer', 'جرس الإنذار'), r?.alarm,
                (v) => _run(context, () => DeviceLink.instance.setAlarm(v))),
            const SizedBox(height: 4),
            Text(
              s.t(
                  'If the fire is still present, the system will switch the outputs back on automatically.',
                  'إذا كان الحريق ما زال موجوداً سيعيد النظام تشغيل المخارج تلقائياً.'),
              style: const TextStyle(color: C.muted, fontSize: 12, height: 1.4),
            ),
          ],
        );
      },
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<double> values;
  _TrendPainter(this.values);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    const minV = 0.0;
    const maxV = 100.0;
    final dx = size.width / (values.length - 1);

    final pts = <Offset>[
      for (var i = 0; i < values.length; i++)
        Offset(i * dx,
            size.height - (values[i] - minV) / (maxV - minV) * size.height),
    ];

    final grid = Paint()
      ..color = const Color(0xFF3A1519)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            C.redSoft.withValues(alpha: 0.35),
            C.redSoft.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = C.redSoft
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) => true;
}

// ───────────────────────── History tab ─────────────────────────

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  int _tab = 0; // 0 all, 1 alerts, 2 actions

  Widget _chip(String label, int i) {
    final selected = _tab == i;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? C.red : C.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: C.border),
          ),
          child: Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
        ),
      ),
    );
  }

  (IconData, String, bool) _describe(LogEvent e, AppStrings s) {
    switch (e.kind) {
      case LogKind.connected:
        return (Icons.bluetooth_connected_rounded,
            s.t('Device connected', 'تم الاتصال بالجهاز'), false);
      case LogKind.disconnected:
        return (Icons.bluetooth_disabled_rounded,
            s.t('Device disconnected', 'انقطع الاتصال بالجهاز'), false);
      case LogKind.fire:
        return (Icons.local_fire_department_rounded,
            s.t('Fire detected', 'تم رصد حريق'), true);
      case LogKind.fireCleared:
        return (Icons.check_circle_outline_rounded,
            s.t('Fire cleared', 'انتهى الخطر'), false);
      case LogKind.pumpOn:
        return (Icons.water_rounded, s.t('Sprinklers started', 'تم تشغيل الرشاش'), false);
      case LogKind.pumpOff:
        return (Icons.water_drop_outlined,
            s.t('Sprinklers stopped', 'تم إيقاف الرشاش'), false);
      case LogKind.alarmOn:
        return (Icons.notifications_active_rounded,
            s.t('Alarm on', 'تم تشغيل الإنذار'), false);
      case LogKind.alarmOff:
        return (Icons.notifications_off_outlined,
            s.t('Alarm off', 'تم إيقاف الإنذار'), false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    return ListenableBuilder(
      listenable: DeviceLink.instance,
      builder: (context, _) {
        final all = DeviceLink.instance.events.reversed.toList();
        final list = all.where((e) {
          if (_tab == 1) return e.isAlert;
          if (_tab == 2) return !e.isAlert;
          return true;
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ScreenHeader(
              title: s.t('History', 'السجل'),
              subtitle: s.t('Events since the app was opened',
                  'الأحداث منذ فتح التطبيق'),
            ),
            const SizedBox(height: 16),
            Row(children: [
              _chip(s.t('All', 'الكل'), 0),
              _chip(s.t('Alerts', 'التنبيهات'), 1),
              _chip(s.t('Actions', 'الإجراءات'), 2),
            ]),
            const SizedBox(height: 18),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Center(
                  child: Text(s.t('No events yet', 'لا توجد أحداث بعد'),
                      style: const TextStyle(color: C.muted)),
                ),
              ),
            for (final e in list)
              Builder(builder: (context) {
                final (icon, title, alert) = _describe(e, s);
                final color = alert ? C.redSoft : C.blue;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    borderColor:
                        alert ? C.red.withValues(alpha: 0.7) : C.border,
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, size: 22, color: color),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(title,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700)),
                        ),
                        Text(fmtTime(e.time),
                            style: const TextStyle(color: C.muted, fontSize: 11)),
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}

// ───────────────────────── Settings tab ─────────────────────────

class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  Widget _item(BuildContext context, IconData icon, String label, Widget page) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(smoothRoute(page)),
        child: GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Icon(icon, color: C.redSoft, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600)),
              ),
              const Icon(Icons.chevron_right, color: C.muted),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    final user = AuthDatabase.currentUser;
    final name = user?.fullName ?? '';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        ScreenHeader(
          title: s.t('Profile & Settings', 'الملف والإعدادات'),
          subtitle: s.t('Manage your account', 'إدارة حسابك'),
        ),
        const SizedBox(height: 18),
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: C.red,
                child: Text(initial,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(user?.email ?? '',
                        style: const TextStyle(color: C.muted, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _item(context, Icons.bluetooth_rounded,
            s.t('Device connection', 'الاتصال بالجهاز'), const DeviceConnectionScreen()),
        _item(context, Icons.home_rounded, s.t('Home information', 'بيانات المنزل'),
            const HomeInfoScreen()),
        _item(context, Icons.notifications_none_rounded,
            s.t('Notifications', 'الإشعارات'), const NotificationsScreen()),
        _item(context, Icons.shield_outlined,
            s.t('Security & Privacy', 'الأمان والخصوصية'), const SecurityScreen()),
        _item(context, Icons.tune_rounded, s.t('App Settings', 'إعدادات التطبيق'),
            const AppSettingsScreen()),
        _item(context, Icons.help_outline_rounded,
            s.t('Help & Support', 'المساعدة والدعم'), const HelpSupportScreen()),
        _item(context, Icons.info_outline_rounded, s.t('About App', 'عن التطبيق'),
            const AboutScreen()),
        const SizedBox(height: 10),
        RedGlowButton(
          label: s.t('Log Out', 'تسجيل الخروج'),
          icon: Icons.logout_rounded,
          onTap: () async {
            await DeviceLink.instance.disconnect();
            AuthDatabase.logout();
            if (!context.mounted) return;
            Navigator.of(context).pushAndRemoveUntil(
              smoothRoute(const LoginScreen()),
              (route) => false,
            );
          },
        ),
      ],
    );
  }
}

// ───────────────────────── Device connection ─────────────────────────

class DeviceConnectionScreen extends StatefulWidget {
  const DeviceConnectionScreen({super.key});

  @override
  State<DeviceConnectionScreen> createState() => _DeviceConnectionScreenState();
}

class _DeviceConnectionScreenState extends State<DeviceConnectionScreen> {
  List<BluetoothDevice>? _devices;
  bool _loading = false;
  String? _error;

  bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (_supported) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await DeviceLink.instance.bondedDevices();
      if (!mounted) return;
      setState(() => _devices = d);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'LOAD_FAILED');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _connect(BluetoothDevice d) async {
    final s = AppScope.of(context).strings;
    final messenger = ScaffoldMessenger.of(context);
    await DeviceLink.instance.connect(d);
    if (!mounted) return;
    if (DeviceLink.instance.lastError != null) {
      messenger.showSnackBar(SnackBar(
          content: Text(s.t(
              'Could not connect. Make sure the device is powered and in range.',
              'تعذر الاتصال. تأكد أن الجهاز يعمل وفي المدى.'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    return ListenableBuilder(
      listenable: DeviceLink.instance,
      builder: (context, _) {
        final link = DeviceLink.instance;
        return SubPage(
          title: s.t('Device connection', 'الاتصال بالجهاز'),
          children: [
            GlassCard(
              borderColor: (link.isConnected ? C.green : C.border)
                  .withValues(alpha: 0.6),
              child: Row(
                children: [
                  Icon(
                    link.isConnected
                        ? Icons.bluetooth_connected_rounded
                        : Icons.bluetooth_disabled_rounded,
                    color: link.isConnected ? C.green : C.muted,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      switch (link.state) {
                        LinkState.connected =>
                          '${s.t('Connected to', 'متصل بـ')} ${link.deviceName ?? ''}',
                        LinkState.connecting => s.t('Connecting…', 'جارٍ الاتصال…'),
                        LinkState.disconnected => s.t('Not connected', 'غير متصل'),
                      },
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (link.isConnected)
                    TextButton(
                      onPressed: () => link.disconnect(),
                      child: Text(s.t('Disconnect', 'قطع الاتصال'),
                          style: const TextStyle(color: C.redSoft)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (!_supported)
              GlassCard(
                child: Text(
                  s.t(
                      'Bluetooth connection to the HC-06 module works on Android only.',
                      'الاتصال ببلوتوث HC-06 يعمل على أندرويد فقط.'),
                  style: const TextStyle(color: C.light, height: 1.5),
                ),
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: SectionTitle(s.t('Paired devices', 'الأجهزة المقترنة'),
                        subtitle: s.t(
                            'Pair the HC-06 first in your phone Bluetooth settings (default PIN 1234)',
                            'اقرن HC-06 أولاً من إعدادات بلوتوث الهاتف (الرمز الافتراضي 1234)')),
                  ),
                  IconButton(
                    onPressed: _loading ? null : _load,
                    icon: const Icon(Icons.refresh_rounded, color: C.redSoft),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator(color: C.red)),
                ),
              if (_error != null)
                Text(
                  s.t('Could not read paired devices. Allow Bluetooth permission and try again.',
                      'تعذر قراءة الأجهزة المقترنة. اسمح بصلاحية البلوتوث وحاول مجدداً.'),
                  style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 13),
                ),
              if (!_loading && _devices != null && _devices!.isEmpty)
                Text(s.t('No paired devices found.', 'لا توجد أجهزة مقترنة.'),
                    style: const TextStyle(color: C.muted)),
              for (final d in _devices ?? <BluetoothDevice>[])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    child: Row(
                      children: [
                        const Icon(Icons.bluetooth_rounded, color: C.redSoft),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(d.name ?? s.t('Unknown', 'غير معروف'),
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700)),
                              Text(d.address,
                                  textDirection: TextDirection.ltr,
                                  style: const TextStyle(
                                      color: C.muted, fontSize: 12)),
                            ],
                          ),
                        ),
                        if (link.deviceAddress == d.address && link.isConnected)
                          const Icon(Icons.check_circle_rounded, color: C.green)
                        else
                          TextButton(
                            onPressed: link.state == LinkState.connecting
                                ? null
                                : () => _connect(d),
                            child: Text(s.t('Connect', 'اتصال'),
                                style: const TextStyle(color: C.redSoft)),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

// ───────────────────────── Home information ─────────────────────────

class HomeInfoScreen extends StatefulWidget {
  const HomeInfoScreen({super.key});

  @override
  State<HomeInfoScreen> createState() => _HomeInfoScreenState();
}

class _HomeInfoScreenState extends State<HomeInfoScreen> {
  final _d = AppData.instance;
  late final _name = TextEditingController(text: _d.homeName ?? '');
  late final _address = TextEditingController(text: _d.address ?? '');
  late final _area =
      TextEditingController(text: _d.area == null ? '' : _d.area.toString());
  late final _phone = TextEditingController(text: _d.emergencyPhone ?? '');

  String? _clean(TextEditingController c) {
    final v = c.text.trim();
    return v.isEmpty ? null : v;
  }

  Future<void> _save() async {
    final s = AppScope.of(context).strings;
    final messenger = ScaffoldMessenger.of(context);
    _d.homeName = _clean(_name);
    _d.address = _clean(_address);
    _d.area = double.tryParse(_area.text.trim());
    _d.emergencyPhone = _clean(_phone);
    await _d.save();
    messenger.showSnackBar(SnackBar(content: Text(s.t('Saved', 'تم الحفظ'))));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _area.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    return SubPage(
      title: s.t('Home information', 'بيانات المنزل'),
      children: [
        DarkInputField(
            controller: _name,
            hint: s.t('Home name', 'اسم المنزل'),
            prefixIcon: Icons.home_rounded),
        const SizedBox(height: 12),
        DarkInputField(
            controller: _address,
            hint: s.t('Address', 'العنوان'),
            prefixIcon: Icons.location_on_outlined),
        const SizedBox(height: 12),
        DarkInputField(
            controller: _area,
            hint: s.t('Area (m²)', 'المساحة (م²)'),
            prefixIcon: Icons.square_foot_rounded,
            keyboardType: const TextInputType.numberWithOptions(decimal: true)),
        const SizedBox(height: 8),
        Text(
          s.t('The area decides your package: Basic up to 60 m², Standard up to 120 m², Large up to 250 m², Commercial above.',
              'المساحة تحدد الباقة: أساسية حتى 60 م²، قياسية حتى 120 م²، كبيرة حتى 250 م²، تجارية أعلى من ذلك.'),
          style: const TextStyle(color: C.muted, fontSize: 12, height: 1.4),
        ),
        const SizedBox(height: 12),
        DarkInputField(
            controller: _phone,
            hint: s.t('Emergency contact', 'رقم الطوارئ'),
            prefixIcon: Icons.phone_in_talk_outlined,
            keyboardType: TextInputType.phone),
        const SizedBox(height: 24),
        RedGlowButton(label: s.save, onTap: _save),
      ],
    );
  }
}

// ───────────────────────── Notifications ─────────────────────────

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _d = AppData.instance;

  void _set(VoidCallback change) {
    setState(change);
    _d.save();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    return SubPage(
      title: s.t('Notifications', 'الإشعارات'),
      children: [
        SwitchRow(
          icon: Icons.local_fire_department_rounded,
          label: s.t('Fire alert pop-up', 'نافذة تنبيه الحريق'),
          value: _d.alertDialog,
          onChanged: (v) => _set(() => _d.alertDialog = v),
        ),
        SwitchRow(
          icon: Icons.volume_up_rounded,
          label: s.t('Sound', 'الصوت'),
          value: _d.sound,
          onChanged: (v) => _set(() => _d.sound = v),
        ),
        SwitchRow(
          icon: Icons.vibration_rounded,
          label: s.t('Vibration', 'الاهتزاز'),
          value: _d.vibration,
          onChanged: (v) => _set(() => _d.vibration = v),
        ),
        const SizedBox(height: 8),
        GlassCard(
          child: Text(
            s.t(
                'Alerts appear while the app is open and connected to the device. Push notifications when the app is closed will come with the Cloud version.',
                'تظهر التنبيهات أثناء فتح التطبيق واتصاله بالجهاز. إشعارات الهاتف عند إغلاق التطبيق ستتوفر مع نسخة Cloud.'),
            style: const TextStyle(color: C.light, height: 1.5, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── Security & privacy ─────────────────────────

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  String? _error;

  Future<void> _change() async {
    final s = AppScope.of(context).strings;
    final messenger = ScaffoldMessenger.of(context);
    String? error;
    if (_current.text.isEmpty || _new.text.isEmpty || _confirm.text.isEmpty) {
      error = s.fillAll;
    } else if (_new.text.length < 8) {
      error = s.passwordShort;
    } else if (_new.text != _confirm.text) {
      error = s.passwordMismatch;
    } else if (_new.text == _current.text) {
      error = s.t('New password must be different',
          'كلمة المرور الجديدة يجب أن تختلف عن الحالية');
    } else if (await AuthDatabase.changePassword(_current.text, _new.text) != null) {
      error = s.t('Current password is incorrect', 'كلمة المرور الحالية غير صحيحة');
    }
    if (!mounted) return;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    messenger.showSnackBar(
        SnackBar(content: Text(s.t('Password updated', 'تم تحديث كلمة المرور'))));
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Widget _info(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: C.redSoft, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: C.muted, fontSize: 11)),
                Text(value,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    final user = AuthDatabase.currentUser;
    return SubPage(
      title: s.t('Security & Privacy', 'الأمان والخصوصية'),
      children: [
        SectionTitle(s.t('Account details', 'بيانات الحساب')),
        const SizedBox(height: 10),
        GlassCard(
          child: Column(
            children: [
              _info(Icons.person_outline_rounded, s.fullNameHint, user?.fullName ?? '-'),
              _info(Icons.mail_outline_rounded, s.emailHint, user?.email ?? '-'),
              _info(Icons.phone_outlined, s.phoneHint, user?.phone ?? '-'),
            ],
          ),
        ),
        const SizedBox(height: 22),
        SectionTitle(s.t('Change password', 'تغيير كلمة المرور')),
        const SizedBox(height: 10),
        DarkInputField(
          controller: _current,
          hint: s.t('Current password', 'كلمة المرور الحالية'),
          prefixIcon: Icons.lock_outline_rounded,
          obscureText: _obscure,
          suffixIcon: IconButton(
            icon: Icon(
              _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
              color: C.light,
              size: 20,
            ),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        ),
        const SizedBox(height: 12),
        DarkInputField(
            controller: _new,
            hint: s.t('New password', 'كلمة المرور الجديدة'),
            prefixIcon: Icons.lock_reset_rounded,
            obscureText: _obscure),
        const SizedBox(height: 12),
        DarkInputField(
            controller: _confirm,
            hint: s.confirmPasswordHint,
            prefixIcon: Icons.lock_reset_rounded,
            obscureText: _obscure),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!,
              style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 13)),
        ],
        const SizedBox(height: 20),
        RedGlowButton(
            label: s.t('Update Password', 'تحديث كلمة المرور'), onTap: _change),
      ],
    );
  }
}

// ───────────────────────── App settings ─────────────────────────

class AppSettingsScreen extends StatelessWidget {
  const AppSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.strings;
    return SubPage(
      title: s.t('App Settings', 'إعدادات التطبيق'),
      children: [
        SectionTitle(s.t('Language', 'اللغة')),
        const SizedBox(height: 10),
        Segmented(
          labels: const ['English', 'العربية'],
          selected: scope.isAr ? 1 : 0,
          onSelect: (i) {
            if ((i == 1) != scope.isAr) scope.toggleLanguage();
          },
        ),
      ],
    );
  }
}

// ───────────────────────── Help & support ─────────────────────────

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  Widget _copyTile(BuildContext context, IconData icon, String label, String value) {
    final s = AppScope.of(context).strings;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: () async {
          final messenger = ScaffoldMessenger.of(context);
          await Clipboard.setData(ClipboardData(text: value));
          messenger.showSnackBar(SnackBar(content: Text(s.t('Copied', 'تم النسخ'))));
        },
        child: GlassCard(
          child: Row(
            children: [
              Icon(icon, color: C.redSoft),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(color: C.muted, fontSize: 12)),
                    Text(value,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const Icon(Icons.copy_rounded, size: 18, color: C.muted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _faq(BuildContext context, String q, String a) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            iconColor: C.redSoft,
            collapsedIconColor: C.muted,
            tilePadding: const EdgeInsets.symmetric(horizontal: 14),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            title: Text(q,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
            children: [Text(a, style: const TextStyle(color: C.light, height: 1.4))],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    final phone = AppData.instance.emergencyPhone;
    return SubPage(
      title: s.t('Help & Support', 'المساعدة والدعم'),
      children: [
        SectionTitle(s.t('Emergency numbers', 'أرقام الطوارئ'),
            subtitle: s.t('Tap to copy', 'اضغط للنسخ')),
        const SizedBox(height: 10),
        _copyTile(context, Icons.local_fire_department_rounded,
            s.t('Civil Protection / Fire', 'الحماية المدنية / الإطفاء'), '180'),
        _copyTile(context, Icons.local_hospital_rounded, s.t('Ambulance', 'الإسعاف'), '123'),
        _copyTile(context, Icons.local_police_rounded, s.t('Police', 'الشرطة'), '122'),
        if (phone != null)
          _copyTile(context, Icons.phone_in_talk_outlined,
              s.t('My emergency contact', 'رقم الطوارئ الخاص بي'), phone),
        const SizedBox(height: 14),
        SectionTitle(s.t('FAQ', 'الأسئلة الشائعة')),
        const SizedBox(height: 10),
        _faq(
          context,
          s.t('How do I connect the device?', 'كيف أتصل بالجهاز؟'),
          s.t('Pair the HC-06 module in your phone Bluetooth settings (PIN 1234), then open Settings > Device connection and tap Connect.',
              'اقرن موديول HC-06 من إعدادات بلوتوث الهاتف (الرمز 1234)، ثم افتح الإعدادات > الاتصال بالجهاز واضغط اتصال.'),
        ),
        _faq(
          context,
          s.t('How do I start the sprinklers manually?', 'كيف أشغّل الرشاش يدوياً؟'),
          s.t('Open Monitoring, switch on Sprinklers and confirm. The system also starts them automatically when fire is detected.',
              'افتح تبويب المراقبة، فعّل الرشاش وأكّد. كما يعمل تلقائياً عند رصد الحريق.'),
        ),
        _faq(
          context,
          s.t('Why does the smoke sensor need time at start?', 'لماذا يحتاج حساس الدخان وقتاً عند التشغيل؟'),
          s.t('The MQ-2 sensor has a heater that needs about 20 seconds to stabilise. Fire detection starts after that.',
              'حساس MQ-2 به سخان يحتاج حوالي 20 ثانية ليستقر، ويبدأ رصد الحريق بعد ذلك.'),
        ),
        _faq(
          context,
          s.t('Will I get alerts when the app is closed?', 'هل أستلم تنبيهات والتطبيق مغلق؟'),
          s.t('Not in this version. The device still reacts on its own (alarm and sprinklers). Remote alerts will come with the Cloud version.',
              'ليس في هذه النسخة. الجهاز يتصرف بنفسه (إنذار ورشاش). التنبيهات عن بعد ستتوفر مع نسخة Cloud.'),
        ),
      ],
    );
  }
}

// ───────────────────────── About ─────────────────────────

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  Widget _feature(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        child: Row(
          children: [
            Icon(icon, color: C.redSoft),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).strings;
    return SubPage(
      title: s.t('About App', 'عن التطبيق'),
      children: [
        const Center(child: FireShieldLogo(size: 96)),
        const SizedBox(height: 16),
        const Center(
          child: Text('FireNova',
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
        ),
        const SizedBox(height: 2),
        Center(
          child: Text('Smart Fire Protection System',
              style: const TextStyle(color: C.light)),
        ),
        const SizedBox(height: 4),
        Center(
          child: Text('${s.t('Prototype version', 'نسخة تجريبية')} 1.0.0',
              style: const TextStyle(color: C.muted)),
        ),
        const SizedBox(height: 16),
        Text(
          s.t('A home fire detection and suppression prototype built by students of the Faculty of Engineering, Innovation University. It is a prototype and not a certified safety device.',
              'نموذج أولي لاكتشاف وإطفاء الحرائق المنزلية من تنفيذ طلاب كلية الهندسة، جامعة الابتكار. هذا نموذج تجريبي وليس جهاز أمان معتمداً.'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: C.light, height: 1.5),
        ),
        const SizedBox(height: 22),
        _feature(Icons.sensors_rounded,
            s.t('Live smoke and flame monitoring', 'مراقبة لحظية للدخان واللهب')),
        _feature(Icons.water_rounded,
            s.t('Automatic and manual sprinklers', 'رشاش تلقائي ويدوي')),
        _feature(Icons.bluetooth_rounded,
            s.t('Bluetooth link (HC-06)', 'اتصال بلوتوث (HC-06)')),
        _feature(Icons.translate_rounded,
            s.t('English & Arabic', 'العربية والإنجليزية')),
        const SizedBox(height: 14),
        const Center(
          child: Text('© 2026 FireNova',
              style: TextStyle(color: Color(0xFF6E6264), fontSize: 12)),
        ),
      ],
    );
  }
}
