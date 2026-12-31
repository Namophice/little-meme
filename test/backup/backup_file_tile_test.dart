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

  Future<void> pumpTile(
    WidgetTester tester, {
    VoidCallback? onTap,
    VoidCallback? onDelete,
    bool deleting = false,
  }) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800)),
          child: Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (context) => Theme(
                  data: ThemeData(
                    platform: TargetPlatform.windows,
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: TapTargetSize.shrinkWrap,
                  ),
                  child: Center(
                    child: SizedBox(
                      width: 320,
                      child: BackupFileTile(
                        entry: entry,
                        onTap: onTap ?? () {},
                        onDelete: onDelete,
                        deleting: deleting,
                      ),
                    ),
                  ),
                ),
              ),
            ],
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

  testWidgets('行尾删除按钮存在且点击不触发行选择（AC-V20-03）', (tester) async {
    var tapped = false;
    var deleted = false;
    await pumpTile(
      tester,
      onTap: () => tapped = true,
      onDelete: () => deleted = true,
    );

    final buttonFinder = find.byType(IconButton);
    expect(buttonFinder, findsOneWidget);
    final buttonSize = tester.getSize(buttonFinder);
    expect(buttonSize.width, greaterThanOrEqualTo(44));
    expect(buttonSize.height, greaterThanOrEqualTo(44));

    await tester.tap(buttonFinder);
    await tester.pump();

    expect(deleted, isTrue);
    expect(tapped, isFalse);
  });

  testWidgets('删除进行中显示忙碌指示并禁用行点击与删除按钮（D-V20-02）', (tester) async {
    var tapped = false;
    var deleted = false;
    await pumpTile(
      tester,
      onTap: () => tapped = true,
      onDelete: () => deleted = true,
      deleting: true,
    );

    expect(find.byType(ActivityIndicator), findsOneWidget);
    expect(find.byType(IconButton), findsNothing);

    await tester.tap(find.text(entry.name));
    await tester.pump();

    expect(tapped, isFalse);
    expect(deleted, isFalse);
  });
}
