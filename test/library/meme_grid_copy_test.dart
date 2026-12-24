import 'dart:io';

import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride, TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart' show Meme;
import 'package:little_meme/features/common/widgets/empty_state.dart';
import 'package:little_meme/features/library/presentation/meme_grid.dart';
import 'package:little_meme/platform/platform_services.dart';
import 'package:prism_ui/prism_ui.dart';

import '../support/pump_prism_app.dart';

/// 记录调用的假平台服务；可注入错误模拟失败路径。
class _RecordingPlatformServices implements PlatformServices {
  _RecordingPlatformServices({this.error});

  final Object? error;
  final List<String> copied = <String>[];

  @override

  @override
  bool get supportsSystemShare => false;

  @override
  Future<void> copyImage(String absolutePath) async {
    copied.add(absolutePath);
    final error = this.error;
    if (error != null) {
      throw error;
    }
  }

  @override
  Future<void> shareImage(String absolutePath) async {}
}

Meme _meme(int id) => Meme(
  id: id,
  fileName: 'ab/cd/file$id.png',
  thumbName: 'ef/thumb$id.webp',
  contentHash: 'hash-$id',
  format: 'png',
  isAnimated: false,
  width: 16,
  height: 16,
  byteSize: 10,
  importedAt: id,
  favoritedAt: null,
);

Future<_RecordingPlatformServices> _pumpWithFake(
  WidgetTester tester,
  _RecordingPlatformServices fake,
) async {
  // 复制为桌面端点按行为（FR-UX15）；固定桌面平台覆盖默认的 Android 宿主。
  debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  await pumpPrismApp(
    tester,
    viewSize: const Size(1400, 900),
    memeCount: 1,
    gridMemes: [_meme(1)],
    extraOverrides: [platformServicesProvider.overrideWithValue(fake)],
  );
  return fake;
}

/// 清掉 Banner 自动消失的定时器。
Future<void> _settleBanner(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 7));
  await tester.pumpAndSettle();
}

Future<void> _tapFirstTile(WidgetTester tester) async {
  final tile = find.descendant(
    of: find.byType(MemeGrid),
    matching: find.byType(ClipRRect),
  );
  await tester.tap(tile.first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('单击瓦片复制原图（非缩略图）并提示已复制（AC-CC02/05）', (tester) async {
    final fake = await _pumpWithFake(tester, _RecordingPlatformServices());

    await _tapFirstTile(tester);

    expect(fake.copied, hasLength(1));
    expect(fake.copied.single, contains('file1.png'));
    expect(fake.copied.single, contains('memes'));
    expect(fake.copied.single, isNot(contains('thumb')));
    expect(find.text('已复制'), findsOneWidget);
    await _settleBanner(tester);
  });

  testWidgets('平台不支持复制时提示不打断浏览（AC-CC04）', (tester) async {
    await _pumpWithFake(
      tester,
      _RecordingPlatformServices(error: UnsupportedError('no clipboard')),
    );

    await _tapFirstTile(tester);

    expect(find.text('此平台暂不支持复制'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _settleBanner(tester);
  });

  testWidgets('文件不可读时提示失败原因（AC-CC04）', (tester) async {
    await _pumpWithFake(
      tester,
      _RecordingPlatformServices(
        error: const FileSystemException('gone', '/tmp/little_meme_test_root'),
      ),
    );

    await _tapFirstTile(tester);

    expect(find.text('复制失败：文件不可读'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _settleBanner(tester);
  });

  testWidgets('其他异常提示复制失败，不抛出（AC-CC04）', (tester) async {
    await _pumpWithFake(
      tester,
      _RecordingPlatformServices(error: StateError('boom')),
    );

    await _tapFirstTile(tester);

    expect(find.text('复制失败'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _settleBanner(tester);
  });

  testWidgets('库页顶栏不再有导入按钮（AC-CC01）', (tester) async {
    await pumpPrismApp(
      tester,
      viewSize: const Size(1400, 900),
      memeCount: 1,
      gridMemes: [_meme(1)],
    );

    // 侧栏导入入口（label 同为「导入表情」）保留，仅顶栏按钮移除。
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('导入表情'),
      ),
      findsNothing,
    );
  });

  testWidgets('空库引导按钮保留（A-01）', (tester) async {
    await pumpPrismApp(tester, viewSize: const Size(1400, 900));

    expect(find.text('还没有表情'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(EmptyState),
        matching: find.text('导入表情'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('空库空态桌面提供「从目录导入」次按钮（AC-IR02）', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pumpPrismApp(tester, viewSize: const Size(1400, 900));

    expect(find.text('还没有表情'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(EmptyState),
        matching: find.text('从目录导入'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('空库空态 Android 不显示目录入口（AC-IR02）', (tester) async {
    await pumpPrismApp(tester, viewSize: const Size(400, 800));

    expect(find.text('还没有表情'), findsOneWidget);
    expect(find.text('从目录导入'), findsNothing);
  });
}
