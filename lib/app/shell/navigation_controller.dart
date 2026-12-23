import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'navigation_destinations.dart';

/// 主界面当前分区（库 / 标签 / 设置）的全局状态。
///
/// 由 [AppShell] 与全局快捷键唤起编排共享（FR-UX04：快捷键按下切到表情库页）。
/// 原先 `AppShell` 的局部 `_section` 提升到这里，使平台层编排可以切页。
final navigationControllerProvider =
    NotifierProvider<NavigationController, AppSection>(
      NavigationController.new,
    );

class NavigationController extends Notifier<AppSection> {
  @override
  AppSection build() => AppSection.library;

  void select(AppSection section) => state = section;

  /// 切换到表情库页（全局快捷键唤起用，FR-UX04）。
  void showLibrary() => state = AppSection.library;
}
