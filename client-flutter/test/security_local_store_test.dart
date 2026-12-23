import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tv3_client/services/security_local_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SecurityLocalStore', () {
    test('scopes activity logs by user and can clear them', () async {
      final firstUser = SecurityLocalStore.forUser(userId: 12, email: null);
      final secondUser = SecurityLocalStore.forUser(userId: 34, email: null);

      await firstUser.recordActivity('Đã đổi tên người dùng');

      final firstLogs = await firstUser.readActivity();
      expect(firstLogs, hasLength(1));
      expect(firstLogs.single.action, 'Đã đổi tên người dùng');
      expect(firstLogs.single.device, SecurityLocalStore.currentDeviceName);
      expect(await secondUser.readActivity(), isEmpty);

      await firstUser.clearActivity();
      expect(await firstUser.readActivity(), isEmpty);
    });

    test('persists current and other login devices', () async {
      final store = SecurityLocalStore.forUser(userId: 12, email: null);
      final currentDevices = await store.readLoginDevices();
      expect(currentDevices, hasLength(1));
      expect(currentDevices.single.isCurrent, isTrue);

      await store.saveLoginDevices([
        ...currentDevices,
        LoginDevice(
          id: 'other_device',
          name: 'Chrome',
          isCurrent: false,
          lastActiveAt: DateTime(2026, 1, 1),
        ),
      ]);

      final devices = await store.readLoginDevices();
      expect(devices, hasLength(2));
      expect(devices.where((device) => device.isCurrent), hasLength(1));
      expect(devices.any((device) => device.name == 'Chrome'), isTrue);
    });

    test('verifies a salted local secret hash without storing the secret', () {
      const secret = '482915';
      final storedHash = SecurityLocalStore.createSecretHash(secret);

      expect(storedHash, isNot(equals(secret)));
      expect(SecurityLocalStore.verifySecretHash(secret, storedHash), isTrue);
      expect(SecurityLocalStore.verifySecretHash('000000', storedHash), isFalse);
    });
  });
}
