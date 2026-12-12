import 'dart:typed_data';

import 'package:flutter/foundation.dart';

/// 字体内部元数据解析结果（TTF / OTF 的 `name`、`cmap`、`OS/2`、`head` 表）。
@immutable
class SfntFontInfo {
  const SfntFontInfo({
    this.family,
    this.subfamily,
    this.fullName,
    this.weightValue,
    this.italic = false,
    this.codepoints = const {},
  });

  /// 字体族名（优先 name ID 16，其次 ID 1）；解析失败时为 null。
  final String? family;

  final String? subfamily;
  final String? fullName;

  /// OS/2 usWeightClass（100–900）。
  final int? weightValue;

  final bool italic;

  /// cmap 中映射到真实字形的码位集合（用于语言覆盖探测）。
  final Set<int> codepoints;
}

/// 解析 TTF / OTF 字体文件字节，提取名称、字重与字形覆盖信息。
///
/// 只读取 `name`、`cmap`、`OS/2`、`head` 四张表。表缺失时尽量降级
/// （返回空值），只有连 sfnt 头部都无法读取时才抛 [FormatException]。
/// 该函数是纯计算，可放入 isolate 执行（T-F02）。
SfntFontInfo parseSfntFont(Uint8List bytes) {
  if (bytes.length < 12) {
    throw const FormatException('Not a valid sfnt font: data too short.');
  }
  final data = ByteData.sublistView(bytes);
  final numTables = data.getUint16(4);
  if (12 + numTables * 16 > bytes.length) {
    throw const FormatException(
      'Not a valid sfnt font: table directory out of bounds.',
    );
  }

  final tables = <String, ({int offset, int length})>{};
  for (var i = 0; i < numTables; i++) {
    final record = 12 + i * 16;
    final tag = String.fromCharCodes(bytes.sublist(record, record + 4));
    final offset = data.getUint32(record + 8);
    final length = data.getUint32(record + 12);
    tables[tag] = (offset: offset, length: length);
  }

  var family = '';
  var subfamily = '';
  var fullName = '';
  var italic = false;

  final nameTable = tables['name'];
  if (nameTable != null &&
      _inBounds(bytes, nameTable.offset, nameTable.length)) {
    final names = _parseNameTable(data, nameTable.offset, nameTable.length);
    // 优先排版族名（ID 16/17），变量字体与多字重字体族名更稳定；
    // 缺失时回退到传统族名（ID 1/2）。
    family = names.typographicFamily ?? names.family ?? '';
    subfamily = names.typographicSubfamily ?? names.subfamily ?? '';
    fullName = names.fullName ?? '';
    final sub = subfamily.toLowerCase();
    if (sub.contains('italic') || sub.contains('oblique')) {
      italic = true;
    }
  }

  int? weightValue;
  final os2Table = tables['OS/2'];
  if (os2Table != null &&
      os2Table.length >= 6 &&
      _inBounds(bytes, os2Table.offset, 6)) {
    final raw = data.getUint16(os2Table.offset + 4);
    if (raw >= 1 && raw <= 1000) {
      weightValue = raw;
    }
  }

  final headTable = tables['head'];
  if (headTable != null &&
      headTable.length >= 46 &&
      _inBounds(bytes, headTable.offset, 46)) {
    final macStyle = data.getUint16(headTable.offset + 44);
    if (macStyle & 0x2 != 0) {
      italic = true;
    }
  }

  var codepoints = const <int>{};
  final cmapTable = tables['cmap'];
  if (cmapTable != null &&
      _inBounds(bytes, cmapTable.offset, cmapTable.length)) {
    codepoints = _parseCmap(data, cmapTable.offset, cmapTable.length);
  }

  return SfntFontInfo(
    family: family.trim().isEmpty ? null : family.trim(),
    subfamily: subfamily.trim().isEmpty ? null : subfamily.trim(),
    fullName: fullName.trim().isEmpty ? null : fullName.trim(),
    weightValue: weightValue,
    italic: italic,
    codepoints: codepoints,
  );
}

bool _inBounds(Uint8List bytes, int offset, int length) =>
    offset >= 0 && length >= 0 && offset + length <= bytes.length;

