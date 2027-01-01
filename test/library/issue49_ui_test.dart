import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/theme/app_theme.dart';
import 'package:little_meme/app/theme/app_tokens.dart';
import 'package:little_meme/app/theme/theme_preset.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/database_providers.dart';
import 'package:little_meme/core/storage/meme_storage.dart';
import 'package:little_meme/core/storage/storage_providers.dart';
import 'package:little_meme/features/library/presentation/library_page.dart';
import 'package:little_meme/features/settings/domain/app_settings.dart';
import 'package:little_meme/platform/platform_services.dart';

import '../support/pump_prism_app.dart';

/// 复制 / 分享假件：[failCopy] 为 true 时复制抛错，用于验证「失败不退出多选」。
class _RecordingPlatformServices implements PlatformServices {
  _RecordingPlatformServices({this.failCopy = false});

  final List<String> copied = <String>[];
  final bool failCopy;

  @override
  bool get supportsSystemShare => false;

  @override
  Future<void> copyImage(String absolutePath) async {
    if (failCopy) {
      throw const _CopyFailure();
    }
    copied.add(absolutePath);
  }

  @override
  Future<void> shareImage(String absolutePath) async {}
}

class _CopyFailure implements Exception {
  const _CopyFailure();
}

Meme _meme(int id) => Meme(
  id: id,
  fileName: 'ab/cd/file$id.png',
  thumbName: null,
  contentHash: 'hash-$id',
  format: 'png',
  isAnimated: false,
  width: 16,
  height: 16,
  byteSize: 10,
  importedAt: id,
  favoritedAt: null,
);

Finder _tile(int id) => find.byKey(ValueKey('meme_tile_$id'));

Finder _action(String label) =>
    find.byKey(ValueKey('multi_select_action_$label'));

Finder get _searchField => find.byKey(const ValueKey('library_search_field'));

Finder get _countLabel => find.byKey(const ValueKey('library_count_label'));

Finder get _countCapsule => find.byKey(const ValueKey('library_count_capsule'));

/// 删除确认对话框内的按钮（与操作条同名按钮区分）。
Finder _dialogButton(String label) => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.widgetWithText(TextButton, label),
);

/// 瓦片右下角的圆形收藏按钮容器。
Finder _favoriteButton(int id) => find.descendant(
  of: _tile(id),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Container &&
        widget.decoration is BoxDecoration &&
        (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
  ),
);

/// 内存真库：种入 [count] 条可见记录（id 从 1 起），供收藏 / 删除动作落库。
Future<AppDatabase> _seededDatabase(int count) async {
  final database = AppDatabase(NativeDatabase.memory());
  for (var i = 1; i <= count; i++) {
    await database.memeDao.insertMeme(
      MemesCompanion.insert(
        fileName: 'ab/cd/file$i.png',
        contentHash: 'hash-$i',
        format: 'png',
        width: 16,
        height: 16,
        byteSize: 10,
        importedAt: i,
      ),
    );
  }
  return database;
}

/// 删除动作的假存储：widget 测试跑在 FakeAsync 下，真实文件 IO（`File.exists` /
/// `delete`）永不完成会让 `deleteMemes` 挂起，因此吞掉文件删除。
class _NoFileMemeStorage extends MemeStorage {
  _NoFileMemeStorage(super.paths);

  @override
  Future<void> deleteQuietly(File? file) async {}
}

/// 删除用例需要的覆盖：真库 + 无文件 IO 的存储。
List<Override> _deleteOverrides(AppDatabase database) => [
  appDatabaseProvider.overrideWithValue(database),
  memeStorageProvider.overrideWithValue(_NoFileMemeStorage(testAppPaths())),
];

Future<void> _pump(
  WidgetTester tester, {
  int memeCount = 3,
  List<Override> extraOverrides = const [],
  Map<String, Object> initialValues = const {
    'settings.locale': 'zh',
    'onboarding.completed': true,
  },
}) {
  return pumpPrismApp(
    tester,
    viewSize: const Size(1400, 900),
    memeCount: memeCount,
    gridMemes: List.generate(memeCount, (index) => _meme(index + 1)),
    extraOverrides: extraOverrides,
    initialValues: initialValues,
  );
}

/// 进入搜索态：输入关键词并点击提交按钮（市场为 noop 假件 → 空结果态，仍属搜索态）。
Future<void> _enterSearch(WidgetTester tester, String keyword) async {
  await tester.enterText(_searchField, keyword);
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('library_search_submit_button')));
  await tester.pumpAndSettle();
}

