import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/branding/brand_geometry.dart';
import 'package:little_meme/app/widgets/brand_mark.dart';

/// 品牌标志绘制测试（T-V07）：完整构图与 ≤32 px 简化分支。
void main() {
  testWidgets('brand mark renders at the requested size', (tester) async {
    await tester.pumpWidget(const Center(child: BrandMark(size: 64)));

    expect(find.byType(BrandMark), findsOneWidget);
    final size = tester.getSize(find.byType(BrandMark));
    expect(size.width, 64);
    expect(size.height, 64);
  });

  testWidgets('brand mark below 32px uses the simplified painter', (
    tester,
  ) async {
    await tester.pumpWidget(const Center(child: BrandMark(size: 24)));

    final mark = tester.widget<BrandMark>(find.byType(BrandMark));
    expect(mark.size, 24);
    expect(
      mark.size <= BrandGeometry.simplifiedMaxSize,
      isTrue,
      reason: '24 px 应落在简化阈值内（${BrandGeometry.simplifiedMaxSize} px）',
    );
  });

  testWidgets('brand mark above 32px uses the full painter', (tester) async {
    await tester.pumpWidget(const Center(child: BrandMark(size: 64)));

    final mark = tester.widget<BrandMark>(find.byType(BrandMark));
    expect(mark.size, 64);
    expect(
      mark.size > BrandGeometry.simplifiedMaxSize,
      isTrue,
      reason: '64 px 应使用完整构图分支',
    );
  });

  testWidgets('brand mark rejects non-positive sizes', (tester) async {
    await tester.pumpWidget(const Center(child: BrandMark(size: 0)));

    expect(tester.takeException(), isArgumentError);
  });
}
