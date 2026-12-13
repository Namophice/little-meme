import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/meme_code.dart';

const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

void main() {
  test('编码为 26 个字符且全部属于 Crockford 字符集', () {
    for (var i = 0; i < 100; i++) {
      final code = newMemeCode(random: Random(i));
      expect(code.length, 26);
      for (final char in code.split('')) {
        expect(_alphabet.contains(char), isTrue, reason: '非法字符: $char');
      }
    }
  });

  test('相同种子下编码不重复', () {
    final random = Random(42);
    final seen = <String>{};
    for (var i = 0; i < 2000; i++) {
      final code = newMemeCode(random: random);
      expect(seen.add(code), isTrue, reason: '编码重复: $code');
    }
  });

  test('时间前缀参与编码（不同时间产生不同编码）', () {
    final random = Random(7);
    final first = newMemeCode(
      now: DateTime.utc(2026, 12, 13, 8),
      random: random,
    );
    final second = newMemeCode(
      now: DateTime.utc(2026, 12, 13, 9),
      random: random,
    );
    expect(first == second, isFalse);
  });

  test('编码可直接用于两级分片路径', () {
    final code = newMemeCode(random: Random(1));
    final relative = AppPaths.shardedRelativePath(code, 'gif');
    expect(
      relative,
      '${code.substring(0, 2)}/${code.substring(2, 4)}/$code.gif',
    );
  });

  test('分片路径拒绝过短编码', () {
    expect(
      () => AppPaths.shardedRelativePath('abc', 'gif'),
      throwsArgumentError,
    );
  });
}
