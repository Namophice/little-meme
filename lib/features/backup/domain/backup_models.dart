import 'dart:convert';

import 'backup_error_code.dart';

/// 备份快照的标签条目（跨设备以 `name` 作为身份，D-SYNC-02）。
class BackupTagEntry {
  const BackupTagEntry({
    required this.name,
    required this.color,
    required this.createdAt,
  });

  final String name;

  /// ARGB；NULL = 未设置颜色。
  final int? color;

  /// UTC epoch millis。
  final int createdAt;

  Map<String, Object?> toJson() => {
    'name': name,
    'color': color,
    'createdAt': createdAt,
  };

  factory BackupTagEntry.fromJson(Map<String, Object?> json) {
    final name = json['name'];
    final createdAt = json['createdAt'];
    if (name is! String || name.isEmpty) {
      throw const FormatException('标签名缺失');
    }
    if (createdAt is! int) {
      throw const FormatException('标签 createdAt 缺失');
    }
    return BackupTagEntry(
      name: name,
      color: json['color'] as int?,
      createdAt: createdAt,
    );
  }
}

/// 备份快照的表情条目。
class BackupMemeEntry {
  const BackupMemeEntry({
    required this.fileName,
    required this.contentHash,
    required this.format,
    required this.isAnimated,
    required this.width,
    required this.height,
    required this.byteSize,
    required this.importedAt,
    required this.favoritedAt,
    required this.tagNames,
  });

  /// 相对 `memes/` 的 POSIX 路径。
  final String fileName;

  /// SHA-256（小写 hex）。
  final String contentHash;

  final String format;
  final bool isAnimated;
  final int width;
  final int height;
  final int byteSize;

  /// UTC epoch millis。
  final int importedAt;

  /// NULL = 未收藏。
  final int? favoritedAt;

  /// 关联标签名（顺序无关，恢复时按名匹配）。
  final List<String> tagNames;

  Map<String, Object?> toJson() => {
    'fileName': fileName,
    'contentHash': contentHash,
    'format': format,
    'isAnimated': isAnimated,
    'width': width,
    'height': height,
    'byteSize': byteSize,
    'importedAt': importedAt,
    'favoritedAt': favoritedAt,
    'tagNames': tagNames,
  };

  factory BackupMemeEntry.fromJson(Map<String, Object?> json) {
    final fileName = json['fileName'];
    final contentHash = json['contentHash'];
    final format = json['format'];
    final isAnimated = json['isAnimated'];
    final width = json['width'];
    final height = json['height'];
    final byteSize = json['byteSize'];
    final importedAt = json['importedAt'];
    if (fileName is! String || fileName.isEmpty) {
      throw const FormatException('表情 fileName 缺失');
    }
    if (contentHash is! String || contentHash.isEmpty) {
      throw const FormatException('表情 contentHash 缺失');
    }
    if (format is! String || format.isEmpty) {
      throw const FormatException('表情 format 缺失');
    }
    if (isAnimated is! bool ||
        width is! int ||
        height is! int ||
        byteSize is! int ||
        importedAt is! int) {
      throw const FormatException('表情字段类型不合法');
    }
    final rawTags = json['tagNames'];
    if (rawTags is! List) {
      throw const FormatException('表情 tagNames 缺失');
    }
    final tagNames = rawTags.map((e) {
      if (e is! String || e.isEmpty) {
        throw const FormatException('表情 tagNames 含非法项');
      }
      return e;
    }).toList(growable: false);
    return BackupMemeEntry(
      fileName: fileName,
      contentHash: contentHash,
      format: format,
      isAnimated: isAnimated,
      width: width,
      height: height,
      byteSize: byteSize,
      importedAt: importedAt,
      favoritedAt: json['favoritedAt'] as int?,
      tagNames: tagNames,
    );
  }
}

