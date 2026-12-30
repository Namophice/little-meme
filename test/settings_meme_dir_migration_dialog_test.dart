import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride, TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/shell/grouped_sidebar.dart';
import 'package:little_meme/core/storage/meme_directory_migrator.dart';
import 'package:little_meme/core/storage/storage_providers.dart';
import 'package:little_meme/features/settings/presentation/settings_page.dart';
import 'package:little_meme/platform/file_picker_service.dart';

import 'support/pump_prism_app.dart';
/// 可控迁移器：由测试决定何时返回结果，以分别断言进行中与结果态。
class _ControllableMigrator extends MemeDirMigrator {
  _ControllableMigrator() : super(paths: testAppPaths());

  final completer = Completer<MemeDirMigrationResult>();

  @override
  Future<MemeDirMigrationResult> migrate(
    Directory target, {
    void Function(int processed, int total)? onProgress,
    bool Function()? isCancelled,
  }) {
    return completer.future;
  }
}

class _PickingService implements FilePickerService {
  _PickingService(this.target);

  final String target;

  @override
  Future<String?> pickDirectory() async => target;

  @override
  Future<List<String>> pickFiles() async => const [];
}

void main() {
  const wide = Size(1400, 900);

  Future<_ControllableMigrator> openMigration(
    WidgetTester tester, {
    String target = '/tmp/little_meme_new_memes',
  }) async {
    // 表情包目录迁移仅在桌面平台显示（D-UX36）。
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final migrator = _ControllableMigrator();
    await pumpPrismApp(
      tester,
      viewSize: wide,
      extraOverrides: [
        memeDirMigratorProvider.overrideWithValue(migrator),
        filePickerServiceProvider.overrideWithValue(_PickingService(target)),
      ],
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
      find.text('更改目录'),
      300,
      scrollable: scrollable,
    );
    await tester.drag(scrollable, const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(find.text('更改目录'));
    // 进度弹框含不确定进度条，用显式 pump 代替 pumpAndSettle。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    return migrator;
  }

  testWidgets('目录迁移进行中锁定，完成后原地展示结果态与关闭按钮（D-PDG-03）', (tester) async {
    final migrator = await openMigration(tester);

    // 进行中：展示进度标题，无「关闭」按钮。
    expect(find.text('正在迁移表情包'), findsOneWidget);
    expect(find.text('关闭'), findsNothing);

    // 完成：原地转入结果态，不自动关闭。
    migrator.completer.complete(MemeDirMigrationResult.success());
    await tester.pumpAndSettle();

    expect(find.text('表情包目录已切换'), findsOneWidget);
    expect(find.text('关闭'), findsOneWidget);

    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
    expect(find.text('表情包目录已切换'), findsNothing);
  });

  testWidgets('目录迁移取消后原地展示取消结果态', (tester) async {
    final migrator = await openMigration(tester);

    migrator.completer.complete(MemeDirMigrationResult.cancelled());
    await tester.pumpAndSettle();

    expect(find.text('已取消迁移，原目录不变'), findsOneWidget);
    expect(find.text('关闭'), findsOneWidget);
  });
}
