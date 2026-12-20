import 'dart:math';

/// Crockford Base32 字符表（去除 I、L、O、U，避免视觉混淆）。
const String _crockfordAlphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

/// 时间前缀位数；毫秒时间戳按 5 bit 一组编码，占满 50 bit。
const int _timePrefixLength = 10;

/// 随机后缀位数（80 bit 熵，碰撞概率可忽略）。
const int _randomSuffixLength = 16;

/// 生成入库文件编码（共 26 个字符）。
///
/// 编码由 10 位时间前缀与 16 位随机后缀组成，配合
/// [AppPaths.shardedRelativePath] 生成两级分片目录。
String newMemeCode({DateTime? now, Random? random}) {
  final rng = random ?? Random.secure();
  final millis = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;

  final buffer = StringBuffer();
  var value = millis;
  for (var i = 0; i < _timePrefixLength; i++) {
    buffer.write(_crockfordAlphabet[value & 0x1F]);
    value >>= 5;
  }
  for (var i = 0; i < _randomSuffixLength; i++) {
    buffer.write(_crockfordAlphabet[rng.nextInt(32)]);
  }
  return buffer.toString();
}
