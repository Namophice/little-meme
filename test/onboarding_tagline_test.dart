import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/l10n/generated/app_localizations.dart';
import 'package:little_meme/app/shell/grouped_sidebar.dart';
import 'package:little_meme/features/settings/presentation/settings_page.dart';

import 'support/pump_prism_app.dart';

/// 品牌标语统一测试（FR-TL-01 / AC-TL-01–02 / AC-TL-04–05 / D-TL-01–03）。
void main() {
  const tallViewport = Size(1400, 900);

  testWidgets('中文引导页展示纯文本新标语，不含旧标语与 emoji 图标（AC-TL-01 / AC-TL-04）', (
    tester,
  ) async {
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: tallViewport,
    );

    const expected = '开源、免费、跨平台的表情包管理器';
    expect(find.text(expected), findsOneWidget);
    expect(find.text('本地优先的开源表情包管理器'), findsNothing);
    expect(find.text('一个本地优先的开源表情包管理器'), findsNothing);
    expect(find.text('😗$expected✨'), findsNothing);
    expect(find.textContaining('😗'), findsNothing);
    expect(find.textContaining('✨'), findsNothing);

    final textWidget = tester.widget<Text>(find.text(expected));
    expect(textWidget.data, expected);
    expect(textWidget.data, isNot(contains('😗')));
    expect(textWidget.data, isNot(contains('✨')));
  });

  testWidgets('英文引导页展示纯文本新标语，不含旧标语与 emoji 图标（AC-TL-02 / AC-TL-04）', (
    tester,
  ) async {
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'en'},
      viewSize: tallViewport,
    );

    const expected = 'An open-source, free, cross-platform meme manager';
    expect(find.text(expected), findsOneWidget);
    expect(find.text('A local-first, open-source meme manager'), findsNothing);
    expect(find.text('😗$expected✨'), findsNothing);
    expect(find.textContaining('😗'), findsNothing);
    expect(find.textContaining('✨'), findsNothing);

    final textWidget = tester.widget<Text>(find.text(expected));
    expect(textWidget.data, expected);
    expect(textWidget.data, isNot(contains('😗')));
    expect(textWidget.data, isNot(contains('✨')));
  });

  testWidgets('引导页第 1 步切换语言时标语实时更新为对应纯文本新文案（FR-TL-01）', (tester) async {
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: tallViewport,
    );

    expect(find.text('开源、免费、跨平台的表情包管理器'), findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(
      find.text('An open-source, free, cross-platform meme manager'),
      findsOneWidget,
    );
    expect(find.text('开源、免费、跨平台的表情包管理器'), findsNothing);

    await tester.tap(find.text('简体中文'));
    await tester.pumpAndSettle();

    expect(find.text('开源、免费、跨平台的表情包管理器'), findsOneWidget);
    expect(
      find.text('An open-source, free, cross-platform meme manager'),
      findsNothing,
    );
  });

  testWidgets('中文引导页第 2 步正文保留原有「本地优先」文案（AC-TL-05 / D-TL-03）', (
    tester,
  ) async {
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: tallViewport,
    );

    await tester.tap(find.text('跳过'));
    await tester.pumpAndSettle();

    expect(
      find.text('Little Meme 本地优先，不联网也能用；导入的图片统一保存在应用数据目录。'),
      findsOneWidget,
    );
    expect(find.text('开源、免费、跨平台的表情包管理器'), findsOneWidget);
  });

  testWidgets('英文引导页第 2 步正文保留原有「local-first」文案（AC-TL-05 / D-TL-03）', (
    tester,
  ) async {
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'en'},
      viewSize: tallViewport,
    );

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Little Meme is local-first and works offline; imported images live in the app data directory.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('An open-source, free, cross-platform meme manager'),
      findsOneWidget,
    );
  });

  testWidgets('设置页关于区不含旧标语且未新增 appTagline 展示行（AC-TL-05 / D-TL-03）', (
    tester,
  ) async {
    await pumpPrismApp(
      tester,
      initialValues: {
        'settings.locale': 'zh',
        'onboarding.completed': true,
      },
      viewSize: tallViewport,
    );

    await tester.tap(
      find.descendant(
        of: find.byType(GroupedSidebar),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();
    final scrollable = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('检查新版本'),
      300,
      scrollable: scrollable,
    );
    await tester.drag(scrollable, const Offset(0, -120));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('zh'));
    expect(find.text('本地优先的开源表情包管理器'), findsNothing);
    expect(find.text('一个本地优先的开源表情包管理器'), findsNothing);
    expect(find.text(l10n.appTagline), findsNothing);
    expect(find.text('开源许可证'), findsOneWidget);
  });
}
