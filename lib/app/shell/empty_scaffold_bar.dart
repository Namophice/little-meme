import 'package:flutter/widgets.dart';

/// 空顶栏（library-polish §2.2）：页面不设可见标题、自管顶部 inset 时的零高度占位。
class EmptyScaffoldBar extends StatelessWidget
    implements PreferredSizeWidget {
  const EmptyScaffoldBar({super.key});

  @override
  Size get preferredSize => Size.zero;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
