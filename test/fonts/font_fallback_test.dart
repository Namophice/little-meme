import 'package:flutter_test/flutter_test.dart';

import '../support/pump_prism_app.dart';

/// 已选字体缺失时自动切回默认字体并提示（D-F16 / FR-F09）。
void main() {
  testWidgets('missing saved font falls back with a notice', (tester) async {
    final preferences = await pumpPrismApp(
      tester,
      initialValues: {
        'settings.locale': 'zh',
        'settings.font_source': 'bundled',
        'settings.font_family': 'Ghost Font',
        'settings.font_language': 'zh',
        'onboarding.completed': true,
        'onboarding.typography_completed': true,
      },
    );

    // 自动切回默认字体并提示用户。
    expect(find.text('之前选择的字体不可用，已自动切回默认字体。'), findsOneWidget);

    // 持久化值同步更新，避免下次启动重复触发。
    expect(preferences.getString('settings.font_family'), 'Noto Sans SC');
    expect(preferences.getString('settings.font_source'), 'bundled');

    // 清掉 Banner 定时器。
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}
