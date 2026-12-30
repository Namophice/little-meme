import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/widgets.dart' show ClipRRect, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart' show Meme;
import 'package:little_meme/core/image/share_normalizer.dart';
import 'package:little_meme/features/common/widgets/diagonal_stripes.dart';
import 'package:little_meme/features/library/presentation/meme_grid.dart';
import 'package:little_meme/platform/platform_services.dart';

import '../support/pump_prism_app.dart';
import '../support/share_test_support.dart';

/// 点按平台分叉与斜线图片框测试（FR-UX15 / FR-UX18 / AC-UX17 / AC-UX19）。
class _RecordingPlatformServices implements PlatformServices {
  final List<String> copied = <String>[];
  final List<String> shared = <String>[];

  @override
  bool get supportsSystemShare => true;

  @override
  Future<void> copyImage(String absolutePath) async {
    copied.add(absolutePath);
  }

  @override
  Future<void> shareImage(String absolutePath) async {
    shared.add(absolutePath);
  }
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

void main() {
  testWidgets('移动端点按瓦片唤起系统分享（AC-UX17）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final fake = _RecordingPlatformServices();
    // 分享准备会涉及文件与编解码（Issue #40），widget 测试注入假规格化器与
    // 文件存在性检查，避免在 FakeAsync 中挂起。
    final workspace = ShareTestWorkspace.create();
    addTearDown(workspace.dispose);
    final normalizer = FakeShareNormalizer(const ShareNormalized.unchanged());
    await pumpPrismApp(
      tester,
      viewSize: const Size(400, 800),
      memeCount: 1,
      gridMemes: [_meme(1)],
      paths: workspace.paths,
      extraOverrides: [
        platformServicesProvider.overrideWithValue(fake),
        shareServiceOverride(
          paths: workspace.paths,
          platformServices: fake,
          normalizer: normalizer,
        ),
      ],
    );

    final tile = find.descendant(
      of: find.byType(MemeGrid),
      matching: find.byType(ClipRRect),
    );
    await tester.tap(tile.first);
    await tester.pumpAndSettle();

    expect(fake.shared, hasLength(1));
    expect(fake.shared.single, contains('file1.png'));
    expect(fake.copied, isEmpty, reason: '移动端不再点按复制（D-UX15）');
  });

  testWidgets('瓦片图片框含斜线纹底层（AC-UX19）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pumpPrismApp(
      tester,
      viewSize: const Size(1400, 900),
      memeCount: 2,
      gridMemes: [_meme(1), _meme(2)],
    );

    // 每个瓦片一层斜线纹底，垫在棋盘格之下（D-UX17）。
    expect(
      find.descendant(
        of: find.byType(MemeGrid),
        matching: find.byType(DiagonalStripes),
      ),
      findsNWidgets(2),
    );
  });
}
