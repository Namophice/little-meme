import 'package:flutter/widgets.dart';

/// 1 px 内描边叠加层（library-polish §2.3 / §2.4）。
///
/// 以前景层绘制在子组件之上（盖住图片 / 填充的边缘 1 px），不改变布局与命中热区，
/// 也不引入新的裁剪层——圆角必须与既有裁剪（如瓦片的 `ClipRRect`）保持一致。
class OutlinedShape extends StatelessWidget {
  const OutlinedShape({
    super.key,
    required this.shape,
    required this.color,
    this.width = 1,
    required this.child,
  });

  /// 描边沿用调用方的形状与圆角，仅替换 `side`。
  final OutlinedBorder shape;

  final Color color;

  final double width;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: ShapeDecoration(
        shape: shape.copyWith(
          side: BorderSide(
            color: color,
            width: width,
            strokeAlign: BorderSide.strokeAlignInside,
          ),
        ),
      ),
      child: child,
    );
  }
}
