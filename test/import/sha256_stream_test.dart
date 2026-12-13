import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/hashing/sha256_stream.dart';

void main() {
  test('空输入的 SHA-256 与已知向量一致', () {
    expect(
      sha256OfBytes(const []),
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
  });

  test('已知向量 abc', () {
    expect(
      sha256OfBytes(ascii.encode('abc')),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });

  test('流式计算与整体计算一致（单字节分块）', () async {
    final bytes = ascii.encode('The quick brown fox jumps over the lazy dog');
    final streamed = await sha256OfStream(
      Stream.fromIterable(bytes.map((b) => [b])),
    );
    expect(streamed, sha256OfBytes(bytes));
  });

  test('空流返回空串哈希', () async {
    final streamed = await sha256OfStream(Stream.fromIterable(const <List<int>>[]));
    expect(
      streamed,
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
  });

  test('流异常向上传播', () async {
    final failing = Stream<List<int>>.error(StateError('boom'));
    await expectLater(sha256OfStream(failing), throwsStateError);
  });
}
