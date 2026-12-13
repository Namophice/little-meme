/// 导入来源与选项（设计 §6.1）。
library;

/// 来源选择弹层返回的种类（此时尚未持有具体路径）。
enum ImportSourceKind { folder, files }

/// 导入来源：目录或文件列表。
sealed class ImportSource {
  const ImportSource();

  factory ImportSource.directory(String path) => DirectoryImportSource(path);

  factory ImportSource.files(List<String> paths) => FilesImportSource(paths);

  /// 该来源是否为目录（决定递归开关是否可见）。
  bool get isDirectory => this is DirectoryImportSource;
}

/// 目录来源（Windows 完整支持；Android 目录导入延期，D-035）。
final class DirectoryImportSource extends ImportSource {
  const DirectoryImportSource(this.path);

  /// 本地可读目录的绝对路径。
  final String path;
}

/// 文件来源（Android 为 picker 提供的缓存路径）。
final class FilesImportSource extends ImportSource {
  const FilesImportSource(this.paths);

  final List<String> paths;
}

/// 导入选项。
class ImportOptions {
  const ImportOptions({this.includeSubdirectories = true});

  /// 仅目录来源有效，默认开启（D-016）。
  final bool includeSubdirectories;

  /// 固定开启，不暴露开关（D-012）。
  bool get skipDuplicates => true;
}
