import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/backup/data/webdav_client.dart';
import 'package:little_meme/features/backup/presentation/backup_section.dart';
import 'package:prism_ui/prism_ui.dart';

void main() {
  final entry = BackupListingEntry(
    name: '20261229-143055-restore.zip',
    size: 1536,
    modified: DateTime.utc(2026, 12, 29, 14, 30),
  );

  Future<void> pumpTile(WidgetTester tester, {VoidCallback? onTap}) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800)),
          child: Theme(
            data: ThemeData(
              platform: TargetPlatform.windows,
              visualDensity: VisualDensity.compact,
              tapTargetSize: TapTargetSize.shrinkWrap,
            ),
            child: Center(
              child: SizedBox(
                width: 320,
                child: BackupFileTile(entry: entry, onTap: onTap ?? () {}),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('主文字 13 px、副标题更小且行高不小于 44 dp（AC-BL-01）', (tester) async {
    await pumpTile(tester);

    final title = tester.widget<Text>(find.text(entry.name));
    final subtitle = tester.widget<Text>(
      find.text('2026-12-29 14:30 · 1.5 KB'),
    );
    final titleSize = title.style!.fontSize!;
    final subtitleSize = subtitle.style!.fontSize!;

    expect(titleSize, 13);
    expect(title.style!.height, 18 / 13);
    expect(subtitleSize, lessThan(titleSize));
    expect(
      tester.getSize(find.byType(BackupFileTile)).height,
      greaterThanOrEqualTo(44),
    );
    expect(tester.getSize(find.byType(Card)).height, greaterThanOrEqualTo(44));
    expect(tester.takeException(), isNull);
  });

  testWidgets('点击备份文件行触发选择回调', (tester) async {
    var tapped = false;
    await pumpTile(tester, onTap: () => tapped = true);

    await tester.tap(find.text(entry.name));
    await tester.pump();

    expect(tapped, isTrue);
  });
}
