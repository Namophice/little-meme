import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/core/db/app_database.dart' show Meme;
import 'package:little_meme/core/image/share_normalizer.dart';
import 'package:little_meme/core/image/share_policy.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/features/takeout/application/share_service.dart';
import 'package:little_meme/platform/platform_services.dart';
import 'package:path/path.dart' as p;

/// 记录分享路径的假平台服务。
class _ShareRecorder implements PlatformServices {
  final List<String> shared = <String>[];

  Object? failWith;

  /// 分享时文件是否存在（临时副本在分享面板拉起后即被清理）。
  bool? existedAtShare;

  @override
  bool get supportsSystemShare => true;

  @override
  Future<void> copyImage(String absolutePath) async {}

  @override
  Future<void> shareImage(String absolutePath) async {
    final error = failWith;
    if (error != null) {
      throw error;
    }
    existedAtShare = File(absolutePath).existsSync();
    shared.add(absolutePath);
  }
}

/// 固定返回的假规格化器：记录入参，返回预设结果。
class _FakeNormalizer {
  _FakeNormalizer(this.result);

  ShareNormalized result;
  final List<MemeShape> shapes = <MemeShape>[];
  final List<Uint8List> sources = <Uint8List>[];

  Future<ShareNormalized> call(Uint8List source, {required MemeShape shape}) async {
    sources.add(source);
    shapes.add(shape);
    return result;
  }
}

Meme _meme({
  required String fileName,
  required String format,
  required bool isAnimated,
  required int width,
  required int height,
  required int byteSize,
}) => Meme(
  id: 1,
  fileName: fileName,
  thumbName: null,
  contentHash: 'hash',
  format: format,
  isAnimated: isAnimated,
  width: width,
  height: height,
  byteSize: byteSize,
  importedAt: 0,
  favoritedAt: null,
);

/// 超大 GIF（1600×1200、多帧），用来触发动图规格化。
Uint8List _bigGif() {
  final first = img.Image(width: 1600, height: 1200);
  img.fill(first, color: img.ColorRgb8(255, 0, 0));
  first.frameDuration = 100;
  for (var i = 1; i < 4; i++) {
    final frame = img.Image(width: 1600, height: 1200);
    img.fill(frame, color: img.ColorRgb8(0, 0, (i * 60) % 256));
    frame.frameDuration = 100;
    first.addFrame(frame);
  }
  return img.encodeGif(first);
}