/// 备份快照 manifest（ZIP 根目录 `manifest.json`）。
///
/// 归档格式见 cloud-sync §8 / 实施拆分：`format` 固定 `littlememe-backup`，
/// `formatVersion` 1，`schemaVersion` 与 `AppDatabase.schemaVersion` 对齐用于
/// 恢复前兼容性判断。
class BackupManifest {
  const BackupManifest({
    required this.formatVersion,
    required this.schemaVersion,
    required this.appVersion,
    required this.createdAt,
    required this.tags,
    required this.memes,
  });

  static const String format = 'littlememe-backup';

  /// 当前应用支持的归档格式版本。
  static const int supportedFormatVersion = 1;

  /// 归档格式版本（读入时校验是否受支持）。
  final int formatVersion;

  final int schemaVersion;
  final String appVersion;

  /// 备份时间（UTC epoch millis）。
  final int createdAt;

  final List<BackupTagEntry> tags;
  final List<BackupMemeEntry> memes;

  int get memeCount => memes.length;

  int get tagCount => tags.length;

  bool get isSupportedFormatVersion =>
      formatVersion == BackupManifest.supportedFormatVersion;

  String toJson() => jsonEncode({
    'format': format,
    'formatVersion': formatVersion,
    'schemaVersion': schemaVersion,
    'appVersion': appVersion,
    'createdAt': createdAt,
    'memeCount': memes.length,
    'tagCount': tags.length,
    'tags': [for (final tag in tags) tag.toJson()],
    'memes': [for (final meme in memes) meme.toJson()],
  });

  /// 解析 manifest JSON。结构错误抛 [FormatException]；调用方据此归为
  /// `invalidArchive` / `unsupportedFormat` / `schemaTooNew`。
  factory BackupManifest.fromJsonString(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      throw const FormatException('manifest 不是合法 JSON');
    }
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('manifest 顶层不是对象');
    }
    return BackupManifest.fromJson(decoded);
  }

  factory BackupManifest.fromJson(Map<String, Object?> json) {
    final format = json['format'];
    if (format != BackupManifest.format) {
      throw FormatException('不是本应用备份文件（format=$format）');
    }
    final formatVersion = json['formatVersion'];
    if (formatVersion is! int) {
      throw const FormatException('formatVersion 缺失');
    }
    final schemaVersion = json['schemaVersion'];
    final appVersion = json['appVersion'];
    final createdAt = json['createdAt'];
    if (schemaVersion is! int || createdAt is! int) {
      throw const FormatException('manifest 字段类型不合法');
    }
    final tags = _parseList(json['tags'], BackupTagEntry.fromJson, 'tags');
    final memes = _parseList(json['memes'], BackupMemeEntry.fromJson, 'memes');
    return BackupManifest(
      formatVersion: formatVersion,
      schemaVersion: schemaVersion,
      appVersion: appVersion is String ? appVersion : '',
      createdAt: createdAt,
      tags: tags,
      memes: memes,
    );
  }

  static List<T> _parseList<T>(
    Object? raw,
    T Function(Map<String, Object?>) parse,
    String field,
  ) {
    if (raw is! List) {
      throw FormatException('manifest.$field 缺失');
    }
    return [
      for (final item in raw)
        parse(item is Map<String, Object?> ? item : {}),
    ];
  }
}

/// 统一的备份 / 恢复操作结果。
///
/// 成功携带值，失败携带分类错误码与可展示文案。
class BackupOpResult<T> {
  const BackupOpResult._(this.value, this.failure);

  const BackupOpResult.success(T value)
      : this._(value, null);

  const BackupOpResult.failure(BackupFailure failure)
      : this._(null, failure);

  final T? value;
  final BackupFailure? failure;

  bool get isSuccess => failure == null;

  bool get isFailure => failure != null;
}

/// 备份 / 恢复的失败信息。
class BackupFailure {
  const BackupFailure(this.code, this.message);

  final BackupErrorCode code;
  final String message;

  @override
  String toString() => 'BackupFailure($code): $message';
}

/// 恢复操作的完成方式。
///
/// 仅当本地库存在损坏原图、无法创建有效自动备份，且用户明确确认跳过时，
/// 恢复才以 [autoBackupSkipped] 完成；其余情况一律 [restored]。
enum RestoreOutcome { restored, autoBackupSkipped }
