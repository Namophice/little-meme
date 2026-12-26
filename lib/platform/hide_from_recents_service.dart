import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/logging/app_logger.dart';

/// Android「隐藏程序后台界面」服务契约（FR-UX41 / D-UX42）：从系统最近任务
/// 列表移除本应用任务卡片。
///
/// [setEnabled] 返回 false 表示平台调用失败（UI 回退开关并提示）；幂等。
abstract interface class HideFromRecentsService {
  bool get isSupported;

  /// 开启 / 关闭「从最近任务隐藏」；true = 成功，false = 失败。
  Future<bool> setEnabled(bool enabled);
}

/// Android：经 MethodChannel 调用原生 `setExcludeFromRecents`。
final class AndroidHideFromRecentsService implements HideFromRecentsService {
  static const MethodChannel _channel = MethodChannel(
    'icu.namophice.littlememe/hide_from_recents',
  );

  @override
  bool get isSupported => true;

  @override
  Future<bool> setEnabled(bool enabled) async {
    try {
      final ok = await _channel.invokeMethod<bool>('setEnabled', enabled);
      return ok ?? false;
    } on PlatformException catch (error) {
      AppLogger.warning('隐藏后台界面设置失败：${error.message}');
      return false;
    } on MissingPluginException {
      AppLogger.warning('隐藏后台界面通道不可用，视为失败。');
      return false;
    }
  }
}

/// 非 Android 平台：不支持最近任务隐藏（D-UX42，设置页不显示该项）。
final class UnsupportedHideFromRecentsService
    implements HideFromRecentsService {
  @override
  bool get isSupported => false;

  @override
  Future<bool> setEnabled(bool enabled) async => false;
}

/// 按平台标志选择实现；与 [hideFromRecentsServiceProvider] 分离以便单测。
HideFromRecentsService hideFromRecentsServiceFor({required bool isAndroid}) {
  if (isAndroid) {
    return AndroidHideFromRecentsService();
  }
  return UnsupportedHideFromRecentsService();
}

final hideFromRecentsServiceProvider = Provider<HideFromRecentsService>(
  (ref) => hideFromRecentsServiceFor(isAndroid: Platform.isAndroid),
);
