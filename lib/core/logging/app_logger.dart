import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

/// 应用日志：控制台输出 + 写入 `<root>/logs/`，按天滚动并保留 7 天。
abstract final class AppLogger {
  static final Logger _logger = Logger('LittleMeme');

  static Directory? _logDir;
  static IOSink? _sink;
  static String? _sinkDate;

  static Logger get logger => _logger;

  static Future<void> init(Directory logDir) async {
    _logDir = logDir;
    await logDir.create(recursive: true);
    await _purgeOldLogs(logDir);

    Logger.root.level = Level.INFO;
    Logger.root.onRecord.listen(_handleRecord);
  }

  static void info(String message) => _logger.info(message);

  static void warning(String message) => _logger.warning(message);

  static void error(String message, [Object? error, StackTrace? stackTrace]) {
    _logger.severe(message, error, stackTrace);
  }

  static Future<void> flush() async {
    await _sink?.flush();
  }

  static void _handleRecord(LogRecord record) {
    final buffer = StringBuffer()
      ..write('[${record.time.toIso8601String()}] ')
      ..write(record.level.name.padRight(7))
      ..write(' ')
      ..write(record.loggerName)
      ..write(': ')
      ..write(record.message);

    if (record.error != null) {
      buffer
        ..write(' | error: ')
        ..write(record.error);
    }
    if (record.stackTrace != null) {
      buffer
        ..write('\n')
        ..write(record.stackTrace);
    }

    final line = buffer.toString();
    if (kDebugMode) {
      debugPrint(line);
    }
    unawaited(_append(line));
  }

  static Future<void> _append(String line) async {
    final directory = _logDir;
    if (directory == null) {
      return;
    }

    try {
      final stamp = _dateStamp(DateTime.now());
      if (_sink == null || _sinkDate != stamp) {
        await _sink?.flush();
        await _sink?.close();
        _sinkDate = stamp;
        _sink = File(p.join(directory.path, 'app-$stamp.log'))
            .openWrite(mode: FileMode.append);
      }
      _sink!.writeln(line);
    } catch (_) {
      // 日志写入失败不能影响主流程。
    }
  }

  static String _dateStamp(DateTime time) {
    final year = time.year.toString().padLeft(4, '0');
    final month = time.month.toString().padLeft(2, '0');
    final day = time.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static Future<void> _purgeOldLogs(Directory directory) async {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    await for (final entity in directory.list()) {
      if (entity is! File) {
        continue;
      }
      try {
        final stat = await entity.stat();
        if (stat.modified.isBefore(cutoff)) {
          await entity.delete();
        }
      } catch (_) {
        // 单个文件清理失败时忽略，下次启动再试。
      }
    }
  }
}
