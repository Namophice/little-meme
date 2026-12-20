import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' as url_launcher;

/// 外部链接打开器抽象；测试中注入替身，避免触达真实平台通道。
abstract interface class UrlLauncherService {
  /// 用系统浏览器打开 [url]；成功返回 true。
  Future<bool> openExternal(Uri url);
}

/// 基于 url_launcher 插件的系统实现。
final class SystemUrlLauncherService implements UrlLauncherService {
  const SystemUrlLauncherService();

  @override
  Future<bool> openExternal(Uri url) {
    return url_launcher.launchUrl(
      url,
      mode: url_launcher.LaunchMode.externalApplication,
    );
  }
}

final urlLauncherServiceProvider = Provider<UrlLauncherService>(
  (ref) => const SystemUrlLauncherService(),
);
