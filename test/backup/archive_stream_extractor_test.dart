import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/backup/data/archive_stream_extractor.dart';

/// 保留 [IOSink.add] 入参引用的假 sink：只在测试读取时才真正消费字节，
/// 从而确定性复现 issue #30 的竞态——若实现把复用缓冲区的 `sublistView`
/// 交给 `add`，后续 `readInto` 覆盖底层存储后，这里保存的引用会被污染。
class _RetainingSink implements IOSink {
  final List<List<int>> _chunks = [];

  List<int> get collectedBytes => [
    for (final chunk in _chunks) ...chunk,
  ];

  @override
  void add(List<int> data) {
    _chunks.add(data);
  }

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async {}

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future get done async {}

  @override
  late Encoding encoding = utf8;

  @override
  void write(Object? obj) {}

  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) {}

  @override
  void writeCharCode(int charCode) {}

  @override
  void writeln([Object? obj = '']) {}
}

void main() {
  test('extractArchiveStream 对复用缓冲区竞态保持逐字节一致', () async {
    // 非周期、跨多个 64 KiB 块的数据，确保被污染时能立即暴露。
    final bytes = Uint8List.fromList(
      List.generate(200 * 1024, (i) => ((i * 73) + (i >> 3)) & 0xff),
    );
    final input = InputMemoryStream(bytes);
    final sink = _RetainingSink();

    final hash = await extractArchiveStream(input, sink);

    expect(sink.collectedBytes, bytes);
    expect(hash, isNotEmpty);
  });
}