// ---- name 表 ----

typedef _ParsedNames = ({
  String? family,
  String? subfamily,
  String? fullName,
  String? typographicFamily,
  String? typographicSubfamily,
});

class _NameEntry {
  _NameEntry(this.value, this.priority);

  final String value;
  final int priority;
}

_NameEntry? _pick(_NameEntry? current, _NameEntry candidate) {
  if (candidate.value.isEmpty) {
    return current;
  }
  if (current == null || candidate.priority > current.priority) {
    return candidate;
  }
  return current;
}

_ParsedNames _parseNameTable(ByteData data, int offset, int length) {
  final count = data.getUint16(offset + 2);
  final stringOffset = data.getUint16(offset + 4);
  final entries = <int, _NameEntry>{};
  for (var i = 0; i < count; i++) {
    final record = offset + 6 + i * 12;
    if (record + 12 > offset + length) {
      break;
    }
    final platformId = data.getUint16(record);
    final encodingId = data.getUint16(record + 2);
    final languageId = data.getUint16(record + 4);
    final nameId = data.getUint16(record + 6);
    final strLength = data.getUint16(record + 8);
    final strOffset = data.getUint16(record + 10);
    final priority = _namePriority(platformId, encodingId, languageId);
    if (priority <= 0 || nameId < 1 || nameId > 255) {
      continue;
    }
    final valueStart = offset + stringOffset + strOffset;
    if (!_inBoundsRange(data, valueStart, strLength, offset, length)) {
      continue;
    }
    final value = _decodeName(
      data,
      valueStart,
      strLength,
      platformId,
      encodingId,
    );
    final picked = _pick(entries[nameId], _NameEntry(value, priority));
    if (picked != null) {
      entries[nameId] = picked;
    }
  }
  return (
    family: entries[1]?.value,
    subfamily: entries[2]?.value,
    fullName: entries[4]?.value,
    typographicFamily: entries[16]?.value,
    typographicSubfamily: entries[17]?.value,
  );
}

/// 名称记录优先级：Windows Unicode（英文优先）> Unicode 平台 > Mac Roman > 其他。
int _namePriority(int platformId, int encodingId, int languageId) {
  if (platformId == 3 && (encodingId == 1 || encodingId == 10)) {
    return languageId == 0x409 ? 100 : 80;
  }
  if (platformId == 0) {
    return 60;
  }
  if (platformId == 1) {
    return 50;
  }
  return 30;
}

String _decodeName(
  ByteData data,
  int offset,
  int length,
  int platformId,
  int encodingId,
) {
  if (length <= 0) {
    return '';
  }
  final isUtf16 = platformId == 0 ||
      (platformId == 3 && (encodingId == 1 || encodingId == 10));
  if (isUtf16 && length >= 2) {
    final count = length ~/ 2;
    final codeUnits = Uint16List(count);
    for (var i = 0; i < count; i++) {
      codeUnits[i] = data.getUint16(offset + i * 2);
    }
    return String.fromCharCodes(codeUnits.where((u) => u != 0xFEFF)).trim();
  }
  // Mac Roman / 其他单字节编码：按 Latin-1 近似解码（ASCII 名称足够）。
  final chars = <int>[];
  for (var i = 0; i < length; i++) {
    chars.add(data.getUint8(offset + i));
  }
  return String.fromCharCodes(chars).trim();
}

bool _inBoundsRange(ByteData data, int start, int length, int tableStart, int tableLength) {
  if (start < tableStart || length < 0) {
    return false;
  }
  // ByteData 自身越界由 getter 抛 RangeError，这里防御性检查转成 false
  // 需要 ByteData 长度，无法直接获取，改用 try-catch 由调用方兜底。
  return start + length <= tableStart + tableLength;
}

// ---- cmap 表 ----

