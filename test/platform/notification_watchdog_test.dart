import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/platform/notification_service.dart';
import 'package:little_meme/platform/notification_watchdog.dart';

class _FakeNotificationService implements NotificationService {
  bool active = true;
  final List<bool> syncCalls = [];

  @override
  bool get isSupported => true;

  @override
  Future<bool> isActive() async => active;

  @override
  Future<bool> sync(bool enabled) async {
    syncCalls.add(enabled);
    active = true;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('checkNow：通知缺失时重建 ongoing 通知', () async {
    final fake = _FakeNotificationService()..active = false;
    final watchdog = NotificationWatchdog(service: fake);

    await watchdog.checkNow();

    expect(fake.syncCalls, [true]);
  });

  test('checkNow：通知存在时不重建', () async {
    final fake = _FakeNotificationService()..active = true;
    final watchdog = NotificationWatchdog(service: fake);

    await watchdog.checkNow();

    expect(fake.syncCalls, isEmpty);
  });

  test('start / stop 生命周期', () {
    final fake = _FakeNotificationService();
    final watchdog = NotificationWatchdog(service: fake);

    expect(watchdog.isRunning, isFalse);
    watchdog.start();
    expect(watchdog.isRunning, isTrue);
    watchdog.stop();
    expect(watchdog.isRunning, isFalse);
  });
}
