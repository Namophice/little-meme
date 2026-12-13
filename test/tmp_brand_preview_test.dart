import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/widgets/brand_mark.dart';

/// 临时目检脚本：导出 Flutter 端 BrandMark 绘制结果，验收后删除。
void main() {
  testWidgets('export brand mark preview', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      Center(
        child: RepaintBoundary(
          key: key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrandMark(size: 256),
              const SizedBox(height: 8),
              const BrandMark(size: 40),
            ],
          ),
        ),
      ),
    );
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    // toImage 涉及引擎真实异步回调，须在 runAsync 中执行。
    await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/flutter_brand_preview.png')
          .writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  });
}
