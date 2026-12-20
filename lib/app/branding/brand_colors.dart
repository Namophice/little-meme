import 'package:flutter/widgets.dart';

/// 品牌资产固定用色（蓝白冷色系，D-V11/D-V14），不随用户主题色变化。
abstract final class BrandColors {
    /// 天蓝主色：双耳与头顶条带。
    static const brand = Color(0xFF4C9EEB);

    /// 中间调，用于需要柔和过渡的场合。
    static const brandSoft = Color(0xFF7BC2F5);

    /// 冰蓝：渐变末端、内耳与腮红。
    static const gradientEnd = Color(0xFFA8DDFF);

    /// 深蓝瞳与五官（眼、嘴）。
    static const features = Color(0xFF1E4FA3);

    /// 脸部与呆毛的白色。
    static const face = Color(0xFFFFFFFF);
}
