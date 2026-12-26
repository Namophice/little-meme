import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' show NavigationDock;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pump_prism_app.dart';
import '../support/takeout_test_fakes.dart';

/// 设置页快捷键录制与托盘开关（FR-M4-02 / FR-M4-05，take-out AC-M4-02）。
void main() {
  late FakeHotkeyService hotkey;

  setUp(() {
    hotkey = FakeHotkeyService();
  });

  Future<SharedPreferences> pumpSettings(WidgetTester tester) async {
    // 快捷键分区仅桌面显示（D-UX37）；widget 测试默认 Android，需切到 Windows。
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    // ListView 惰性构建：默认 800×600 下快捷键分区不挂载，加高视口。
    final preferences = await pumpPrismApp(
      tester,
      hotkey: hotkey,
      viewSize: const Size(800, 2400),
    );
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationDock),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();
    return preferences;
  }

  Future<void> pressCombo(WidgetTester tester, List<LogicalKeyboardKey> keys) async {
    for (final key in keys) {
      await tester.sendKeyDownEvent(key);
    }
    for (final key in keys.reversed) {
      await tester.sendKeyUpEvent(key);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('设置页显示当前快捷键、录制与恢复默认入口', (tester) async {
    await pumpSettings(tester);

    await tester.ensureVisible(find.text('录制'));
    await tester.pumpAndSettle();
    expect(find.text('Ctrl + Shift + M'), findsOneWidget);
    expect(find.text('录制'), findsOneWidget);
    expect(find.text('恢复默认'), findsOneWidget);
  });

  testWidgets('录制改键成功：对话框捕获组合并持久化（AC-M4-02）', (tester) async {
    final preferences = await pumpSettings(tester);

    await tester.ensureVisible(find.text('录制'));
    await tester.tap(find.text('录制'));
    await tester.pumpAndSettle();

    expect(find.text('录制快捷键'), findsOneWidget);
    await pressCombo(tester, [
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.altLeft,
      LogicalKeyboardKey.keyP,
    ]);
    expect(find.text('Ctrl + Alt + P'), findsOneWidget);

    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(find.text('Ctrl + Alt + P'), findsOneWidget);
    expect(preferences.getString('settings.hotkey_combo'), 'ctrl+alt+p');
    expect(hotkey.activeCombo?.serialized, 'ctrl+alt+p');
  });

  testWidgets('纯修饰键不接受；无修饰键给提示；Esc 取消', (tester) async {
    final preferences = await pumpSettings(tester);

    await tester.ensureVisible(find.text('录制'));
    await tester.tap(find.text('录制'));
    await tester.pumpAndSettle();

    // 纯修饰键：继续等待主键。
    await pressCombo(tester, [LogicalKeyboardKey.controlLeft]);
    expect(find.text('等待按键…'), findsOneWidget);
    expect(find.text('请搭配 Ctrl / Alt / Shift 修饰键'), findsNothing);

    // 无修饰键主键：提示需要修饰键，不捕获。
    await pressCombo(tester, [LogicalKeyboardKey.keyM]);
    expect(find.text('等待按键…'), findsOneWidget);
    expect(find.text('请搭配 Ctrl / Alt / Shift 修饰键'), findsOneWidget);

    // Esc（无修饰键）取消对话框，偏好不变。
    await pressCombo(tester, [LogicalKeyboardKey.escape]);
    expect(find.text('录制快捷键'), findsNothing);
    expect(preferences.getString('settings.hotkey_combo'), isNull);
  });

  testWidgets('新键被占用：提示被占用且旧键继续生效（AC-M4-02）', (tester) async {
    hotkey.conflictCombos = {'ctrl+alt+p'};
    final preferences = await pumpSettings(tester);

    await tester.ensureVisible(find.text('录制'));
    await tester.tap(find.text('录制'));
    await tester.pumpAndSettle();
    await pressCombo(tester, [
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.altLeft,
      LogicalKeyboardKey.keyP,
    ]);
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(find.text('快捷键被占用，请更换'), findsWidgets);
    expect(preferences.getString('settings.hotkey_combo'), isNull);
  });

  testWidgets('恢复默认：写回 Ctrl+Shift+M', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final preferences = await pumpPrismApp(
      tester,
      initialValues: {
        'settings.locale': 'zh',
        'onboarding.completed': true,
        'settings.hotkey_combo': 'ctrl+alt+p',
      },
      hotkey: hotkey,
      viewSize: const Size(800, 2400),
    );
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationDock),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('恢复默认'));
    await tester.tap(find.text('恢复默认'));
    await tester.pumpAndSettle();

    expect(preferences.getString('settings.hotkey_combo'), 'ctrl+shift+m');
    expect(hotkey.activeCombo?.serialized, 'ctrl+shift+m');
  });
}
