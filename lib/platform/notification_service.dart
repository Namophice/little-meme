import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/logging/app_logger.dart';

/// Android 常驻通知服务契约（FR-UX24 / FR-UX25 / D-UX22）：前台服务 +
/// ongoing 常驻通知，点按通知打开 / 前置主窗。
///
/// [sync] 返回 false 表示权限被拒或服务启动失败（UI 回退开关并提示）；
/// 幂等，重复调用不重复创建通知。
abstract interface class NotificationService {
  bool get isSupported;

  /// 开关通知与前台服务；true = 已常驻，false = 权限被拒 / 启动失败。
  Future<bool> sync(bool enabled);

  /// 当前系统侧通知是否常驻。
  Future<bool> isActive();
}

/// Android：经 MethodChannel 驱动原生前台服务 + 通知。
final class AndroidNotificationService implements NotificationService {
  static const MethodChannel _channel = MethodChannel(
    'icu.namophice.littlememe/ongoing_notification',
  );

  @override
  bool get isSupported => true;

  @override
  Future<bool> sync(bool enabled) async {
    try {
      final ok = await _channel.invokeMethod<bool>('sync', enabled);
      return ok ?? false;
    } on PlatformException catch (error) {
      AppLogger.warning('常驻通知同步失败：${error.message}');
      return false;
    } on MissingPluginException {
      AppLogger.warning('常驻通知通道不可用，视为失败。');
      return false;
    }
  }

  @override
  Future<bool> isActive() async {
    try {
      final active = await _channel.invokeMethod<bool>('isActive');
      return active ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

/// 非 Android 平台：不支持常驻通知（D-UX22，设置页不显示该项）。
final class UnsupportedNotificationService implements NotificationService {
  @override
  bool get isSupported => false;

  @override
  Future<bool> sync(bool enabled) async => false;

  @override
  Future<bool> isActive() async => false;
}

/// 按平台标志选择实现；与 [notificationServiceProvider] 分离以便单测。
NotificationService notificationServiceFor({required bool isAndroid}) {
  if (isAndroid) {
    return AndroidNotificationService();
  }
  return UnsupportedNotificationService();
}

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => notificationServiceFor(isAndroid: Platform.isAndroid),
);
