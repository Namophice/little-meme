import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/shell/grouped_sidebar.dart';
import 'package:little_meme/features/backup/application/backup_restore_controller.dart';
import 'package:little_meme/features/backup/domain/backup_error_code.dart';
import 'package:little_meme/features/backup/domain/backup_models.dart';
import 'package:little_meme/features/backup/domain/webdav_config.dart';
import 'package:little_meme/features/settings/presentation/settings_page.dart';

import '../support/pump_prism_app.dart';

/// 可控备份控制器：预置已配置状态，`startBackup` 由测试决定何时返回结果。
class _FakeBackupController extends BackupRestoreController {
  _FakeBackupController(this.onStartBackup);

  final Future<BackupOpResult<String>> Function() onStartBackup;

  static const _config = WebdavConfig(
    baseUrl: 'https://dav.example.com/',
    username: 'u',
    password: 'p',
    backupDir: 'b',
  );

  @override
  BackupRestoreState build() => const BackupRestoreState(config: _config);

  @override
  Future<void> loadConfig() async {
    // 保持 build 中的已配置状态，不被真实 store 的空配置覆盖。
  }

  @override
  Future<BackupOpResult<String>> startBackup() => onStartBackup();
}

void main() {
  const wide = Size(1400, 900);

  Future<Completer<BackupOpResult<String>>> openBackup(
    WidgetTester tester,
  ) async {
    final completer = Completer<BackupOpResult<String>>();
    await pumpPrismApp(
      tester,
      viewSize: wide,
      extraOverrides: [
        backupRestoreControllerProvider.overrideWith(
          () => _FakeBackupController(() => completer.future),
        ),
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
      find.text('立即备份'),
      300,
      scrollable: scrollable,
    );
    await tester.drag(scrollable, const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(find.text('立即备份'));
    // 进度弹框含不确定进度条，用显式 pump 代替 pumpAndSettle。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    return completer;
  }

  testWidgets('备份进度完成后原地展示结果态与关闭按钮（D-PDG-03）', (tester) async {
    final completer = await openBackup(tester);

    // 进行中：展示进度标题，无「关闭」按钮。
    expect(find.text('立即备份'), findsWidgets);
    expect(find.text('关闭'), findsNothing);

    completer.complete(const BackupOpResult.success('20261230-000000.zip'));
    await tester.pumpAndSettle();

    expect(find.text('备份成功'), findsOneWidget);
    expect(find.text('关闭'), findsOneWidget);

    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
    expect(find.text('备份成功'), findsNothing);
  });

  testWidgets('备份失败原地展示失败文案与关闭按钮', (tester) async {
    final completer = await openBackup(tester);

    completer.complete(
      const BackupOpResult.failure(
        BackupFailure(BackupErrorCode.networkError, '网络连接失败'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('网络连接失败'), findsOneWidget);
    expect(find.text('关闭'), findsOneWidget);
  });
}