/// 桌面平台覆写（与既有 `library_online_search_ui_test` 一致）：Esc 快捷键路径
/// 依赖桌面输入平台判定。
void _useDesktopPlatform(WidgetTester tester) {
  debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
}

void main() {
  group('B1 · Esc 退出搜索态时清空搜索框（FR-I49-01 / AC-I49-01）', () {
    testWidgets('搜索态按 Esc：退出搜索态、搜索框清空、本地网格恢复', (tester) async {
      _useDesktopPlatform(tester);
      await _pump(tester);
      await _enterSearch(tester, '猫');
      expect(find.text('未找到相关表情'), findsOneWidget);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        '猫',
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        isEmpty,
        reason: 'Esc 退出后搜索框应被清空',
      );
      expect(_tile(1), findsOneWidget);
      expect(_countLabel, findsOneWidget);
      expect(find.text('共 3 张'), findsOneWidget);
    });

    testWidgets('Esc 清空不干扰手动删空不退出（D-OS-18 不回归）', (tester) async {
      _useDesktopPlatform(tester);
      await _pump(tester);
      await _enterSearch(tester, '猫');

      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_countLabel, findsOneWidget);

      // 手动逐字删空仍不退出搜索态（D-OS-18 回归）。
      await _enterSearch(tester, '狗');
      expect(find.text('未找到相关表情'), findsOneWidget);
      await tester.enterText(_searchField, '');
      await tester.pumpAndSettle();
      expect(
        find.text('未找到相关表情'),
        findsOneWidget,
        reason: '手动删空不得退出搜索态',
      );
    });

    testWidgets('框内清除按钮仍是「清空 + 退出」（D-OS-11 回归）', (tester) async {
      _useDesktopPlatform(tester);
      await _pump(tester);
      await _enterSearch(tester, '猫');
      expect(find.text('未找到相关表情'), findsOneWidget);

      final clearButton = find.byTooltip('清除搜索');
      expect(clearButton, findsOneWidget);
      await tester.tap(clearButton);
      await tester.pumpAndSettle();

      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        isEmpty,
      );
      expect(_countLabel, findsOneWidget, reason: '清除按钮应退出搜索态');
    });
  });

  group('B2 · 收藏按钮随预览框档位收敛（FR-I49-02 / AC-I49-03）', () {
    test('五档映射单调不减，最小档明显收敛、标准及以上保持 28 dp', () {
      expect(PreviewTileSize.extraSmall.favoriteButtonSize, 20);
      expect(PreviewTileSize.small.favoriteButtonSize, 22);
      expect(PreviewTileSize.medium.favoriteButtonSize, 28);
      expect(PreviewTileSize.large.favoriteButtonSize, 28);
      expect(PreviewTileSize.extraLarge.favoriteButtonSize, 28);

      expect(PreviewTileSize.extraSmall.favoriteIconSize, 12);
      expect(PreviewTileSize.small.favoriteIconSize, 13);
      expect(PreviewTileSize.medium.favoriteIconSize, 16);
      expect(PreviewTileSize.extraSmall.favoriteInset, 3);
      expect(PreviewTileSize.medium.favoriteInset, 4);

      const sizes = PreviewTileSize.values;
      for (var i = 1; i < sizes.length; i++) {
        expect(
          sizes[i].favoriteButtonSize,
          greaterThanOrEqualTo(sizes[i - 1].favoriteButtonSize),
          reason: '${sizes[i].name} 档按钮不应小于 ${sizes[i - 1].name} 档',
        );
      }
      expect(
        PreviewTileSize.extraSmall.favoriteButtonSize,
        lessThan(PreviewTileSize.medium.favoriteButtonSize),
      );
      expect(
        PreviewTileSize.extraSmall.favoriteButtonSize,
        lessThan(PreviewTileSize.extraSmall.extent / 4),
        reason: '最小档按钮不得占瓦片过大比例（不遮挡图片主体）',
      );
    });

    testWidgets('最小档位下收藏按钮按映射渲染，且点击仍切换收藏', (tester) async {
      final database = await _seededDatabase(1);
      addTearDown(database.close);
      await _pump(
        tester,
        memeCount: 1,
        initialValues: const {
          'settings.locale': 'zh',
          'onboarding.completed': true,
          'settings.preview_tile_size': 'xs',
        },
        extraOverrides: [appDatabaseProvider.overrideWithValue(database)],
      );

      final favoriteContainer = _favoriteButton(1);
      expect(favoriteContainer, findsOneWidget);
      final size = tester.getSize(favoriteContainer);
      expect(size.width, PreviewTileSize.extraSmall.favoriteButtonSize);
      expect(size.height, PreviewTileSize.extraSmall.favoriteButtonSize);

      await tester.tap(favoriteContainer);
      await tester.pumpAndSettle();
      final rows = await database.select(database.memes).get();
      expect(rows, hasLength(1));
      expect(rows.single.favoritedAt, isNotNull, reason: '小档位按钮仍可点击并切换收藏');
    });

    testWidgets('标准档位下收藏按钮保持 28 dp（现状不回归）', (tester) async {
      await _pump(tester, memeCount: 1);
      expect(_favoriteButton(1), findsOneWidget);
      expect(tester.getSize(_favoriteButton(1)).width, 28);
    });
  });

  group('F1 · 多选执行型动作成功后自动退出（FR-I49-03 / AC-I49-04）', () {
    testWidgets('收藏 / 取消收藏成功后退出多选且选中清空', (tester) async {
      _useDesktopPlatform(tester);
      final database = await _seededDatabase(2);
      addTearDown(database.close);
      await _pump(
        tester,
        memeCount: 2,
        extraOverrides: [appDatabaseProvider.overrideWithValue(database)],
      );

      await tester.longPress(_tile(1));
      await tester.pumpAndSettle();
      expect(find.text('已选 1 张'), findsOneWidget);

      await tester.tap(_action('收藏'));
      await tester.pumpAndSettle();
      expect(find.textContaining('已选'), findsNothing, reason: '收藏成功后退出多选');

      await tester.longPress(_tile(1));
      await tester.pumpAndSettle();
      await tester.tap(_action('取消收藏'));
      await tester.pumpAndSettle();
      expect(find.textContaining('已选'), findsNothing, reason: '取消收藏成功后退出多选');
    });

    testWidgets('复制成功后退出多选，失败时保持多选（D-I49-14）', (tester) async {
      _useDesktopPlatform(tester);
      final fake = _RecordingPlatformServices();
      await _pump(
        tester,
        extraOverrides: [platformServicesProvider.overrideWithValue(fake)],
      );

      await tester.longPress(_tile(1));
      await tester.pumpAndSettle();
      await tester.tap(_action('复制'));
      await tester.pumpAndSettle();
      expect(fake.copied, hasLength(1));
      expect(find.textContaining('已选'), findsNothing, reason: '复制成功后退出多选');
    });

    testWidgets('复制失败时保持多选（D-I49-14）', (tester) async {
      _useDesktopPlatform(tester);
      final fake = _RecordingPlatformServices(failCopy: true);
      await _pump(
        tester,
        extraOverrides: [platformServicesProvider.overrideWithValue(fake)],
      );

      await tester.longPress(_tile(1));
      await tester.pumpAndSettle();
      await tester.tap(_action('复制'));
      await tester.pumpAndSettle();

      expect(fake.copied, isEmpty);
      expect(find.text('已选 1 张'), findsOneWidget, reason: '失败不得退出多选');
    });

    testWidgets('删除成功后退出多选；取消二次确认时保持多选', (tester) async {
      _useDesktopPlatform(tester);
      final database = await _seededDatabase(2);
      addTearDown(database.close);
      await _pump(
        tester,
        memeCount: 2,
        extraOverrides: _deleteOverrides(database),
      );

      // 取消二次确认 → 保持多选。
      await tester.longPress(_tile(1));
      await tester.pumpAndSettle();
      await tester.tap(_action('删除'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogButton('取消'));
      await tester.pumpAndSettle();
      expect(find.text('已选 1 张'), findsOneWidget, reason: '取消确认保持多选');

      // 确认删除 → 退出多选。
      await tester.tap(_action('删除'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogButton('删除'));
      await tester.pumpAndSettle();
      expect(find.textContaining('已选'), findsNothing, reason: '删除成功后退出多选');
    });

    testWidgets('全选保持多选、取消直接退出；全选按钮本身不触发退出（D-I49-04）', (tester) async {
      _useDesktopPlatform(tester);
      await _pump(tester);

      await tester.longPress(_tile(1));
      await tester.pumpAndSettle();
      await tester.tap(_action('全选'));
      await tester.pumpAndSettle();
      expect(find.text('已选 3 张'), findsOneWidget, reason: '全选后保持多选');

      // 再次点击全选（已全部选中 → 禁用）仍不退出多选。
      await tester.tap(_action('全选'));
      await tester.pumpAndSettle();
      expect(find.text('已选 3 张'), findsOneWidget);

      // 注意：当前实现的操作条只有「全选」与「取消」，没有独立的「取消全选」按钮；
      // 「取消」本身即退出多选。
      await tester.tap(_action('取消'));
      await tester.pumpAndSettle();
      expect(find.textContaining('已选'), findsNothing);
    });

    testWidgets('键盘 Ctrl+C / Delete 成功后退出，Ctrl+A 不退出', (tester) async {
      _useDesktopPlatform(tester);
      final fake = _RecordingPlatformServices();
      final database = await _seededDatabase(2);
      addTearDown(database.close);
      await _pump(
        tester,
        memeCount: 2,
        extraOverrides: [
          platformServicesProvider.overrideWithValue(fake),
          ..._deleteOverrides(database),
        ],
      );

      // Ctrl+A 全选：不退出。
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.text('已选 2 张'), findsOneWidget, reason: 'Ctrl+A 不退出多选');

      // 收敛到恰好 1 张后 Ctrl+C：成功后退出。
      await tester.tap(_tile(2));
      await tester.pumpAndSettle();
      expect(find.text('已选 1 张'), findsOneWidget);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(fake.copied, hasLength(1));
      expect(find.textContaining('已选'), findsNothing, reason: 'Ctrl+C 成功后退出多选');

      // Delete 确认后退出。
      await tester.longPress(_tile(1));
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.delete);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.delete);
      await tester.pumpAndSettle();
      await tester.tap(_dialogButton('删除'));
      await tester.pumpAndSettle();
      expect(find.textContaining('已选'), findsNothing, reason: 'Delete 成功后退出多选');
    });

    testWidgets('瓦片右下角单张收藏按钮不退出多选', (tester) async {
      _useDesktopPlatform(tester);
      final database = await _seededDatabase(2);
      addTearDown(database.close);
      await _pump(
        tester,
        memeCount: 2,
        extraOverrides: [appDatabaseProvider.overrideWithValue(database)],
      );

      await tester.longPress(_tile(1));
      await tester.pumpAndSettle();
      expect(find.text('已选 1 张'), findsOneWidget);

      await tester.tap(_favoriteButton(2));
      await tester.pumpAndSettle();
      expect(find.text('已选 1 张'), findsOneWidget, reason: '单张收藏按钮不退出多选');
    });
  });

  group('F4 · 结果计数胶囊（FR-I49-06 / AC-I49-07）', () {
    testWidgets('胶囊底色不透明、圆角全包、文字对比达标', (tester) async {
      await _pump(tester, memeCount: 2);
      expect(_countCapsule, findsOneWidget);

      final scheme = Theme.of(
        tester.element(find.byType(LibraryPage)),
      ).colorScheme;
      final capsule = tester.widget<Container>(_countCapsule);
      final decoration = capsule.decoration! as BoxDecoration;
      expect(decoration.color, AppTokens.countPillSurface(scheme));
      expect(decoration.color!.a, 1.0, reason: '底色必须不透明');
      expect(decoration.borderRadius, BorderRadius.circular(999));
      expect(
        AppTokens.contrastRatio(
          AppTokens.countPillForeground(scheme),
          decoration.color!,
        ),
        greaterThanOrEqualTo(AppTokens.countMinContrast),
      );
    });

    testWidgets('多选态与搜索态仍隐藏计数（D-OS-12 不回归）', (tester) async {
      _useDesktopPlatform(tester);
      await _pump(tester, memeCount: 2);
      expect(_countCapsule, findsOneWidget);

      await tester.longPress(_tile(1));
      await tester.pumpAndSettle();
      expect(_countCapsule, findsNothing, reason: '多选态隐藏计数');

      await tester.tap(_action('取消'));
      await tester.pumpAndSettle();
      expect(_countCapsule, findsOneWidget);

      await _enterSearch(tester, '猫');
      expect(_countCapsule, findsNothing, reason: '搜索态隐藏计数');
    });

    test('胶囊前景在全部预设下对胶囊底色达标', () {
      const presets = [
        ThemePreset.sky,
        ThemePreset.warmOrange,
        ThemePreset.graphite,
      ];
      for (final preset in presets) {
        for (final dark in const [false, true]) {
          final scheme = dark
              ? AppTheme.dark(preset: preset).colorScheme
              : AppTheme.light(preset: preset).colorScheme;
          final surface = AppTokens.countPillSurface(scheme);
          final foreground = AppTokens.countPillForeground(scheme);
          expect(surface.a, 1.0);
          expect(
            AppTokens.contrastRatio(foreground, surface),
            greaterThanOrEqualTo(AppTokens.countMinContrast),
            reason: '${preset.id}/${dark ? 'dark' : 'light'} 胶囊文字对比度不足',
          );
        }
      }
    });
  });
}