void main() {
  late Directory root;
  late AppPaths paths;
  late _ShareRecorder platform;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('little_meme_share_test_');
    paths = AppPaths(
      root: root,
      memes: Directory(p.join(root.path, 'memes')),
      thumbs: Directory(p.join(root.path, 'thumbs')),
      tmp: Directory(p.join(root.path, 'tmp')),
      logs: Directory(p.join(root.path, 'logs')),
    );
    await paths.ensureLayout();
    platform = _ShareRecorder();
  });

  tearDown(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  Future<File> writeMeme(String relativePath, Uint8List bytes) async {
    final file = paths.memeFile(relativePath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  test('动图先解码判定：原图达标时零拷贝，直接分享原图路径', () async {
    final original = await writeMeme(
      'ab/cd/small.gif',
      Uint8List.fromList(const [1, 2, 3]),
    );
    final normalizer = _FakeNormalizer(const ShareNormalized.unchanged());
    final service = ShareService(
      paths: paths,
      platformServices: platform,
      normalizer: normalizer.call,
    );

    final outcome = await service.share(
      _meme(
        fileName: 'ab/cd/small.gif',
        format: 'gif',
        isAnimated: true,
        width: 200,
        height: 150,
        byteSize: 3,
      ),
    );

    expect(outcome, ShareOutcome.original);
    expect(platform.shared, [original.path]);
    // 动图的帧数 / 总时长库内没有记录，必须解码后才能确认是否达标；
    // 达标即零拷贝，既不写临时副本，也不改变分享路径。
    expect(normalizer.shapes, hasLength(1));
    expect(Directory(p.join(paths.tmp.path, 'share')).existsSync(), isFalse);
  });

  test('需要规格化时在 tmp/share 生成副本并分享，原图不动', () async {
    final source = _bigGif();
    final original = await writeMeme('ab/cd/big.gif', source);
    final converted = Uint8List.fromList(const [9, 9, 9]);
    final normalizer = _FakeNormalizer(
      ShareNormalized.converted(bytes: converted, extension: 'gif'),
    );
    final service = ShareService(
      paths: paths,
      platformServices: platform,
      normalizer: normalizer.call,
    );

    final outcome = await service.share(
      _meme(
        fileName: 'ab/cd/big.gif',
        format: 'gif',
        isAnimated: true,
        width: 1600,
        height: 1200,
        byteSize: source.length,
      ),
    );

    expect(outcome, ShareOutcome.normalized);
    expect(platform.shared, hasLength(1));
    final sharedPath = platform.shared.single;
    expect(p.basename(sharedPath), 'big.gif', reason: '保留原文件名与扩展名');
    expect(
      p.isWithin(p.join(paths.tmp.path, 'share'), sharedPath),
      isTrue,
      reason: '临时副本落在 <root>/tmp/share/，而不是 cache/share_plus',
    );
    expect(sharedPath, isNot(contains('share_plus')));
    expect(platform.existedAtShare, isTrue, reason: '分享时副本已存在');
    expect(File(sharedPath).existsSync(), isFalse, reason: '分享后清理副本');

    // 原图未被改动。
    expect(await original.readAsBytes(), source);

    // 规格化入参来自库内记录。
    expect(normalizer.shapes, hasLength(1));
    expect(normalizer.shapes.single.format, 'gif');
    expect(normalizer.shapes.single.isAnimated, isTrue);
    expect(normalizer.shapes.single.width, 1600);
    expect(normalizer.shapes.single.byteSize, source.length);
  });

  test('规格化失败时回退原图并返回 originalFallback', () async {
    final source = _bigGif();
    final original = await writeMeme('ab/cd/big.gif', source);
    final normalizer = _FakeNormalizer(const ShareNormalized.failed('压不进规格'));
    final service = ShareService(
      paths: paths,
      platformServices: platform,
      normalizer: normalizer.call,
    );

    final outcome = await service.share(
      _meme(
        fileName: 'ab/cd/big.gif',
        format: 'gif',
        isAnimated: true,
        width: 1600,
        height: 1200,
        byteSize: source.length,
      ),
    );

    expect(outcome, ShareOutcome.originalFallback);
    expect(platform.shared, [original.path]);
  });

  test('规格化抛异常时回退原图，不抛出', () async {
    final source = _bigGif();
    final original = await writeMeme('ab/cd/big.gif', source);
    final service = ShareService(
      paths: paths,
      platformServices: platform,
      normalizer: (source, {required shape}) async => throw StateError('boom'),
    );

    final outcome = await service.share(
      _meme(
        fileName: 'ab/cd/big.gif',
        format: 'gif',
        isAnimated: true,
        width: 1600,
        height: 1200,
        byteSize: source.length,
      ),
    );

    expect(outcome, ShareOutcome.originalFallback);
    expect(platform.shared, [original.path]);
  });

  test('系统分享失败时异常原样抛出，临时副本仍被清理', () async {
    final source = _bigGif();
    await writeMeme('ab/cd/big.gif', source);
    platform.failWith = const FileSystemException('分享目标不可用');
    final normalizer = _FakeNormalizer(
      ShareNormalized.converted(
        bytes: Uint8List.fromList(const [1]),
        extension: 'gif',
      ),
    );
    final service = ShareService(
      paths: paths,
      platformServices: platform,
      normalizer: normalizer.call,
    );

    await expectLater(
      service.share(
        _meme(
          fileName: 'ab/cd/big.gif',
          format: 'gif',
          isAnimated: true,
          width: 1600,
          height: 1200,
          byteSize: source.length,
        ),
      ),
      throwsA(isA<FileSystemException>()),
    );

    final shareDir = Directory(p.join(paths.tmp.path, 'share'));
    expect(shareDir.listSync(), isEmpty, reason: '失败后也不残留临时副本');
  });

  test('原图不存在时抛 FileSystemException（既有文案）', () async {
    final service = ShareService(paths: paths, platformServices: platform);

    await expectLater(
      service.share(
        _meme(
          fileName: 'ab/cd/missing.gif',
          format: 'gif',
          isAnimated: true,
          width: 2000,
          height: 2000,
          byteSize: 3 * 1024 * 1024,
        ),
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(platform.shared, isEmpty);
  });

  test('分享时清理上次残留的临时副本', () async {
    final shareDir = Directory(p.join(paths.tmp.path, 'share'));
    await shareDir.create(recursive: true);
    final stale = File(p.join(shareDir.path, 'old.gif'));
    await stale.writeAsBytes(const [1, 2, 3], flush: true);
    await stale.setLastModified(DateTime.now().subtract(const Duration(hours: 2)));

    final source = _bigGif();
    await writeMeme('ab/cd/big.gif', source);
    final service = ShareService(
      paths: paths,
      platformServices: platform,
      normalizer: _FakeNormalizer(
        ShareNormalized.converted(
          bytes: Uint8List.fromList(const [1]),
          extension: 'gif',
        ),
      ).call,
    );

    await service.share(
      _meme(
        fileName: 'ab/cd/big.gif',
        format: 'gif',
        isAnimated: true,
        width: 1600,
        height: 1200,
        byteSize: source.length,
      ),
    );

    expect(stale.existsSync(), isFalse, reason: '超过 1 小时的残留副本被清理');
  });

  test('不超规格的静态图直接分享原图（不调用规格化）', () async {
    final original = await writeMeme(
      'ab/cd/photo.png',
      Uint8List.fromList(const [1, 2, 3]),
    );
    final normalizer = _FakeNormalizer(
      const ShareNormalized.failed('不应被调用'),
    );
    final service = ShareService(
      paths: paths,
      platformServices: platform,
      normalizer: normalizer.call,
    );

    final outcome = await service.share(
      _meme(
        fileName: 'ab/cd/photo.png',
        format: 'png',
        isAnimated: false,
        width: 800,
        height: 600,
        byteSize: 3,
      ),
    );

    expect(outcome, ShareOutcome.original);
    expect(platform.shared, [original.path]);
    expect(normalizer.shapes, isEmpty);
  });

  test('SharePolicy 与服务判定一致：APNG 动图不做规格化', () async {
    final original = await writeMeme(
      'ab/cd/anim.png',
      Uint8List.fromList(const [1, 2, 3]),
    );
    final normalizer = _FakeNormalizer(const ShareNormalized.failed('不应被调用'));
    final service = ShareService(
      paths: paths,
      platformServices: platform,
      normalizer: normalizer.call,
    );

    final outcome = await service.share(
      _meme(
        fileName: 'ab/cd/anim.png',
        format: 'png',
        isAnimated: true,
        width: 4000,
        height: 4000,
        byteSize: 9 * 1024 * 1024,
      ),
    );

    expect(outcome, ShareOutcome.original);
    expect(platform.shared, [original.path]);
    expect(normalizer.shapes, isEmpty);
    expect(
      SharePolicy.isNormalizableAnimated(format: 'png', isAnimated: true),
      isFalse,
    );
  });
}
