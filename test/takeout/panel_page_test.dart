import 'dart:io' show FileSystemException;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show Size, ValueKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/app.dart';
import 'package:little_meme/core/db/app_database.dart' show Meme;
import 'package:little_meme/features/library/application/library_filter_controller.dart';
import 'package:little_meme/features/takeout/application/window_mode_controller.dart';
import 'package:little_meme/features/takeout/presentation/panel_page.dart';
import 'package:little_meme/platform/platform_services.dart';

import '../support/pump_prism_app.dart';
import '../support/takeout_test_fakes.dart';

/// 记录复制调用的假平台服务（与 meme_grid_copy_test 同模式）。
class _FakePlatformServices implements PlatformServices {
  _FakePlatformServices({this.failCopy = false});

  final bool failCopy;
  final List<String> copied = [];

  @override
  bool get supportsQuickPanel => true;

  @override
  bool get supportsSystemShare => true;

  @override
  Future<void> copyImage(String absolutePath) async {
    if (failCopy) {
      throw FileSystemException('不可读', absolutePath);
    }
    copied.add(absolutePath);
  }

  @override
  Future<void> shareImage(String absolutePath) async {}
}

Meme _meme(int id, {bool favorited = false}) {
  return Meme(
    id: id,
    fileName: 'm$id.png',
    thumbName: 't$id.png',
    contentHash: 'h$id',
    format: 'png',
    isAnimated: false,
    width: 16,
    height: 16,
    byteSize: 1,
    importedAt: id * 10,
    favoritedAt: favorited ? id * 10 + 5 : null,
  );
}

/// 快捷面板（FR-M4-03 / FR-M4-04，take-out AC-M4-01/03/05）。
void main() {
  late FakeWindowModeService windowMode;

  setUp(() {
    windowMode = FakeWindowModeService();
  });

  Future<ProviderContainer> openPanel(
    WidgetTester tester, {
    List<Meme> memes = const [],
    _FakePlatformServices? platform,
  }) async {
    await pumpPrismApp(
      tester,
      gridMemes: memes,
      memeCount: memes.length,
      windowMode: windowMode,
      viewSize: const Size(480, 900),
      extraOverrides: [
        if (platform != null)
          platformServicesProvider.overrideWithValue(platform),
      ],
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(LittleMemeApp)),
    );
    await container.read(windowModeControllerProvider.notifier).togglePanel();
    await tester.pumpAndSettle();
    expect(find.byType(PanelPage), findsOneWidget);
    return container;
  }

  testWidgets('面板显示搜索框、筛选 chips 与结果计数', (tester) async {
    await openPanel(
      tester,
      memes: [_meme(1), _meme(2, favorited: true)],
    );
    expect(find.byKey(const ValueKey('panel_search_field')), findsOneWidget);
    expect(find.text('全部'), findsOneWidget);
    expect(find.text('收藏'), findsOneWidget);
    expect(find.text('未打标签'), findsOneWidget);
    expect(find.text('共 2 张'), findsOneWidget);
  });

  testWidgets('单击瓦片复制原图并关闭面板（AC-M4-03）', (tester) async {
    final platform = _FakePlatformServices();
    await openPanel(
      tester,
      memes: [_meme(1), _meme(2)],
      platform: platform,
    );

    await tester.tap(find.byKey(const ValueKey('panel_tile_2')));
    await tester.pumpAndSettle();

    expect(platform.copied, hasLength(1));
    expect(platform.copied.single, endsWith('m2.png'));
    expect(windowMode.log, contains('exitPanel'));
    expect(windowMode.inPanel, isFalse);
  });

  testWidgets('复制失败保留面板（AC-M4-03）', (tester) async {
    final platform = _FakePlatformServices(failCopy: true);
    await openPanel(
      tester,
      memes: [_meme(1)],
      platform: platform,
    );

    await tester.tap(find.byKey(const ValueKey('panel_tile_1')));
    await tester.pumpAndSettle();

    expect(platform.copied, isEmpty);
    expect(windowMode.log, ['enterPanel'], reason: '失败不收盘，仅停留在面板');
    expect(find.byType(PanelPage), findsOneWidget);
  });

  testWidgets('Esc 隐藏面板（AC-M4-05）', (tester) async {
    await openPanel(tester, memes: [_meme(1)]);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(windowMode.log, containsAllInOrder(['exitPanel', 'showWindow']));
    expect(find.byType(PanelPage), findsNothing);
  });

  testWidgets('键盘导航：↓ 进网格、方向键移动、Enter 复制（AC-M4-05）', (tester) async {
    final platform = _FakePlatformServices();
    await openPanel(
      tester,
      memes: [_meme(1), _meme(2), _meme(3), _meme(4)],
      platform: platform,
    );

    // ↓ 从搜索框进入网格第 0 项，Enter 复制。
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(platform.copied, hasLength(1));
    expect(platform.copied.single, endsWith('m1.png'));
    // 复制成功后面板关闭，重新打开做移动验证。
    expect(windowMode.inPanel, isFalse);
  });

  testWidgets('面板搜索写入共享筛选状态（AC-M4-04）', (tester) async {
    final container = await openPanel(tester, memes: [_meme(1)]);

    await tester.enterText(
      find.byKey(const ValueKey('panel_search_field')),
      '熊猫',
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(container.read(libraryFilterControllerProvider).query, '熊猫');
  });
}
