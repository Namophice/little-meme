import 'dart:io';

import '../../../core/hashing/sha256_stream.dart';

/// 磁盘文件的真实大小与 SHA-256。
typedef BackupFileIntegrity = ({int byteSize, String contentHash});

/// 以磁盘实际内容为准，流式计算 [file] 的大小与 SHA-256。
///
/// 备份与恢复两侧的完整性防线都以本函数读到的「落盘事实」为准，而不是
/// 数据库 / manifest 里的记录值，从而在字节被破坏（如 issue #30 的缓冲区
/// 竞态）时能明确拒绝，而不是校验通过后留下坏图。
Future<BackupFileIntegrity> readBackupFileIntegrity(File file) async {
  final accumulator = Sha256Accumulator();
  var byteSize = 0;
  await for (final chunk in file.openRead()) {
    byteSize += chunk.length;
    accumulator.add(chunk);
  }
  final contentHash = await accumulator.finish();
  return (byteSize: byteSize, contentHash: contentHash);
}
