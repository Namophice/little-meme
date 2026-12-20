import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 导入源选择器抽象；测试中注入 fake 避免弹出系统对话框。
abstract interface class FilePickerService {
  /// 打开目录选择器；取消返回 null。
  Future<String?> pickDirectory();

  /// 打开多选文件选择器；取消返回空列表。
  Future<List<String>> pickFiles();
}

/// 基于 file_picker 插件的系统实现。
final class SystemFilePickerService implements FilePickerService {
  const SystemFilePickerService();

  @override
  Future<String?> pickDirectory() async {
    // Android 不提供目录导入（D-043），调用方在 Android 隐藏该入口。
    // 桌面端返回 file URI，转回系统路径给扫描器。
    final uri = await FilePicker.pickDirectory(
      dialogTitle: '选择要导入的文件夹',
      windowsOptions: const WindowsOptions(lockParentWindow: true),
    );
    return uri?.toFilePath();
  }

  @override
  Future<List<String>> pickFiles() async {
    // Android 走系统图片选择器（SAF 单文件授权），桌面端按扩展名过滤。
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    final files = await FilePicker.pickFiles(
      dialogTitle: '选择要导入的图片',
      type: isAndroid ? FileType.image : FileType.custom,
      allowedExtensions: isAndroid
          ? null
          : const ['png', 'jpg', 'jpeg', 'webp', 'gif', 'apng'],
      windowsOptions: const WindowsOptions(lockParentWindow: true),
    );
    return files.map((file) => file.path).whereType<String>().toList(
      growable: false,
    );
  }
}

final filePickerServiceProvider = Provider<FilePickerService>(
  (ref) => const SystemFilePickerService(),
);
