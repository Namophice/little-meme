import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/settings/presentation/theme_color_picker.dart';
import 'package:prism_ui/prism_ui.dart' show NavigationDock, TextField;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pump_prism_app.dart';

/// 主题色预设切换测试（T-V06）：8 色即点即用、持久化、无自定义入口。
void main() {
  const viewSize = Size(400, 800);

  /// 色板内当前选中的选项（其余组件可能也有 selected 语义，故限定范围）。
  Finder selectedOption() => find.descendant(
    of: find.byType(ThemeColorPicker),
    matching: find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.selected == true,
    ),
  );

  String? selectedLabel(WidgetTester tester) {
    final semantics = tester.widget<Semantics>(selectedOption());
    return semantics.properties.label;
  }

  Future<SharedPreferences> openSettings(WidgetTester tester) async {
    final preferences = await pumpPrismApp(tester, viewSize: viewSize);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationDock),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();
    return preferences;
  }

  testWidgets('settings shows the 8 presets with sky selected', (
    tester,
  ) async {
    await openSettings(tester);

    for (final name in ['暖橙', '樱粉', '莓红', '琥珀', '薄荷', '天青', '鸢尾', '石墨']) {
      expect(find.text(name), findsOneWidget, reason: '色板应包含“$name”');
    }
    expect(selectedLabel(tester), '天青');
  });

  testWidgets('selecting a preset applies and persists immediately', (
    tester,
  ) async {
    final preferences = await openSettings(tester);

    await tester.ensureVisible(find.text('樱粉'));
    await tester.tap(find.text('樱粉'));
    await tester.pumpAndSettle();

    expect(selectedLabel(tester), '樱粉');
    expect(preferences.getString('settings.theme_color'), 'sakura');
  });

  testWidgets('selected theme color survives a restart', (tester) async {
    await pumpPrismApp(
      tester,
      initialValues: {
        'settings.locale': 'zh',
        'onboarding.completed': true,
        'settings.theme_color': 'sky',
      },
      viewSize: viewSize,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationDock),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();

    expect(selectedLabel(tester), '天青');
  });

  testWidgets('no custom color entry is offered', (tester) async {
    await openSettings(tester);

    // 无 RGB/HEX 输入入口（D-V05）。
    expect(
      find.descendant(
        of: find.byType(ThemeColorPicker),
        matching: find.byType(TextField),
      ),
      findsNothing,
    );
  });

  testWidgets('桌面宽屏下 8 个主题色选项同一行排列且等宽（AC-V20-02）', (tester) async {
    const wideSize = Size(800, 900);
    await pumpPrismApp(tester, viewSize: wideSize);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationDock),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();

    final picker = find.byType(ThemeColorPicker);
    expect(picker, findsOneWidget);

    final options = find.descendant(
      of: picker,
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.button == true,
      ),
    );
    expect(options, findsNWidgets(8));

    final rects = [
      for (var i = 0; i < 8; i++) tester.getRect(options.at(i)),
    ];
    final firstTop = rects.first.top;
    final firstCenterY = rects.first.center.dy;
    final firstWidth = rects.first.width;

    for (final rect in rects) {
      expect(rect.top, closeTo(firstTop, 0.01));
      expect(rect.center.dy, closeTo(firstCenterY, 0.01));
      expect(rect.width, closeTo(firstWidth, 0.01));
      expect(rect.height, greaterThanOrEqualTo(44));
    }

    // 宽屏下色块保持上限 44 dp。
    final swatches = find.descendant(
      of: picker,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
      ),
    );
    expect(swatches, findsNWidgets(8));
    for (var i = 0; i < 8; i++) {
      expect(tester.getSize(swatches.at(i)).width, closeTo(44, 0.01));
      expect(tester.getSize(swatches.at(i)).height, closeTo(44, 0.01));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('360 dp 窄屏下 8 个主题色仍单行等宽、列高 ≥ 44 且无溢出（AC-V20-02 / R-V20-01）', (
    tester,
  ) async {
    const narrowSize = Size(360, 800);
    await pumpPrismApp(tester, viewSize: narrowSize);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationDock),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();

    final picker = find.byType(ThemeColorPicker);
    await tester.ensureVisible(picker);
    await tester.pumpAndSettle();

    final options = find.descendant(
      of: picker,
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.button == true,
      ),
    );
    expect(options, findsNWidgets(8));

    final rects = [
      for (var i = 0; i < 8; i++) tester.getRect(options.at(i)),
    ];
    final firstTop = rects.first.top;
    final firstCenterY = rects.first.center.dy;
    final firstWidth = rects.first.width;

    for (final rect in rects) {
      expect(rect.top, closeTo(firstTop, 0.01));
      expect(rect.center.dy, closeTo(firstCenterY, 0.01));
      expect(rect.width, closeTo(firstWidth, 0.01));
      expect(rect.height, greaterThanOrEqualTo(44));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('360 dp 窄屏下主题色色块直径在 [24, 44) 区间（R-V20-01）', (tester) async {
    await pumpPrismApp(tester, viewSize: const Size(360, 800));
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationDock),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();

    final picker = find.byType(ThemeColorPicker);
    await tester.ensureVisible(picker);
    await tester.pumpAndSettle();

    final swatches = find.descendant(
      of: picker,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
      ),
    );
    expect(swatches, findsNWidgets(8));
    for (var i = 0; i < 8; i++) {
      final size = tester.getSize(swatches.at(i));
      expect(size.width, greaterThanOrEqualTo(24));
      expect(size.width, lessThan(44));
      expect(size.height, closeTo(size.width, 0.01));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('360 dp 英文长标签下 8 个主题色仍同行等高且无溢出（AC-V20-02）', (tester) async {
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'en', 'onboarding.completed': true},
      viewSize: const Size(360, 800),
    );
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationDock),
        matching: find.text('Settings'),
      ),
    );
    await tester.pumpAndSettle();

    final picker = find.byType(ThemeColorPicker);
    await tester.ensureVisible(picker);
    await tester.pumpAndSettle();

    final options = find.descendant(
      of: picker,
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.button == true,
      ),
    );
    expect(options, findsNWidgets(8));

    final rects = [
      for (var i = 0; i < 8; i++) tester.getRect(options.at(i)),
    ];
    for (final rect in rects) {
      expect(rect.top, closeTo(rects.first.top, 0.01));
      expect(rect.center.dy, closeTo(rects.first.center.dy, 0.01));
      expect(rect.width, closeTo(rects.first.width, 0.01));
      expect(rect.height, greaterThanOrEqualTo(44));
    }
    expect(tester.takeException(), isNull);
  });
}
