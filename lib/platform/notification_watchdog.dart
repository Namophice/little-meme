import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/logging/app_logger.dart';
import 'notification_service.dart';

/// Android 常驻通知定时检测（FR-UX40 / D-UX41）：周期性检测应用自身 ongoing
/// 通知是否仍在通知栏，缺失时静默重建；应用回到前台时立即补检一次。
///
/// - 仅当「常驻通知栏」开关开启且服务受支持时运行；关闭即停止。
/// - 沿用同一通知 ID 幂等重建，不产生重复通知、不弹提示。
class NotificationWatchdog with WidgetsBindingObserver {
  NotificationWatchdog({
    required this.service,
    this.interval = const Duration(seconds: 30),
  });

  final NotificationService service;

  /// 检测周期（默认 30 秒，A-UX32）。
  final Duration interval;

  Timer? _timer;
  bool _running = false;

  bool get isRunning => _running;

  /// 启动定时检测（幂等；不支持平台 / 已运行时不重复启动）。
  void start() {
    if (_running || !service.isSupported) {
      return;
    }
    _running = true;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_check());
    _timer = Timer.periodic(interval, (_) => unawaited(_check()));
  }

  /// 停止定时检测并移除生命周期监听。
  void stop() {
    if (!_running) {
      return;
    }
    _running = false;
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  /// 立即补检一次（应用回到前台时调用）。
  Future<void> checkNow() => _check();

  Future<void> _check() async {
    try {
      if (await service.isActive()) {
        return;
      }
      AppLogger.info('常驻通知缺失，重建 ongoing 通知。');
      final ok = await service.sync(true);
      if (!ok) {
        AppLogger.warning('常驻通知重建失败，待回到前台或重新开启开关处理。');
      }
    } catch (error) {
      AppLogger.warning('常驻通知定时检测失败：$error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_check());
    }
  }
}
