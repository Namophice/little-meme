import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';

import '../../../core/hashing/sha256_stream.dart';

/// 把归档条目的输入流 [input] 写入 [sink]，同时流式计算 SHA-256 并返回。
///
/// 这是 [BackupArchive] 解压原图的核心循环。之所以单独成文件，是为了能被
/// 独立测试，并用一个「保留 `sink.add` 入参引用、最后才读取」的假 sink
/// 确定性复现 issue #30 的竞态，而不是依赖平台的文件写入时序。
///
/// 关键约束：读取缓冲区可以复用，但每一块必须先复制出独立的 [Uint8List]，
/// 再同时交给哈希累加器与 [sink]。不得直接传入复用缓冲区的 `sublistView`，
/// 否则 [IOSink.add] 异步持有该视图、下一轮 `readInto` 覆盖底层存储时，
/// 已排队但尚未落盘的数据会被污染（前部 64 KiB 周期重复、末尾保留的坏图）。
Future<String> extractArchiveStream(InputStream input, IOSink sink) async {
  const chunkSize = 1 << 16;
  final buffer = Uint8List(chunkSize);
  final accumulator = Sha256Accumulator();
  try {
    while (true) {
      final got = input.readInto(buffer, 0, chunkSize);
      if (got <= 0) {
        break;
      }
      // 复制出独立块：累加器与 sink 都不再与复用缓冲区共享底层存储。
      final chunk = Uint8List.fromList(buffer.sublist(0, got));
      accumulator.add(chunk);
      sink.add(chunk);
    }
    await sink.flush();
  } finally {
    await sink.close();
  }
  return accumulator.finish();
}
