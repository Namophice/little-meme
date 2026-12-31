import 'dart:io' show File, FileSystemException;

import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../platform_services.dart';
import '../super_clipboard_writer.dart';

/// 未知扩展名的兜底类型：接收端按文件处理，不会被误当图片解码。
const String unknownImageMimeType = 'application/octet-stream';

/// 由扩展名显式推导分享用的 MIME 类型（Issue #40）。
///
/// 不再依赖 share_plus 的 `lookupMimeType` 按路径推导：扩展名来自库内真实
/// 格式（导入时按魔数嗅探保留），显式声明可避免接收端拿到 `*/*` 而降级。
/// 公开为纯函数以便单元测试。
String shareMimeTypeForPath(String path) {
  final extension = p.extension(path).toLowerCase().replaceFirst('.', '');
  return switch (extension) {
    'gif' => 'image/gif',
    'png' => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    'webp' => 'image/webp',
    _ => unknownImageMimeType,
  };
}

/// Android 端系统集成实现。
///
/// 剪贴板：`super_clipboard` 写入原文件字节 + PNG（D-C04）。
/// 分享：通过 `FileProvider` 暴露缓存副本，使用 `share_plus` 调起系统分享，
/// 并由这里显式声明 MIME（#40）。**规格化在分享准备阶段完成**
/// （`ShareService`，take-out §4.4）：动图压进聊天软件的可动规格、大图压缩，
/// 原图不动，这里只负责类型声明与系统分享面板。
final class AndroidPlatformServices implements PlatformServices {
  const AndroidPlatformServices();

  @override
  bool get supportsSystemShare => true;

  @override
  Future<void> copyImage(String absolutePath) =>
      writeImageToClipboard(absolutePath);

  @override
  Future<void> shareImage(String absolutePath) async {
    final file = File(absolutePath);
    if (!file.existsSync()) {
      throw FileSystemException('分享文件不存在', absolutePath);
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(absolutePath, mimeType: shareMimeTypeForPath(absolutePath))],
      ),
    );
  }
}
