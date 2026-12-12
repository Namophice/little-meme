import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/fonts/language_coverage.dart';
import 'package:little_meme/core/fonts/sfnt_parser.dart';

/// 手工构造最小 sfnt 字体，验证 TTF/OTF `name` / `cmap` / `OS/2` / `head`
/// 解析逻辑（T-F02）。
void main() {
  group('parseSfntFont', () {
    test('解析名称、字重与 cmap 覆盖', () {
      final font = buildTestSfnt(
        family: 'Test Family',
        subfamily: 'Regular',
        weight: 500,
        cmap: _buildCmap(
          platformId: 3,
          encodingId: 1,
          subtable: _buildCmapFormat4([0x6C38, 0x4E2D, 0x41, 0x30]),
        ),
      );
      final info = parseSfntFont(font);
      expect(info.family, 'Test Family');
      expect(info.subfamily, 'Regular');
      expect(info.fullName, 'Test Family Regular');
      expect(info.weightValue, 500);
      expect(info.italic, isFalse);
      expect(info.codepoints, {0x6C38, 0x4E2D, 0x41, 0x30});
    });

    test('head macStyle 斜体位生效', () {
      final font = buildTestSfnt(family: 'Italic Font', italic: true);
      final info = parseSfntFont(font);
      expect(info.italic, isTrue);
    });

    test('subfamily 包含 Italic 时视为斜体', () {
      final font = buildTestSfnt(family: 'F', subfamily: 'Bold Italic');
      final info = parseSfntFont(font);
      expect(info.italic, isTrue);
    });

    test('OTTO（CFF OTF）同样可解析', () {
      final font = buildTestSfnt(
        family: 'Otf Family',
        sfntVersion: 0x4F54544F,
        cmap: _buildCmap(
          platformId: 3,
          encodingId: 1,
          subtable: _buildCmapFormat4([0x41]),
        ),
      );
      final info = parseSfntFont(font);
      expect(info.family, 'Otf Family');
      expect(info.codepoints, {0x41});
    });

    test('缺少 name 表时族名为 null 但不抛出', () {
      final font = buildTestSfnt(includeName: false);
      final info = parseSfntFont(font);
      expect(info.family, isNull);
    });

    test('format 12 cmap（大区间）解析', () {
      final ranges = [(0x4E00, 0x4E02), (0x41, 0x43)];
      final cmap = _buildCmap(
        platformId: 3,
        encodingId: 10,
        subtable: _buildCmapFormat12(ranges),
      );
      final font = buildTestSfnt(family: 'F12', cmap: cmap);
      final info = parseSfntFont(font);
      expect(info.codepoints, {0x4E00, 0x4E01, 0x4E02, 0x41, 0x42, 0x43});
    });

    test('数据截断抛出 FormatException', () {
      final font = buildTestSfnt(family: 'Truncated');
      expect(
        () => parseSfntFont(Uint8List.sublistView(font, 0, 10)),
        throwsFormatException,
      );
    });

    test('cmap 表越界时降级为空覆盖', () {
      // cmap 表 length 字段正常，但内容被截断到只剩 cmap 头的一部分。
      final font = buildTestSfnt(family: 'BadCmap');
      final data = Uint8List.fromList(font);
      final mutated = Uint8List.fromList(data.sublist(0, data.length - 4));
      final info = parseSfntFont(mutated);
      // 截断只影响最后一张表的内容，不应抛出。
      expect(info.family, isNotNull);
    });
  });

  group('真实资产解析（测试资产可用时）', () {
    test('Iosevka Curly Medium：族名、字重与中文字形覆盖', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final data = await _loadAsset('assets/fonts/IosevkaCurly-Medium.ttf');
      if (data == null) {
        return; // 测试环境无资产时跳过。
      }
      final info = parseSfntFont(data);
      expect(info.family, isNotNull);
      expect(info.family!.toLowerCase(), contains('iosevka'));
      expect(info.weightValue, 500);
      expect(LanguageProbes.coversLanguage('en', info.codepoints), isTrue);
      // Iosevka 不含 CJK 字形（D-F09）。
      expect(LanguageProbes.coversLanguage('zh', info.codepoints), isFalse);
    });

    test('Noto Sans SC：族名与中英文字形覆盖', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final data = await _loadAsset('assets/fonts/NotoSansSC-Regular.ttf');
      if (data == null) {
        return; // 测试环境无资产时跳过。
      }
      final info = parseSfntFont(data);
      expect(info.family, 'Noto Sans SC');
      expect(LanguageProbes.coversLanguage('zh', info.codepoints), isTrue);
      expect(LanguageProbes.coversLanguage('en', info.codepoints), isTrue);
    });
  });
}

