import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 全局进度锁定控制器（Issue #31 / PDG 系列）。
///
/// 用命名键集合标记活跃的「带进度弹框」锁定源；集合非空即处于锁定态，供桌面
/// 窗口关闭、托盘退出与唤起切页等全局出口统一拦截。加锁立即生效、幂等；解锁经
/// 微任务延迟（避免在 Widget 构建 / 卸载阶段同步修改 Provider），并在 Provider
/// 已销毁（如测试收尾）时安全跳过。
final progressLockProvider =
    NotifierProvider<ProgressLockController, Set<String>>(
      ProgressLockController.new,
    );

class ProgressLockController extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  /// 是否处于锁定态（至少一个带进度弹框活跃）。
  bool get isLocked => state.isNotEmpty;

  /// 标记一个锁定源；重复加锁幂等。
  void acquire(String key) {
    if (state.contains(key)) {
      return;
    }
    state = {...state, key};
  }

  /// 释放一个锁定源；经微任务延迟到当前帧 / 卸载完成后执行。
  void release(String key) {
    if (!state.contains(key)) {
      return;
    }
    scheduleMicrotask(() {
      if (!ref.mounted) {
        return;
      }
      if (!state.contains(key)) {
        return;
      }
      state = {...state}..remove(key);
    });
  }
}
