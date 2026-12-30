import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride, TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/app_shell.dart';
import 'package:little_meme/app/shell/grouped_sidebar.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/database_providers.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/features/library/application/library_filter_controller.dart';
import 'package:little_meme/features/library/application/meme_playback_controller.dart';
import 'package:little_meme/features/library/presentation/meme_grid.dart';
import 'package:little_meme/platform/platform_services.dart';

import '../support/pump_prism_app.dart';

/// 记录复制调用的假平台服务：桌面单击瓦片即复制，用来触发一次真实重建。
class _CopyPlatformServices implements PlatformServices {
  final List<String> copied = <String>[];

  @override
  bool get supportsSystemShare => false;

  @override
  Future<void> copyImage(String absolutePath) async {
    copied.add(absolutePath);
  }

  @override
  Future<void> shareImage(String absolutePath) async {}
}

Meme _animated(int id) => Meme(
  id: id,
  fileName: 'ab/cd/gif$id.gif',
  thumbName: 'ef/thumb$id.webp',
  contentHash: 'gif-hash-$id',
  format: 'gif',
  isAnimated: true,
  width: 16,
  height: 16,
  byteSize: 10,
  importedAt: id,
  favoritedAt: null,
);

Meme _static(int id) => Meme(
  id: id,
  fileName: 'ab/cd/png$id.png',
  thumbName: 'ef/thumb$id.webp',
  contentHash: 'png-hash-$id',
  format: 'png',
  isAnimated: false,
  width: 16,
  height: 16,
  byteSize: 10,
  importedAt: id,
  favoritedAt: null,
);

Finder _tile(int id) => find.byKey(ValueKey('meme_tile_$id'));

/// 应用外壳所在的容器（库页被 IndexedStack 覆盖，随时可取）。
ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(AppShell)));

/// 当前可见动图集（即播放槽集合）。
List<int> _visibleIds(WidgetTester tester) =>
    _container(tester).read(memePlaybackControllerProvider).toList();

Future<void> _pumpGrid(
  WidgetTester tester,
  List<Meme> memes, {
  Size viewSize = const Size(1400, 900),
  PlatformServices? platform,
  AppPaths? paths,
}) async {
  await pumpPrismApp(
    tester,
    viewSize: viewSize,
    memeCount: memes.length,
    gridMemes: memes,
    paths: paths,
    extraOverrides: [
      platformServicesProvider.overrideWithValue(
        platform ?? _CopyPlatformServices(),
      ),
    ],
  );
}

/// 桌面平台：单击瓦片走复制分支，用来在动图播放期间触发一次真实重建。
void _useDesktopInput() {
  debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
}

/// 不存在的文件根目录：让动图播放走既有失败回退链（缩略图 → 占位），
/// 避免在 FakeAsync 中等待真实文件 I/O。
AppPaths _emptyPaths() {
  final root = Directory.systemTemp.createTempSync('meme_playback_');
  addTearDown(() => root.deleteSync(recursive: true));
  return AppPaths(
    root: root,
    memes: Directory('${root.path}/memes'),
    thumbs: Directory('${root.path}/thumbs'),
    tmp: Directory('${root.path}/tmp'),
    logs: Directory('${root.path}/logs'),
  );
}

