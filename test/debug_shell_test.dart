import 'package:flutter_test/flutter_test.dart';

import 'support/pump_prism_app.dart';

void main() {
  testWidgets('debug shell', (tester) async {
    await pumpPrismApp(tester, settle: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('还没有表情'), findsOneWidget);
  });
}