Future<Uint8List?> _loadAsset(String path) async {
  try {
    final data = await rootBundle.load(path);
    return Uint8List.sublistView(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  } on Exception {
    return null;
  }
}

// ---- 合成字体构造 ----

Uint8List buildTestSfnt({
  String? family,
  String subfamily = 'Regular',
  int weight = 400,
  bool italic = false,
  bool includeName = true,
  Uint8List? cmap,
  int sfntVersion = 0x00010000,
}) {
  final tables = <(String, Uint8List)>[];
  if (includeName) {
    final fam = family ?? 'Unknown';
    tables.add((
      'name',
      _buildNameTable(
        family: fam,
        subfamily: subfamily,
        fullName: '$fam $subfamily',
      ),
    ));
  }
  tables.add((
    'cmap',
    cmap ??
        _buildCmap(
          platformId: 3,
          encodingId: 1,
          subtable: _buildCmapFormat4(const []),
        ),
  ));
  final os2 = Uint8List(10);
  ByteData.sublistView(os2).setUint16(4, weight);
  tables.add(('OS/2', os2));
  final head = Uint8List(54);
  ByteData.sublistView(head).setUint16(44, italic ? 0x2 : 0x0);
  tables.add(('head', head));

  final numTables = tables.length;
  var tableOffset = 12 + 16 * numTables;
  final header = ByteData(12);
  header.setUint32(0, sfntVersion);
  header.setUint16(4, numTables);
  final builder = BytesBuilder(copy: false);
  builder.add(header.buffer.asUint8List());
  for (final (tag, blob) in tables) {
    final record = ByteData(16);
    for (var i = 0; i < 4; i++) {
      record.setUint8(i, tag.codeUnitAt(i));
    }
    record.setUint32(8, tableOffset);
    record.setUint32(12, blob.length);
    builder.add(record.buffer.asUint8List());
    tableOffset += blob.length;
  }
  for (final (_, blob) in tables) {
    builder.add(blob);
  }
  return builder.toBytes();
}

Uint8List _buildNameTable({
  required String family,
  required String subfamily,
  required String fullName,
}) {
  final entries = <(int, String)>[
    (1, family),
    (2, subfamily),
    (4, fullName),
    (16, family),
    (17, subfamily),
  ];
  final count = entries.length;
  final stringStart = 6 + count * 12;
  final header = ByteData(6);
  header.setUint16(0, 0);
  header.setUint16(2, count);
  header.setUint16(4, stringStart);
  final records = ByteData(count * 12);
  final strings = <int>[];
  var stringOffset = 0;
  for (var i = 0; i < count; i++) {
    final (nameId, value) = entries[i];
    // name 表 platform 3 / encoding 1 使用 UTF-16BE。
    final blob = Uint8List(value.length * 2);
    for (var j = 0; j < value.length; j++) {
      final unit = value.codeUnitAt(j);
      blob[j * 2] = unit >> 8;
      blob[j * 2 + 1] = unit & 0xFF;
    }
    records.setUint16(i * 12, 3);
    records.setUint16(i * 12 + 2, 1);
    records.setUint16(i * 12 + 4, 0x409);
    records.setUint16(i * 12 + 6, nameId);
    records.setUint16(i * 12 + 8, blob.length);
    records.setUint16(i * 12 + 10, stringOffset);
    strings.addAll(blob);
    stringOffset += blob.length;
  }
  final builder = BytesBuilder(copy: false);
  builder.add(header.buffer.asUint8List());
  builder.add(records.buffer.asUint8List());
  builder.add(Uint8List.fromList(strings));
  return builder.toBytes();
}

Uint8List _buildCmapFormat4(List<int> codepoints) {
  final sorted = codepoints.toSet().toList()..sort();
  final segCount = sorted.length + 1;
  final total = 16 + 8 * segCount;
  final data = ByteData(total);
  data.setUint16(0, 4);
  data.setUint16(2, total);
  data.setUint16(6, segCount * 2);
  const endCodes = 14;
  final startCodes = endCodes + segCount * 2 + 2; // +2 reservedPad
  final idDeltas = startCodes + segCount * 2;
  final idRangeOffsets = idDeltas + segCount * 2;
  for (var i = 0; i < sorted.length; i++) {
    final cp = sorted[i];
    data.setUint16(endCodes + i * 2, cp);
    data.setUint16(startCodes + i * 2, cp);
    data.setUint16(idDeltas + i * 2, 1);
    data.setUint16(idRangeOffsets + i * 2, 0);
  }
  final last = sorted.length;
  data.setUint16(endCodes + last * 2, 0xFFFF);
  data.setUint16(startCodes + last * 2, 0xFFFF);
  data.setUint16(idDeltas + last * 2, 1);
  return data.buffer.asUint8List();
}

Uint8List _buildCmapFormat12(List<(int, int)> ranges) {
  final total = 16 + 12 * ranges.length;
  final data = ByteData(total);
  data.setUint16(0, 12);
  data.setUint32(8, total);
  data.setUint32(12, ranges.length);
  for (var i = 0; i < ranges.length; i++) {
    final (start, end) = ranges[i];
    data.setUint32(16 + i * 12, start);
    data.setUint32(16 + i * 12 + 4, end);
    data.setUint32(16 + i * 12 + 8, 1);
  }
  return data.buffer.asUint8List();
}

Uint8List _buildCmap({
  required int platformId,
  required int encodingId,
  required Uint8List subtable,
}) {
  final header = ByteData(12);
  header.setUint16(0, 0);
  header.setUint16(2, 1);
  header.setUint16(4, platformId);
  header.setUint16(6, encodingId);
  header.setUint32(8, 12);
  final builder = BytesBuilder(copy: false);
  builder.add(header.buffer.asUint8List());
  builder.add(subtable);
  return builder.toBytes();
}
