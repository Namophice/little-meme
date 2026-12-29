import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/l10n/generated/app_localizations.dart';
import 'package:little_meme/features/import/domain/import_models.dart';
import 'package:little_meme/features/import/presentation/import_wizard.dart';

/// 导入终态结果态展示文案（D-PDG-03：结果原地展示，不再发 Toast）。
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

  test('全部成功 → 「已导入 N 张」', () {
    expect(importResultText(l10n, result(succeeded: 12)), '已导入 12 张');
  });

  test('成功 + 跳过 → 带重复计数', () {
    expect(
      importResultText(l10n, result(succeeded: 12, skipped: 3)),
      '已导入 12 张，跳过 3 张重复',
    );
  });

  test('成功 + 失败 → 带失败计数', () {
    expect(
      importResultText(l10n, result(succeeded: 10, failures: [failure('a.png')])),
      '已导入 10 张，1 张未能导入',
    );
  });

  test('成功 + 跳过 + 失败 → 三项计数', () {
    expect(
      importResultText(
        l10n,
        result(succeeded: 10, skipped: 2, failures: [failure('a.png')]),
      ),
      '已导入 10 张，跳过 2 张，1 张失败',
    );
  });

  test('全部跳过 → 「这些表情已经在库里」', () {
    expect(importResultText(l10n, result(skipped: 5)), '这些表情已经在库里');
  });

  test('全部失败 / 中止 → 失败计数', () {
    expect(
      importResultText(l10n, result(failures: [failure('a.png'), failure('b.png')])),
      '导入失败：2 张未能导入',
    );
  });

  test('取消 → 保留已导入部分文案', () {
    expect(
      importResultText(l10n, result(status: ImportStatus.canceled, succeeded: 3)),
      '已取消导入（已导入部分保留）',
    );
  });

  test('null 结果 → null（无可提示内容）', () {
    expect(importResultText(l10n, null), isNull);
  });
}