Set<int> _parseCmap(ByteData data, int offset, int length) {
  if (length < 4) {
    return const {};
  }
  final numTables = data.getUint16(offset + 2);
  if (4 + numTables * 8 > length) {
    return const {};
  }
  var bestOffset = -1;
  var bestFormat = -1;
  var bestPriority = 0;
  for (var i = 0; i < numTables; i++) {
    final record = offset + 4 + i * 8;
    final platformId = data.getUint16(record);
    final encodingId = data.getUint16(record + 2);
    final subOffset = data.getUint32(record + 4);
    if (subOffset + 2 > length) {
      continue;
    }
    final format = data.getUint16(offset + subOffset);
    var priority = 1;
    if (platformId == 3 && encodingId == 10 && format == 12) {
      priority = 4;
    } else if (platformId == 0) {
      priority = 3;
    } else if (platformId == 3) {
      priority = 2;
    }
    if (priority > bestPriority) {
      bestPriority = priority;
      bestOffset = offset + subOffset;
      bestFormat = format;
    }
  }
  if (bestOffset < 0) {
    return const {};
  }
  final remaining = length - (bestOffset - offset);
  try {
    return _parseCmapSubtable(data, bestOffset, remaining, bestFormat);
  } on RangeError {
    return const {};
  }
}

Set<int> _parseCmapSubtable(ByteData data, int offset, int length, int format) {
  switch (format) {
    case 0:
      if (length < 262) {
        return const {};
      }
      final result = <int>{};
      for (var i = 0; i < 256; i++) {
        if (data.getUint8(offset + 6 + i) != 0) {
          result.add(i);
        }
      }
      return result;
    case 4:
      return _parseCmapFormat4(data, offset, length);
    case 6:
      if (length < 10) {
        return const {};
      }
      final first = data.getUint16(offset + 6);
      final count = data.getUint16(offset + 8);
      if (10 + count * 2 > length) {
        return const {};
      }
      final result = <int>{};
      for (var i = 0; i < count; i++) {
        if (data.getUint16(offset + 10 + i * 2) != 0) {
          result.add(first + i);
        }
      }
      return result;
    case 12:
      return _parseCmapFormat12(data, offset, length);
    default:
      return const {};
  }
}

Set<int> _parseCmapFormat4(ByteData data, int offset, int length) {
  if (length < 16) {
    return const {};
  }
  final segCount = data.getUint16(offset + 6) ~/ 2;
  if (16 + segCount * 8 > length) {
    return const {};
  }
  final endCodes = offset + 14;
  final startCodes = endCodes + segCount * 2 + 2; // +2 reservedPad
  final idDeltas = startCodes + segCount * 2;
  final idRangeOffsets = idDeltas + segCount * 2;
  final result = <int>{};
  for (var seg = 0; seg < segCount; seg++) {
    final start = data.getUint16(startCodes + seg * 2);
    final end = data.getUint16(endCodes + seg * 2);
    if (start > end) {
      continue;
    }
    final delta = data.getUint16(idDeltas + seg * 2);
    final rangeOffset = data.getUint16(idRangeOffsets + seg * 2);
    for (var cp = start; cp <= end; cp++) {
      if (cp == 0xFFFF) {
        break;
      }
      int gid;
      if (rangeOffset == 0) {
        gid = (cp + delta) & 0xFFFF;
      } else {
        final glyphIndexAddress =
            idRangeOffsets + seg * 2 + rangeOffset + (cp - start) * 2;
        if (glyphIndexAddress + 2 > offset + length) {
          break;
        }
        gid = data.getUint16(glyphIndexAddress);
        if (gid != 0) {
          gid = (gid + delta) & 0xFFFF;
        }
      }
      if (gid != 0) {
        result.add(cp);
      }
    }
  }
  return result;
}

Set<int> _parseCmapFormat12(ByteData data, int offset, int length) {
  if (length < 16) {
    return const {};
  }
  final numGroups = data.getUint32(offset + 12);
  if (16 + numGroups * 12 > length) {
    return const {};
  }
  final result = <int>{};
  for (var g = 0; g < numGroups; g++) {
    final record = offset + 16 + g * 12;
    final start = data.getUint32(record);
    final end = data.getUint32(record + 4);
    final startGlyph = data.getUint32(record + 8);
    for (var cp = start; cp <= end; cp++) {
      if (startGlyph + (cp - start) != 0) {
        result.add(cp);
      }
    }
  }
  return result;
}
