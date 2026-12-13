import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride, TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/import/domain/import_source.dart';
import 'package:little_meme/features/import/presentation/import_options_sheet.dart';
import 'package:prism_ui/prism_ui.dart' show PrismScaffold;

import '../support/pump_prism_app.dart';

/// 取 ViewScope 之下的 context（LittleMemeApp 层级在 ViewScope 之上）。
BuildContext _viewContext(WidgetTester tester) =>
    tester.element(find.byType(PrismScaffold).first);

void main() {
  testWidgets('桌面端展示目录与文件两个选项', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pumpPrismApp(tester, viewSize: const Size(1400, 900));

    ImportSourceKind? picked;
    showImportOptionsSheet(_viewContext(tester)).then((result) => picked = result);
    await tester.pumpAndSettle();

    expect(find.text('从目录导入'), findsOneWidget);
    expect(find.text('选择文件导入'), findsOneWidget);

    await tester.tap(find.text('选择文件导入'));
    await tester.pumpAndSettle();
    expect(picked, ImportSourceKind.files);
    expect(find.text('选择文件导入'), findsNothing);
  });

  testWidgets('Android 隐藏目录选项（D-035）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pumpPrismApp(tester, viewSize: const Size(1400, 900));

    showImportOptionsSheet(_viewContext(tester));
    await tester.pumpAndSettle();

    expect(find.text('从目录导入'), findsNothing);
    expect(find.text('选择文件导入'), findsOneWidget);
  });

  testWidgets('目录选项返回 folder 种类', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pumpPrismApp(tester, viewSize: const Size(1400, 900));

    ImportSourceKind? picked;
    showImportOptionsSheet(_viewContext(tester)).then((result) => picked = result);
    await tester.pumpAndSettle();

    await tester.tap(find.text('从目录导入'));
    await tester.pumpAndSettle();
    expect(picked, ImportSourceKind.folder);
  });
}
