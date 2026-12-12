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

  testWidgets('settings shows the 8 presets with warm orange selected', (
    tester,
  ) async {
    await openSettings(tester);

    for (final name in ['暖橙', '樱粉', '莓红', '琥珀', '薄荷', '天青', '鸢尾', '石墨']) {
      expect(find.text(name), findsOneWidget, reason: '色板应包含“$name”');
    }
    expect(selectedLabel(tester), '暖橙');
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
}
