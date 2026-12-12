import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/widgets/brand_mark.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('brand mark renders at the requested size', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: BrandMark(size: 64))),
    );

    expect(find.byType(BrandMark), findsOneWidget);
    final size = tester.getSize(find.byType(BrandMark));
    expect(size.width, 64);
    expect(size.height, 64);
  });
}
