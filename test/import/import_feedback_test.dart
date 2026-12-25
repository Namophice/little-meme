import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/l10n/generated/app_localizations.dart';
import 'package:little_meme/features/import/domain/import_models.dart';
import 'package:little_meme/features/import/presentation/import_wizard.dart';
import 'package:prism_ui/prism_ui.dart' show BannerLevel;

/// 导入结果 Toast 文案与级别（D-UX13 / AC-UX14 / AC-UX15）。
void main() {
  final l10n = lookupAppLocalizations(const Locale('zh'));

  ImportResult result({
    ImportStatus status = ImportStatus.completed,
    int succeeded = 0,
    int skipped = 0,
    List<ImportFailure> failures = const [],
  }) => ImportResult(
    status: status,
    total: succeeded + skipped + failures.length,
    succeeded: succeeded,
    skipped: skipped,
    failures: failures,
  );

  ImportFailure failure(String name) => ImportFailure(
    sourcePath: '/src/$name',
    displayName: name,
    code: ImportFailureCode.unknown,
  );

  test('全部成功 → 成功级别「已导入 N 张」', () {
    final toast = importResultToast(l10n, result(succeeded: 12));
    expect(toast?.text, '已导入 12 张');
    expect(toast?.level, BannerLevel.success);
  });

  test('成功 + 跳过 → 信息级别带重复计数', () {
    final toast = importResultToast(l10n, result(succeeded: 12, skipped: 3));
    expect(toast?.text, '已导入 12 张，跳过 3 张重复');
    expect(toast?.level, BannerLevel.info);
  });

  test('成功 + 失败 → 警告级别带失败计数', () {
    final toast = importResultToast(
      l10n,
      result(succeeded: 10, failures: [failure('a.png')]),
    );
    expect(toast?.text, '已导入 10 张，1 张未能导入');
    expect(toast?.level, BannerLevel.warning);
  });

  test('成功 + 跳过 + 失败 → 警告级别三项计数', () {
    final toast = importResultToast(
      l10n,
      result(succeeded: 10, skipped: 2, failures: [failure('a.png')]),
    );
    expect(toast?.text, '已导入 10 张，跳过 2 张，1 张失败');
    expect(toast?.level, BannerLevel.warning);
  });

  test('全部跳过 → 信息级别「这些表情已经在库里」', () {
    final toast = importResultToast(l10n, result(skipped: 5));
    expect(toast?.text, '这些表情已经在库里');
    expect(toast?.level, BannerLevel.info);
  });

  test('全部失败 / 中止 → 错误级别', () {
    final toast = importResultToast(
      l10n,
      result(failures: [failure('a.png'), failure('b.png')]),
    );
    expect(toast?.text, '导入失败：2 张未能导入');
    expect(toast?.level, BannerLevel.error);
  });

  test('取消 → 信息级别保留文案', () {
    final toast = importResultToast(
      l10n,
      result(status: ImportStatus.canceled, succeeded: 3),
    );
    expect(toast?.text, '已取消导入（已导入部分保留）');
    expect(toast?.level, BannerLevel.info);
  });

  test('null 结果 → null（无可提示内容）', () {
    expect(importResultToast(l10n, null), isNull);
  });
}
