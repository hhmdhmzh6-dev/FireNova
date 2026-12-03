// FireNova - HC-06 Bluetooth link.
// HC-06 is Bluetooth Classic (SPP), not BLE, so this uses flutter_bluetooth_serial.
// Android only. The phone must be paired with the HC-06 first (default PIN 1234).

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:permission_handler/permission_handler.dart';

enum LinkState { disconnected, connecting, connected }

enum LogKind {
  connected,
  disconnected,
  fire,
  fireCleared,
  pumpOn,
  pumpOff,
  alarmOn,
  alarmOff,
}

class LogEvent {
  final LogKind kind;
  final DateTime time;
  const LogEvent(this.kind, this.time);
  bool get isAlert => kind == LogKind.fire;
}

/// One status line from the Arduino:
/// S,<smoke 0-1023>,<flame>,<fire>,<pump>,<alarm>,<warmup>
class SensorReading {
  final int smoke;
  final bool flame;
  final bool fire;
  final bool pump;
  final bool alarm;
  final bool warmingUp;
  final DateTime time;

  const SensorReading({
    required this.smoke,
    required this.flame,
    required this.fire,
    required this.pump,
    required this.alarm,
    required this.warmingUp,
    required this.time,
  });

  int get smokePercent => (smoke * 100 / 1023).round().clamp(0, 100);

  static SensorReading? parse(String line) {
    final p = line.trim().split(',');
    if (p.length != 7 || p[0] != 'S') return null;
    final smoke = int.tryParse(p[1]);
    if (smoke == null || smoke < 0 || smoke > 1023) return null;
    bool b(String v) => v.trim() == '1';
    return SensorReading(
      smoke: smoke,
      flame: b(p[2]),
      fire: b(p[3]),
      pump: b(p[4]),
      alarm: b(p[5]),
      warmingUp: b(p[6]),
      time: DateTime.now(),
    );
  }
}

class DeviceLink extends ChangeNotifier {
  DeviceLink._();
  static final DeviceLink instance = DeviceLink._();

  LinkState state = LinkState.disconnected;
  SensorReading? last;
  String? deviceName;
  String? deviceAddress;
  String? lastError;

  /// Latest readings (max 60) for the trend chart.
  final List<SensorReading> recent = [];

  /// Event log, oldest first (max 100). Kept in memory only.
  final List<LogEvent> events = [];

  BluetoothConnection? _conn;
  StreamSubscription<Uint8List>? _sub;
  final StringBuffer _buf = StringBuffer();

  bool get isConnected => state == LinkState.connected;

  void _addEvent(LogKind kind) {
    events.add(LogEvent(kind, DateTime.now()));
    if (events.length > 100) events.removeAt(0);
  }

  Future<void> _ensurePermissions() async {
    // Required on Android 12+. Older versions simply ignore these.
    await [Permission.bluetoothConnect, Permission.bluetoothScan].request();
  }

  Future<List<BluetoothDevice>> bondedDevices() async {
    await _ensurePermissions();
    final bt = FlutterBluetoothSerial.instance;
    final enabled = await bt.isEnabled ?? false;
    if (!enabled) await bt.requestEnable();
    return bt.getBondedDevices();
  }

  Future<void> connect(BluetoothDevice device) async {
    if (state == LinkState.connecting) return;
    await disconnect(silent: true);
    state = LinkState.connecting;
    lastError = null;
    deviceName = device.name ?? device.address;
    deviceAddress = device.address;
    notifyListeners();
    try {
      final conn = await BluetoothConnection.toAddress(device.address)
          .timeout(const Duration(seconds: 15));
      _conn = conn;
      _buf.clear();
      _sub = conn.input?.listen(
        _onData,
        onDone: _onLost,
        onError: (_) => _onLost(),
      );
      state = LinkState.connected;
      _addEvent(LogKind.connected);
    } catch (_) {
      state = LinkState.disconnected;
      lastError = 'CONNECT_FAILED';
      deviceName = null;
      deviceAddress = null;
    }
    notifyListeners();
  }

  Future<void> disconnect({bool silent = false}) async {
    await _sub?.cancel();
    _sub = null;
    try {
      await _conn?.close();
    } catch (_) {}
    _conn = null;
    final wasConnected = state == LinkState.connected;
    state = LinkState.disconnected;
    last = null;
    deviceName = null;
    deviceAddress = null;
    if (wasConnected && !silent) _addEvent(LogKind.disconnected);
    notifyListeners();
  }

  void _onLost() {
    if (state != LinkState.connected) return;
    _sub?.cancel();
    _sub = null;
    _conn = null;
    state = LinkState.disconnected;
    last = null;
    deviceName = null;
    deviceAddress = null;
    _addEvent(LogKind.disconnected);
    notifyListeners();
  }

  void _onData(Uint8List data) {
    _buf.write(utf8.decode(data, allowMalformed: true));
    var s = _buf.toString();
    var idx = s.indexOf('\n');
    while (idx >= 0) {
      _handleLine(s.substring(0, idx));
      s = s.substring(idx + 1);
      idx = s.indexOf('\n');
    }
    _buf.clear();
    if (s.length < 256) _buf.write(s); // drop garbage if no newline ever arrives
  }

  void _handleLine(String line) {
    final r = SensorReading.parse(line);
    if (r == null) return;
    final prev = last;
    if (prev != null) {
      if (r.fire && !prev.fire) _addEvent(LogKind.fire);
      if (!r.fire && prev.fire) _addEvent(LogKind.fireCleared);
      if (r.pump != prev.pump) {
        _addEvent(r.pump ? LogKind.pumpOn : LogKind.pumpOff);
      }
      if (r.alarm != prev.alarm) {
        _addEvent(r.alarm ? LogKind.alarmOn : LogKind.alarmOff);
      }
    } else if (r.fire) {
      _addEvent(LogKind.fire);
    }
    last = r;
    recent.add(r);
    if (recent.length > 60) recent.removeAt(0);
    notifyListeners();
  }

  /// Commands: P1/P0 (pump), B1/B0 (buzzer). Returns false if not sent.
  Future<bool> send(String cmd) async {
    final c = _conn;
    if (c == null || !c.isConnected) return false;
    try {
      c.output.add(Uint8List.fromList(utf8.encode('$cmd\n')));
      await c.output.allSent;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> setPump(bool on) => send(on ? 'P1' : 'P0');
  Future<bool> setAlarm(bool on) => send(on ? 'B1' : 'B0');
}
