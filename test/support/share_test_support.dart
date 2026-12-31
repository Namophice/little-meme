import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:image/image.dart' as img;
import 'package:little_meme/core/image/share_normalizer.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/features/takeout/application/share_service.dart';
import 'package:path/path.dart' as p;

/// 分享入口测试的假件与临时库目录（Issue #40 / #41）。
///
/// widget 测试跑在 FakeAsync 中，真实文件 I/O 会挂起：因此这里提供
/// 「不读真实文件」的分享服务（注入规格化结果、文件存在性与副本路径）。
class ShareTestWorkspace {
  ShareTestWorkspace._(this.root, this.paths);

  final Directory root;
  final AppPaths paths;

  static ShareTestWorkspace create() {
    final root = Directory.systemTemp.createTempSync('little_meme_share_entry_');
    return ShareTestWorkspace._(
      root,
      AppPaths(
        root: root,
        memes: Directory(p.join(root.path, 'memes')),
        thumbs: Directory(p.join(root.path, 'thumbs')),
        tmp: Directory(p.join(root.path, 'tmp')),
        logs: Directory(p.join(root.path, 'logs')),
      ),
    );
  }

  Future<void> ensureLayout() => paths.ensureLayout();

  /// 写入一张库内原图，返回其相对 `memes/` 的路径。
  Future<String> writeMeme(String relativePath, List<int> bytes) async {
    final file = paths.memeFile(relativePath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    return relativePath;
  }

  void dispose() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  }
}

/// 记录调用并返回预设结果的假规格化器。
class FakeShareNormalizer {
  FakeShareNormalizer(this.result);

  ShareNormalized result;
  final List<MemeShape> shapes = <MemeShape>[];
  final List<List<int>> sources = <List<int>>[];

  Future<ShareNormalized> call(List<int> source, {required MemeShape shape}) async {
    sources.add(source);
    shapes.add(shape);
    return result;
  }
}

/// widget 测试用的分享服务覆盖：原图路径与临时副本路径不触达真实文件系统。
Override shareServiceOverride({
  required AppPaths paths,
  required dynamic platformServices,
  required FakeShareNormalizer normalizer,
  bool originalExists = true,
}) {
  return shareServiceProvider.overrideWithValue(
    ShareService(
      paths: paths,
      platformServices: platformServices,
      normalizer: normalizer.call,
      fileExists: (_) async => originalExists,
      readBytes: (_) async => Uint8List.fromList(const [1, 2, 3]),
      writeTempCopy: (original, meme, normalized) async {
        final code = p.basenameWithoutExtension(original.path);
        final extension = normalized.extension ??
            p.extension(original.path).replaceFirst('.', '');
        return File(p.join(paths.tmp.path, 'share', '$code.$extension'));
      },
      deleteQuietly: (_) async {},
    ),
  );
}

/// 多帧 GIF 字节（用作“超大动图”的占位内容）。
List<int> animatedGifBytes({int width = 1600, int height = 1200}) {
  final first = img.Image(width: width, height: height);
  img.fill(first, color: img.ColorRgb8(255, 0, 0));
  first.frameDuration = 100;
  final second = img.Image(width: width, height: height);
  img.fill(second, color: img.ColorRgb8(0, 0, 255));
  second.frameDuration = 100;
  first.addFrame(second);
  return img.encodeGif(first);
}
