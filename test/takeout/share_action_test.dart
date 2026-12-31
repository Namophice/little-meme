import 'dart:io' show FileSystemException;
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/widgets.dart' show Size, ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart' show Meme;
import 'package:little_meme/core/image/share_normalizer.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/platform/platform_services.dart';
import 'package:prism_ui/prism_ui.dart';

import '../support/pump_prism_app.dart';
import '../support/share_test_support.dart';

/// 记录分享调用的假平台服务。
class _SharePlatformServices implements PlatformServices {
  _SharePlatformServices({this.failWith});

  final Object? failWith;
  final List<String> shared = [];

  @override
  bool get supportsSystemShare => true;

  @override
  Future<void> copyImage(String absolutePath) async {}

  @override
  Future<void> shareImage(String absolutePath) async {
    if (failWith != null) {
      throw failWith!;
    }
    shared.add(absolutePath);
  }
}

/// 桌面平台：无分享能力（supportsSystemShare = false）。
class _DesktopPlatformServices extends _SharePlatformServices {
  @override
  bool get supportsSystemShare => false;
}

Meme _meme(
  int id, {
  bool isAnimated = false,
  int width = 16,
  int height = 16,
  int byteSize = 10,
}) => Meme(
  id: id,
  fileName: 'ab/cd/file$id.${isAnimated ? 'gif' : 'png'}',
  thumbName: null,
  contentHash: 'hash-$id',
  format: isAnimated ? 'gif' : 'png',
  isAnimated: isAnimated,
  width: width,
  height: height,
  byteSize: byteSize,
  importedAt: id,
  favoritedAt: null,
);

Finder _tile(int id) => find.byKey(ValueKey('meme_tile_$id'));

