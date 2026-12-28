import 'dart:io' show Platform;

/// 桌面宿主平台（Windows / Linux / macOS）统一判断。
///
/// 把「桌面能力归桌面」的边界收敛到一处：窗口、托盘、全局热键、单实例、
/// 开机自启动等桌面端能力在三类桌面系统上语义一致，移动端（Android）除外。
/// 仅供 production provider 使用（测试仍走各工厂的显式布尔参数）。
bool get isDesktopHost =>
    Platform.isWindows || Platform.isLinux || Platform.isMacOS;
