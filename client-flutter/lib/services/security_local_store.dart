import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SecurityActivity {
  final DateTime timestamp;
  final String action;
  final String device;

  const SecurityActivity({
    required this.timestamp,
    required this.action,
    required this.device,
  });

  Map<String, dynamic> toJson() => {
    'timestamp': timestamp.toIso8601String(),
    'action': action,
    'device': device,
  };

  factory SecurityActivity.fromJson(Map<String, dynamic> json) {
    return SecurityActivity(
      timestamp:
          DateTime.tryParse(json['timestamp']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      action: json['action']?.toString() ?? '',
      device: json['device']?.toString() ?? 'Thiết bị hiện tại',
    );
  }
}

class LoginDevice {
  final String id;
  final String name;
  final bool isCurrent;
  final DateTime lastActiveAt;

  const LoginDevice({
    required this.id,
    required this.name,
    required this.isCurrent,
    required this.lastActiveAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'isCurrent': isCurrent,
    'lastActiveAt': lastActiveAt.toIso8601String(),
  };

  factory LoginDevice.fromJson(Map<String, dynamic> json) {
    return LoginDevice(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Thiết bị',
      isCurrent: json['isCurrent'] == true,
      lastActiveAt:
          DateTime.tryParse(json['lastActiveAt']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

class SecurityLocalStore {
  static const currentDeviceId = 'current_android_device';
  static const currentDeviceName = 'Samsung Galaxy S10+';

  final String scope;

  SecurityLocalStore.forUser({required int userId, required String? email})
    : scope = userId > 0
          ? userId.toString()
          : (email?.trim().toLowerCase().replaceAll(
                  RegExp(r'[^a-z0-9._-]'),
                  '_',
                ) ??
                'guest');

  String key(String name) => '${name}_$scope';

  Future<void> recordActivity(String action) async {
    final preferences = await SharedPreferences.getInstance();
    final logs = await readActivity();
    logs.insert(
      0,
      SecurityActivity(
        timestamp: DateTime.now(),
        action: action,
        device: currentDeviceName,
      ),
    );
    final saved = await preferences.setStringList(
      key('security_logs'),
      logs
          .take(100)
          .map((event) => jsonEncode(event.toJson()))
          .toList(),
    );
    if (!saved) throw StateError('Không lưu được nhật ký bảo mật.');
  }

  Future<List<SecurityActivity>> readActivity() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getStringList(key('security_logs'));
    if (stored != null) {
      return stored
          .map(_decodeActivity)
          .whereType<SecurityActivity>()
          .toList();
    }

    final legacy = [
      ...?preferences.getStringList('security_activity_$scope'),
      ...?preferences.getStringList('security_logs'),
    ];
    final migrated = <SecurityActivity>[];
    for (final entry in legacy) {
      final separator = entry.indexOf(' · ');
      if (separator <= 0) continue;
      final timestamp = DateTime.tryParse(entry.substring(0, separator));
      final action = entry.substring(separator + 3).trim();
      if (timestamp == null || action.isEmpty) continue;
      migrated.add(
        SecurityActivity(
          timestamp: timestamp,
          action: action,
          device: currentDeviceName,
        ),
      );
    }
    if (migrated.isNotEmpty) {
      await preferences.setStringList(
        key('security_logs'),
        migrated
            .take(100)
            .map((event) => jsonEncode(event.toJson()))
            .toList(),
      );
    }
    return migrated;
  }

  Future<void> clearActivity() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setStringList(key('security_logs'), []);
    if (!saved) throw StateError('Không thể xóa nhật ký bảo mật.');
  }

  Future<List<LoginDevice>> readLoginDevices() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(key('login_devices'));
    final devices = <LoginDevice>[];
    if (raw != null) {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        devices.addAll(
          decoded.whereType<Map>().map(
            (item) => LoginDevice.fromJson(Map<String, dynamic>.from(item)),
          ),
        );
      }
    }

    final otherDevices = devices.where((device) {
      return device.id != currentDeviceId;
    }).map((device) {
      return LoginDevice(
        id: device.id,
        name: device.name,
        isCurrent: false,
        lastActiveAt: device.lastActiveAt,
      );
    }).toList();
    devices
      ..clear()
      ..addAll(otherDevices);
    final currentDevice = LoginDevice(
      id: currentDeviceId,
      name: currentDeviceName,
      isCurrent: true,
      lastActiveAt: DateTime.now(),
    );
    devices.insert(0, currentDevice);
    await saveLoginDevices(devices);
    return devices;
  }

  Future<void> saveLoginDevices(List<LoginDevice> devices) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      key('login_devices'),
      jsonEncode(devices.map((device) => device.toJson()).toList()),
    );
    if (!saved) throw StateError('Không lưu được danh sách thiết bị.');
  }

  static String createSecretHash(String secret) {
    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256));
    final saltHex = salt.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    final digest = sha256.convert(utf8.encode('$saltHex:$secret'));
    return '$saltHex:${digest.toString()}';
  }

  static bool verifySecretHash(String secret, String storedHash) {
    final separator = storedHash.indexOf(':');
    if (separator <= 0 || separator == storedHash.length - 1) return false;
    final salt = storedHash.substring(0, separator);
    final expected = storedHash.substring(separator + 1);
    final actual = sha256.convert(utf8.encode('$salt:$secret')).toString();
    if (expected.length != actual.length) return false;
    var difference = 0;
    for (var index = 0; index < expected.length; index++) {
      difference |= expected.codeUnitAt(index) ^ actual.codeUnitAt(index);
    }
    return difference == 0;
  }

  SecurityActivity? _decodeActivity(String value) {
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map) {
        return SecurityActivity.fromJson(Map<String, dynamic>.from(decoded));
      }
    } on FormatException {
      final separator = value.indexOf(' · ');
      if (separator <= 0) return null;
      final timestamp = DateTime.tryParse(value.substring(0, separator));
      if (timestamp == null) return null;
      return SecurityActivity(
        timestamp: timestamp,
        action: value.substring(separator + 3),
        device: currentDeviceName,
      );
    }
    return null;
  }
}
