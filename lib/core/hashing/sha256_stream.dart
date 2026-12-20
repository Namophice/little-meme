import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

/// 计算字节串的 SHA-256（小写 hex）。
String sha256OfBytes(List<int> bytes) => sha256.convert(bytes).toString();

/// 流式计算 SHA-256，避免把大文件整体读入内存。
///
/// 流水线边写中转文件边喂入读出的字节块，拷贝完成后即得哈希，
/// 无需第二次读盘。
Future<String> sha256OfStream(Stream<List<int>> chunks) async {
  final completer = Completer<String>();
  final sink = sha256.startChunkedConversion(_DigestCapture(completer));
  await for (final chunk in chunks) {
    sink.add(chunk);
  }
  sink.close();
  return completer.future;
}

/// 分块转换的输出端：收到最终 [Digest] 后完成 [Completer]。
class _DigestCapture implements Sink<Digest> {
  _DigestCapture(this.completer);

  final Completer<String> completer;

  @override
  void add(Digest data) => completer.complete(data.toString());

  @override
  void close() {}
}

/// 增量 SHA-256 累加器：边读边喂入字节块，[finish] 返回 hex 摘要。
///
/// 供导入流水线在「复制到中转文件」的同一遍里计算哈希。
class Sha256Accumulator {
  final Completer<String> _completer = Completer<String>();
  late final ByteConversionSink _sink;
  bool _closed = false;

  Sha256Accumulator() {
    _sink = sha256.startChunkedConversion(_DigestCapture(_completer));
  }

  void add(List<int> chunk) => _sink.add(chunk);

  /// 结束输入并等待摘要；重复调用无副作用。
  Future<String> finish() {
    if (!_closed) {
      _sink.close();
      _closed = true;
    }
    return _completer.future;
  }
}
