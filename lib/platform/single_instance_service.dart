import 'dart:async';
import 'dart:ffi' show Pointer, Void;
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:win32/win32.dart';

import '../core/logging/app_logger.dart';

/// 单实例服务契约（FR-UX02）：检测已有实例并通知其唤起主窗。
///
/// 二次启动不产生第二个窗口，而是通知已有实例「显示并前置主窗」后退出
/// 当前进程。Windows 用命名事件（win32 6.x 无公开互斥量 API，改用命名事件
/// 检测 + 通知）；Linux / macOS 用 Unix domain socket（实验性支持，未经真机
/// 验证）；其余平台不限制（Android 走 Manifest `singleTask`，不经此服务）。
abstract interface class SingleInstanceService {
  /// 尝试成为首实例：true = 本进程为首实例；false = 已有实例。
  Future<bool> acquire();

  /// 通知已有实例唤起主窗；失败记日志但当前进程仍退出（§5.2 契约）。
  Future<void> notifyExisting();

  /// 已有实例收到二次启动通知时触发（仅首实例注册）。
  void Function()? onInvoked;

  /// 释放资源（退出时）。
  Future<void> dispose();
}

/// Windows：命名事件既做存在性检测又做唤起通知。
///
/// 首次 `CreateEvent` 返回 `ERROR_SUCCESS` 即首实例；`ERROR_ALREADY_EXISTS`
/// 即已有实例。首实例在后台 isolate 阻塞等待事件被置位，收到信号后经
/// SendPort 回主 isolate 触发 [onInvoked]（R-UX01：实例内监听，不依赖
/// FindWindow）。
final class WindowsSingleInstanceService implements SingleInstanceService {
  static const _eventName = r'Local\icu.namophice.littlememe.singleton';

  /// 等待事件的轮询间隔（毫秒）。用有界等待而非 INFINITE，否则后台 isolate 会
  /// 永久阻塞在 FFI 调用里，引擎/VM 关闭时无法到达安全点，进程退化成无窗口
  /// 无托盘的僵尸（见 §5.2 单实例契约）。
  static const _waitIntervalMs = 100;

  HANDLE? _event;
  Isolate? _waiter;
  ReceivePort? _receivePort;
  Pointer<Utf16>? _namePtr;

  @override
  void Function()? onInvoked;

  /// 命名事件名（进程生命周期内分配一次，退出时由 OS 回收）。
  Pointer<Utf16> get _name => _namePtr ??= _eventName.toNativeUtf16();

  @override
  Future<bool> acquire() async {
    final result = CreateEvent(null, false, false, PCWSTR(_name));
    final handle = result.value;
    final error = result.error;
    if (error == ERROR_ALREADY_EXISTS) {
      CloseHandle(handle);
      return false;
    }
    if (error != ERROR_SUCCESS) {
      // 极端权限 / 环境失败：按多实例继续跑，不阻塞启动（§4.2 错误语义）。
      AppLogger.warning('创建单实例命名事件失败（$error），按多实例继续运行。');
      return true;
    }
    _event = handle;
    await _startWaiter(handle);
    return true;
  }

  Future<void> _startWaiter(HANDLE event) async {
    final receive = ReceivePort();
    _receivePort = receive;
    _waiter = await Isolate.spawn(
      _eventWaitLoop,
      [event.address, receive.sendPort],
    );
    receive.listen((_) => onInvoked?.call());
  }

  /// 后台 isolate：有界等待事件置位，信号触发后回主 isolate。
  static void _eventWaitLoop(List<Object> args) {
    final address = args[0] as int;
    final port = args[1] as SendPort;
    final handle = HANDLE(Pointer<Void>.fromAddress(address));
    // 事件为 auto-reset，WaitForSingleObject 返回后自动复位，循环继续等待。
    // 有界等待保证每次最多 100ms 就回到 Dart 层到达安全点，使 VM 能正常关闭。
    while (true) {
      final result = WaitForSingleObject(handle, _waitIntervalMs);
      if (result.value == WAIT_OBJECT_0) {
        port.send(null);
      }
    }
  }

  @override
  Future<void> notifyExisting() async {
    final result = OpenEvent(EVENT_MODIFY_STATE, false, PCWSTR(_name));
    if (result.error != ERROR_SUCCESS) {
      AppLogger.warning('打开单实例通知事件失败，已有实例未被唤起。');
      return;
    }
    SetEvent(result.value);
    CloseHandle(result.value);
  }

  @override
  Future<void> dispose() async {
    _receivePort?.close();
    _waiter?.kill();
    final event = _event;
    if (event != null) {
      CloseHandle(event);
    }
    final name = _namePtr;
    if (name != null) {
      malloc.free(name);
    }
  }
}

/// Unix 桌面（Linux / macOS）：Unix domain socket（XDG_RUNTIME_DIR / TMPDIR /
/// tmp），bind 失败即已有实例，connect 发通知后退出（实验性支持，未经真机
/// 验证）。
final class UnixSocketSingleInstanceService implements SingleInstanceService {
  UnixSocketSingleInstanceService({required this.socketPath});

  final String socketPath;

  ServerSocket? _server;
  StreamSubscription<Socket>? _subscription;

  @override
  void Function()? onInvoked;

  @override
  Future<bool> acquire() async {
    try {
      final server = await ServerSocket.bind(socketPath, 0);
      _server = server;
      _subscription = server.listen((socket) {
        socket.destroy();
        onInvoked?.call();
      });
      return true;
    } on SocketException {
      return false;
    } catch (error, stackTrace) {
      AppLogger.error('单实例 socket 初始化失败，按多实例继续运行', error, stackTrace);
      return true;
    }
  }

  @override
  Future<void> notifyExisting() async {
    try {
      final socket = await Socket.connect(socketPath, 0);
      socket.destroy();
    } catch (_) {
      AppLogger.warning('通知已有实例失败');
    }
  }

  @override
  Future<void> dispose() async {
    await _subscription?.cancel();
    await _server?.close();
    try {
      File(socketPath).deleteSync();
    } catch (_) {
      // 清理失败不影响退出。
    }
  }
}

/// 非桌面平台：不限制单实例。
final class UnsupportedSingleInstanceService implements SingleInstanceService {
  @override
  void Function()? onInvoked;

  @override
  Future<bool> acquire() async => true;

  @override
  Future<void> notifyExisting() async {}

  @override
  Future<void> dispose() async {}
}

/// 按平台选择实现；与 [singleInstanceServiceProvider] 分离以便单测。
SingleInstanceService singleInstanceServiceFor({
  required bool isWindows,
  required bool isLinux,
  bool isMacOS = false,
}) {
  if (isWindows) {
    return WindowsSingleInstanceService();
  }
  if (isLinux || isMacOS) {
    final runtime = Platform.environment['XDG_RUNTIME_DIR'];
    final tmpdir = Platform.environment['TMPDIR'];
    // macOS 上 XDG_RUNTIME_DIR 通常不存在，TMPDIR 指向 /var/folders/.../T/。
    final dir = (runtime != null && runtime.isNotEmpty)
        ? runtime
        : (isMacOS && tmpdir != null && tmpdir.isNotEmpty)
            ? tmpdir
            : Directory.systemTemp.path;
    return UnixSocketSingleInstanceService(
      socketPath: '$dir/icu.namophice.littlememe.sock',
    );
  }
  return UnsupportedSingleInstanceService();
}

final singleInstanceServiceProvider = Provider<SingleInstanceService>(
  (ref) => singleInstanceServiceFor(
    isWindows: Platform.isWindows,
    isLinux: Platform.isLinux,
    isMacOS: Platform.isMacOS,
  ),
);
