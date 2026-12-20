import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:super_clipboard/super_clipboard.dart';

import '../core/hashing/image_format_sniffer.dart';
import '../core/logging/app_logger.dart';

/// PNG 兜底转码的大小上限（R-02）；超过只写原文件字节，避免卡顿。
const int maxPngFallbackBytes = 32 * 1024 * 1024;

/// 剪贴板副本：格式 + 字节（按保真度降序，原文件字节在前）。
class ClipboardRendition {
  const ClipboardRendition(this.format, this.bytes);

  final FileFormat format;

  final Uint8List bytes;
}

/// 将库内图片写入系统剪贴板（click-copy.md §3，D-C02）。
///
/// 主格式为原文件字节（动图保留动画）；非 PNG 时另附一帧 PNG 兜底，
/// 保证只认 PNG/DIB 的应用至少能粘贴出静态图。Windows 的 DIB/DIBV5
/// 由 super_clipboard 从 PNG 合成。
Future<void> writeImageToClipboard(String absolutePath) async {
  final bytes = await File(absolutePath).readAsBytes();
  final clipboard = SystemClipboard.instance;
  if (clipboard == null) {
    throw UnsupportedError('System clipboard is unavailable.');
  }
  final item = DataWriterItem(suggestedName: p.basename(absolutePath));
  for (final rendition in await buildImageRenditions(bytes)) {
    item.add(rendition.format(rendition.bytes));
  }
  await clipboard.write([item]);
}

/// 计算剪贴板多格式副本：原文件字节优先，PNG 兜底殿后。
///
/// PNG 原样即兜底；超大文件跳过转码（R-02）；兜底解码失败不阻断复制，
/// 只记日志。
Future<List<ClipboardRendition>> buildImageRenditions(Uint8List bytes) async {
  final signature = sniffImageHeader(bytes);
  if (signature == null) {
    throw const FormatException('无法识别图片格式');
  }
  final primary = switch (signature.format) {
    ImageFormat.png => Formats.png,
    ImageFormat.jpg => Formats.jpeg,
    ImageFormat.gif => Formats.gif,
    ImageFormat.webp => Formats.webp,
  };
  final renditions = <ClipboardRendition>[
    ClipboardRendition(primary, bytes),
  ];
  if (signature.format == ImageFormat.png ||
      bytes.length > maxPngFallbackBytes) {
    return renditions;
  }
  final fallback = await _encodeStaticPng(bytes);
  if (fallback != null) {
    renditions.add(ClipboardRendition(Formats.png, fallback));
  }
  return renditions;
}

/// 动图取首帧、静态图整体转码为 PNG；失败返回 null。
Future<Uint8List?> _encodeStaticPng(Uint8List bytes) async {
  try {
    return await Isolate.run(() {
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        return null;
      }
      return img.encodePng(img.bakeOrientation(decoded));
    });
  } catch (error, stackTrace) {
    AppLogger.warning('剪贴板 PNG 兜底转码失败：$error');
    AppLogger.logger.fine('PNG fallback stack', error, stackTrace);
    return null;
  }
}
