import 'dart:io' show FileSystemException;

import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/widgets.dart' show Size, ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart' show Meme;
import 'package:little_meme/platform/platform_services.dart';
import 'package:prism_ui/prism_ui.dart';

import '../support/pump_prism_app.dart';

/// 记录分享调用的假平台服务。
class _SharePlatformServices implements PlatformServices {
  _SharePlatformServices({this.failWith});

  final Object? failWith;
  final List<String> shared = [];

  @override
  bool get supportsQuickPanel => true;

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

/// Android 单张系统分享与桌面收口（FR-M4-06 / FR-M4-07，AC-M4-07/08）。
void main() {
  Future<void> pumpLibrary(
    WidgetTester tester, {
    required PlatformServices platform,
    int memeCount = 3,
  }) {
    return pumpPrismApp(
      tester,
      viewSize: const Size(1400, 900),
      memeCount: memeCount,
      gridMemes: List.generate(memeCount, (index) => _meme(index + 1)),
      extraOverrides: [
        platformServicesProvider.overrideWithValue(platform),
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
}