/// Android 单张系统分享与桌面收口（FR-M4-06 / FR-M4-07，AC-M4-07/08），
/// 以及分享前规格化（Issue #40 / #41，take-out §4.4）。
void main() {
  late ShareTestWorkspace workspace;

  setUp(() {
    workspace = ShareTestWorkspace.create();
    addTearDown(workspace.dispose);
  });

  /// 用注入的假规格化器 + 文件存在性检查 pump 应用，避免 widget 测试触达真实文件。
  Future<void> pumpLibrary(
    WidgetTester tester, {
    required PlatformServices platform,
    List<Meme>? memes,
    ShareNormalized normalized = const ShareNormalized.unchanged(),
  }) async {
    final list = memes ?? List.generate(3, (index) => _meme(index + 1));
    final normalizer = FakeShareNormalizer(normalized);
    await pumpPrismApp(
      tester,
      viewSize: const Size(1400, 900),
      memeCount: list.length,
      gridMemes: list,
      paths: workspace.paths,
      extraOverrides: [
        platformServicesProvider.overrideWithValue(platform),
        shareServiceOverride(
          paths: workspace.paths,
          platformServices: platform,
          normalizer: normalizer,
        ),
      ],
    );
  }

  testWidgets('Android 多选操作条显示「分享」，单张可用', (tester) async {
    final platform = _SharePlatformServices();
    await pumpLibrary(tester, platform: platform);

    await tester.longPress(_tile(1));
    await tester.pumpAndSettle();

    final share = tester.widget<TextButton>(
      find.widgetWithText(TextButton, '分享'),
    );
    expect(share.onPressed, isNotNull);

    await tester.tap(find.widgetWithText(TextButton, '分享'));
    await tester.pumpAndSettle();

    expect(platform.shared, hasLength(1));
    expect(platform.shared.single, endsWith('file1.png'));
  });

  testWidgets('多于 1 张时「分享」灰显（AC-M4-07）', (tester) async {
    final platform = _SharePlatformServices();
    await pumpLibrary(tester, platform: platform);

    await tester.longPress(_tile(1));
    await tester.pumpAndSettle();
    await tester.tap(_tile(2));
    await tester.pumpAndSettle();

    final share = tester.widget<TextButton>(
      find.widgetWithText(TextButton, '分享'),
    );
    expect(share.onPressed, isNull, reason: '多于 1 张时分享禁用');
  });

  testWidgets('桌面端不显示「分享」（AC-M4-08 / FR-M4-07）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final platform = _DesktopPlatformServices();
    await pumpLibrary(tester, platform: platform);

    await tester.longPress(_tile(1));
    await tester.pumpAndSettle();

    expect(find.text('分享'), findsNothing);
    // 悬停快捷条与右键菜单也不含分享项（M3 预留 A-M3-11 闭合口径）。
    await tester.tap(_tile(2), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('分享'), findsNothing);
  });

  testWidgets('分享文件不可读：分类提示（take-out §4.4）', (tester) async {
    final platform = _SharePlatformServices(
      failWith: const FileSystemException('不可读', '/x.png'),
    );
    await pumpLibrary(tester, platform: platform);

    await tester.longPress(_tile(1));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '分享'));
    await tester.pumpAndSettle();

    expect(find.text('文件不可读，无法分享'), findsOneWidget);
    expect(platform.shared, isEmpty);
  });

  testWidgets('分享其他失败：通用提示', (tester) async {
    final platform = _SharePlatformServices(failWith: Exception('boom'));
    await pumpLibrary(tester, platform: platform);

    await tester.longPress(_tile(1));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '分享'));
    await tester.pumpAndSettle();

    expect(find.text('分享失败，请重试'), findsOneWidget);
  });

  testWidgets('多选操作条分享：发出规格化副本路径（#40 / #41）', (tester) async {
    final platform = _SharePlatformServices();
    final memes = [
      _meme(1, isAnimated: true, width: 1600, height: 1200, byteSize: 4 * 1024 * 1024),
    ];
    await pumpLibrary(
      tester,
      platform: platform,
      memes: memes,
      normalized: ShareNormalized.converted(
        bytes: Uint8List.fromList(const [9, 9, 9]),
        extension: 'gif',
      ),
    );

    await tester.longPress(_tile(1));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '分享'));
    await tester.pumpAndSettle();

    expect(platform.shared, hasLength(1));
    final sharedPath = platform.shared.single;
    expect(
      sharedPath,
      isNot(workspace.paths.memeFile('ab/cd/file1.gif').path),
      reason: '分享的是规格化副本，而不是库内原图路径',
    );
    expect(
      sharedPath,
      startsWith('${workspace.paths.tmp.path}/share/'),
      reason: '副本位于 <root>/tmp/share/',
    );
    expect(sharedPath, endsWith('file1.gif'), reason: '保留原文件名与扩展名');
  });

  testWidgets('移动端点按瓦片分享：发出规格化副本路径（#40 / #41）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final platform = _SharePlatformServices();
    final memes = [
      _meme(1, isAnimated: true, width: 1600, height: 1200, byteSize: 4 * 1024 * 1024),
    ];
    await pumpLibrary(
      tester,
      platform: platform,
      memes: memes,
      normalized: ShareNormalized.converted(
        bytes: Uint8List.fromList(const [9, 9, 9]),
        extension: 'gif',
      ),
    );

    await tester.tap(_tile(1));
    await tester.pumpAndSettle();

    expect(platform.shared, hasLength(1));
    expect(
      platform.shared.single,
      startsWith('${workspace.paths.tmp.path}/share/'),
    );
    expect(platform.shared.single, endsWith('file1.gif'));
  });

  testWidgets('规格化失败回退原图并提示可能显示为静图（#40）', (tester) async {
    final platform = _SharePlatformServices();
    final memes = [
      _meme(1, isAnimated: true, width: 1600, height: 1200, byteSize: 4 * 1024 * 1024),
    ];
    await pumpLibrary(
      tester,
      platform: platform,
      memes: memes,
      normalized: const ShareNormalized.failed('压不进可动规格'),
    );

    await tester.longPress(_tile(1));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '分享'));
    await tester.pumpAndSettle();

    expect(platform.shared, hasLength(1));
    expect(platform.shared.single, endsWith('file1.gif'), reason: '回退分享原图');
    expect(platform.shared.single, isNot(contains('/share/')));
    expect(
      find.text('压缩失败，已分享原图，聊天软件可能显示为静图'),
      findsOneWidget,
    );
  });

  testWidgets('原图已在规格内时不提示，直接分享原图路径', (tester) async {
    final platform = _SharePlatformServices();
    final memes = [_meme(1)];
    await pumpLibrary(
      tester,
      platform: platform,
      memes: memes,
      normalized: const ShareNormalized.unchanged(),
    );

    await tester.longPress(_tile(1));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '分享'));
    await tester.pumpAndSettle();

    expect(platform.shared, hasLength(1));
    expect(platform.shared.single, endsWith('file1.png'));
    expect(find.text('压缩失败，已分享原图，聊天软件可能显示为静图'), findsNothing);
  });

  testWidgets('原图文件不存在时提示不可读（既有文案）', (tester) async {
    final platform = _SharePlatformServices();
    final memes = [_meme(1)];
    final normalizer = FakeShareNormalizer(const ShareNormalized.unchanged());
    await pumpPrismApp(
      tester,
      viewSize: const Size(1400, 900),
      memeCount: 1,
      gridMemes: memes,
      paths: workspace.paths,
      extraOverrides: [
        platformServicesProvider.overrideWithValue(platform),
        shareServiceOverride(
          paths: workspace.paths,
          platformServices: platform,
          normalizer: normalizer,
          originalExists: false,
        ),
      ],
    );

    await tester.longPress(_tile(1));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '分享'));
    await tester.pumpAndSettle();

    expect(find.text('文件不可读，无法分享'), findsOneWidget);
    expect(platform.shared, isEmpty);
  });

  test('AppPaths 临时目录即分享副本落点', () {
    final paths = workspace.paths;
    expect(
      AppPaths(root: paths.root, memes: paths.memes, thumbs: paths.thumbs, tmp: paths.tmp, logs: paths.logs).tmp.path,
      endsWith('tmp'),
    );
  });
}
