import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/logging/app_logger.dart';

/// Android 电池优化白名单服务契约（FR-UX25 后半句）：查询本应用是否已加入
/// 系统「忽略电池优化」白名单，并提供跳转系统设置页的入口。
///
/// [isIgnoringBatteryOptimizations] 查询失败返回 false 并记日志；
/// [openSettings] 打不开系统设置页返回 false。
abstract interface class BatteryOptimizationService {
  bool get isSupported;

  /// 是否已加入电池优化白名单（true = 后台运行不受系统限制）。
  Future<bool> isIgnoringBatteryOptimizations();

  /// 打开系统「忽略电池优化」列表页；失败返回 false。
  Future<bool> openSettings();
}

/// Android：经 MethodChannel 查询白名单状态并打开系统设置页。
final class AndroidBatteryOptimizationService
    implements BatteryOptimizationService {
  static const MethodChannel _channel = MethodChannel(
    'icu.namophice.littlememe/battery_optimization',
  );

  @override
  bool get isSupported => true;

  @override
  Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      final ignoring =
          await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations');
      return ignoring ?? false;
    } on PlatformException catch (error) {
      AppLogger.warning('电池优化白名单状态查询失败：${error.message}');
      return false;
    } on MissingPluginException {
      AppLogger.warning('电池优化通道不可用，视为未加入白名单。');
      return false;
    }
  }

  @override
  Future<bool> openSettings() async {
    try {
      final opened = await _channel.invokeMethod<bool>('openSettings');
      return opened ?? false;
    } on PlatformException catch (error) {
      AppLogger.warning('打开电池优化设置页失败：${error.message}');
      return false;
    } on MissingPluginException {
      AppLogger.warning('电池优化通道不可用，无法打开设置页。');
      return false;
    }
  }
}

/// 非 Android 平台：无电池优化概念，视为不受限；不提供设置入口。
final class UnsupportedBatteryOptimizationService
    implements BatteryOptimizationService {
  @override
  bool get isSupported => false;

  @override
  Future<bool> isIgnoringBatteryOptimizations() async => true;

  @override
  Future<bool> openSettings() async => false;
}

/// 按平台标志选择实现；与 [batteryOptimizationServiceProvider] 分离以便单测。
BatteryOptimizationService batteryOptimizationServiceFor({
  required bool isAndroid,
}) {
  if (isAndroid) {
    return AndroidBatteryOptimizationService();
  }
  return UnsupportedBatteryOptimizationService();
}

final batteryOptimizationServiceProvider = Provider<BatteryOptimizationService>(
  (ref) => batteryOptimizationServiceFor(isAndroid: Platform.isAndroid),
);
