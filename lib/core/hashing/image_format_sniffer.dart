import 'dart:typed_data';

/// 支持导入的图片格式。
enum ImageFormat { png, jpg, webp, gif }

/// 由格式得到入库文件扩展名（不含点）。
String fileExtensionFor(ImageFormat format) => switch (format) {
  ImageFormat.png => 'png',
  ImageFormat.jpg => 'jpg',
  ImageFormat.webp => 'webp',
  ImageFormat.gif => 'gif',
};

/// 魔数嗅探结果（D-P08：读前 4 KB）。
class ImageSignature {
  const ImageSignature({required this.format, required this.mayBeAnimated});

  final ImageFormat format;

  /// 仅基于文件头的提示性判断；APNG 的 `acTL` 与动态 WebP 的 `ANIM`
  /// 分块可能出现在前 4 KB 之外，最终 `isAnimated` 以解码探测为准。
  final bool mayBeAnimated;
}

/// 通过文件头识别图片格式；不认识的格式返回 null。
ImageSignature? sniffImageHeader(Uint8List header) {
  if (header.length < 8) {
    return null;
  }

  // PNG：89 50 4E 47 0D 0A 1A 0A
  if (_startsWith(header, 0, _pngSignature)) {
    return ImageSignature(
      format: ImageFormat.png,
      mayBeAnimated: _containsPngChunk(header, 'acTL'),
    );
  }

  // JPEG：FF D8 FF
  if (_startsWith(header, 0, _jpegSignature)) {
    return const ImageSignature(format: ImageFormat.jpg, mayBeAnimated: false);
  }

  // GIF87a / GIF89a
  if (_startsWith(header, 0, _gif87Signature) ||
      _startsWith(header, 0, _gif89Signature)) {
    return const ImageSignature(format: ImageFormat.gif, mayBeAnimated: true);
  }

  // WebP：RIFF .... WEBP
  if (_startsWith(header, 0, _riffSignature) &&
      _startsWith(header, 8, _webpSignature)) {
    return ImageSignature(
      format: ImageFormat.webp,
      mayBeAnimated: _containsWebPChunk(header, 'ANIM'),
    );
  }

  return null;
}

bool _startsWith(Uint8List data, int offset, List<int> pattern) {
  if (offset + pattern.length > data.length) {
    return false;
  }
  for (var i = 0; i < pattern.length; i++) {
    if (data[offset + i] != pattern[i]) {
      return false;
    }
  }
  return true;
}

/// 在 PNG 分块结构中查找四字符类型（分块布局：长度 + 类型 + 数据 + CRC）。
bool _containsPngChunk(Uint8List header, String fourCc) {
  var offset = 8; // 跳过 8 字节签名
  while (offset + 8 <= header.length) {
    final length = _readUint32BigEndian(header, offset);
    final typeOffset = offset + 4;
    if (_asciiEquals(header, typeOffset, fourCc)) {
      return true;
    }
    offset = typeOffset + 4 + length + 4; // 类型 + 数据 + CRC
  }
  return false;
}

/// 在 WebP（RIFF）分块结构中查找四字符类型（分块布局：类型 + 长度 + 数据）。
bool _containsWebPChunk(Uint8List header, String fourCc) {
  var offset = 12; // 跳过 RIFF 头与 WEBP 签名
  while (offset + 8 <= header.length) {
    if (_asciiEquals(header, offset, fourCc)) {
      return true;
    }
    final length = _readUint32BigEndian(header, offset + 4);
    final padded = length + (length.isOdd ? 1 : 0); // 数据按偶数对齐
    offset += 8 + padded;
  }
  return false;
}

int _readUint32BigEndian(Uint8List data, int offset) =>
    (data[offset] << 24) |
    (data[offset + 1] << 16) |
    (data[offset + 2] << 8) |
    data[offset + 3];

bool _asciiEquals(Uint8List data, int offset, String text) {
  if (offset + text.length > data.length) {
    return false;
  }
  for (var i = 0; i < text.length; i++) {
    if (data[offset + i] != text.codeUnitAt(i)) {
      return false;
    }
  }
  return true;
}

const _pngSignature = <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
const _jpegSignature = <int>[0xFF, 0xD8, 0xFF];
const _gif87Signature = <int>[0x47, 0x49, 0x46, 0x38, 0x37, 0x61];
const _gif89Signature = <int>[0x47, 0x49, 0x46, 0x38, 0x39, 0x61];
const _riffSignature = <int>[0x52, 0x49, 0x46, 0x46];
const _webpSignature = <int>[0x57, 0x45, 0x42, 0x50];