/// 按网格几何位置重算可见集（Issue #43）：进入主界面即有可见集，
/// 生命周期回到前台、导航切回库页、滚动与网格重建后都能自愈。
void main() {
  testWidgets('进入主界面后可见动图集等于视口内动图，且不含静态图', (tester) async {
    await _pumpGrid(tester, [_animated(1), _static(2), _animated(3)]);
    await tester.pumpAndSettle();

    expect(_visibleIds(tester), [1, 3]);
  });

  testWidgets('视口外的动图不在可见集内（几何判定）', (tester) async {
    // 窄屏一列排不下 40 张，首屏只能看到靠前的几张，其余必须在可见集之外。
    final memes = List.generate(40, (index) => _animated(index + 1));
    await _pumpGrid(tester, memes, viewSize: const Size(400, 420));
    await tester.pumpAndSettle();

    final viewport = tester.getRect(find.byType(MemeGrid));
    final visible = _visibleIds(tester);
    expect(visible, isNotEmpty);
    expect(visible, isNot(contains(40)), reason: '第 40 张已滚出视口');
    expect(visible.length, lessThan(memes.length));

    for (final id in visible) {
      final tile = tester.getRect(_tile(id));
      expect(tile.overlaps(viewport), isTrue, reason: '可见集内 $id 与视口有交集');
    }
  });

  testWidgets('应用 paused → resumed 后可见集自动恢复（#43 回归）', (tester) async {
    await _pumpGrid(tester, [_animated(1), _animated(2)]);
    await tester.pumpAndSettle();
    expect(_visibleIds(tester), [1, 2]);

    // 下拉通知栏 / 系统弹窗等非 resumed 状态：播放槽被清空（§2.7）。
    // 状态迁移顺序按框架要求：resumed → inactive → hidden → paused。
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pumpAndSettle();
      expect(_visibleIds(tester), isEmpty, reason: '$state 清空播放槽');
    }

    // 回到前台：可见集按几何位置重算，动图继续自动播放。
    for (final state in const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pumpAndSettle();
    }
    expect(_visibleIds(tester), [1, 2]);
  });

  testWidgets('切到标签页再切回表情库后可见集自动恢复（#43 回归）', (tester) async {
    await _pumpGrid(tester, [_animated(1), _animated(2)]);
    await tester.pumpAndSettle();
    expect(_visibleIds(tester), [1, 2]);

    await tester.tap(
      find.descendant(
        of: find.byType(GroupedSidebar),
        matching: find.text('标签管理'),
      ),
    );
    await tester.pumpAndSettle();

    // 库页仍在 IndexedStack 中，先模拟离开期间播放槽被清空。
    _container(tester).read(memePlaybackControllerProvider.notifier).clear();
    expect(_visibleIds(tester), isEmpty);

    await tester.tap(
      find.descendant(
        of: find.byType(GroupedSidebar),
        matching: find.text('表情库'),
      ),
    );
    await tester.pumpAndSettle();
    expect(_visibleIds(tester), [1, 2]);
  });

  testWidgets('滚动后可见集跟随视口更新，滚远后无残留 id', (tester) async {
    final memes = List.generate(60, (index) => _animated(index + 1));
    await _pumpGrid(tester, memes, viewSize: const Size(400, 800));
    await tester.pumpAndSettle();
    final firstPageVisible = _visibleIds(tester);
    expect(firstPageVisible, isNotEmpty);

    await tester.drag(find.byType(MemeGrid), const Offset(0, -3000));
    await tester.pumpAndSettle();
    final afterScroll = _visibleIds(tester);

    expect(afterScroll, isNotEmpty);
    for (final id in afterScroll) {
      final tile = tester.getRect(_tile(id));
      expect(tile.overlaps(tester.getRect(find.byType(MemeGrid))), isTrue);
    }
    // 已滚出视口的首屏动图不再占槽（旧实现会残留 id 挤占前 8 个槽位）。
    for (final id in firstPageVisible) {
      expect(afterScroll, isNot(contains(id)));
    }
  });

  testWidgets('网格重建后可见集自愈：瓦片被销毁并重建仍进入可见集（#43 回归）', (tester) async {
    _useDesktopInput();
    final platform = _CopyPlatformServices();
    await _pumpGrid(
      tester,
      [_animated(1), _animated(2)],
      platform: platform,
      paths: _emptyPaths(),
    );
    await tester.pumpAndSettle();
    expect(_visibleIds(tester), [1, 2]);

    // 单击瓦片：轻提示显示 / 消失会带动上层重建，瓦片随重建被销毁并重新创建。
    await tester.tap(_tile(1));
    await tester.pumpAndSettle();
    expect(platform.copied, hasLength(1));
    expect(_visibleIds(tester), [1, 2]);
    expect(_tile(1), findsOneWidget);
    expect(_tile(2), findsOneWidget);
  });

  testWidgets('排序变化导致网格数据重新加载后可见集自愈（#43 回归）', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    for (var i = 1; i <= 3; i++) {
      await database.memeDao.insertMeme(
        MemesCompanion.insert(
          fileName: 'gif/$i.gif',
          contentHash: 'gif-hash-$i',
          format: 'gif',
          isAnimated: const Value(true),
          width: 16,
          height: 16,
          byteSize: 10,
          importedAt: 4 - i,
        ),
      );
    }
    await pumpPrismApp(
      tester,
      viewSize: const Size(1400, 900),
      memeCount: 3,
      useRealGrid: true,
      paths: _emptyPaths(),
      extraOverrides: [
        appDatabaseProvider.overrideWithValue(database),
        platformServicesProvider.overrideWithValue(_CopyPlatformServices()),
      ],
    );
    await tester.pumpAndSettle();
    expect(_visibleIds(tester), [1, 2, 3]);

    await tester.tap(find.byKey(const ValueKey('library_sort_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('最早导入'));
    await tester.pumpAndSettle();

    expect(
      _container(tester).read(libraryFilterControllerProvider).sort.name,
      'oldest',
    );
    // 排序变为最早导入后网格顺序反转，可见集按新网格顺序重算。
    expect(_visibleIds(tester), [3, 2, 1]);

    // 卸载应用树取消 drift 订阅，再泵一帧冲掉收尾的零时长计时器。
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('播放槽上限 8 张：可见动图更多时只有网格顺序前 8 张播放（A-M3-04）', (tester) async {
    // 宽屏网格一行可见多张；并发上限内的占槽，超出的不播。
    final memes = List.generate(12, (index) => _animated(index + 1));
    await _pumpGrid(tester, memes, viewSize: const Size(1900, 900));
    await tester.pumpAndSettle();

    final visible = _visibleIds(tester);
    expect(visible.length, greaterThan(MemePlaybackController.maxConcurrent));
    final controller = _container(tester).read(
      memePlaybackControllerProvider.notifier,
    );
    for (var index = 0; index < visible.length; index++) {
      expect(
        controller.isPlaying(visible[index]),
        index < MemePlaybackController.maxConcurrent,
        reason: '${visible[index]} 的槽位判定',
      );
    }
  });
}
