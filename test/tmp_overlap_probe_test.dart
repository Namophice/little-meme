import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/shell/grouped_sidebar.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/daos/tag_dao.dart';
import 'package:little_meme/core/db/database_providers.dart';
import 'package:little_meme/features/tags/presentation/tags_page.dart';
import 'package:prism_ui/prism_ui.dart';

import 'support/pump_prism_app.dart';

void main() {
  testWidgets('几何探针：标签页 title 与内容', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final catId = await database.tagDao.createTag(name: '猫');
    final summaries = [
      TagWithCount(
        tag: Tag(id: catId, name: '猫', color: 0xFFFF7A45, createdAt: 0),
        count: 2,
      ),
      TagWithCount(
        tag: Tag(id: catId + 1, name: '狗', color: null, createdAt: 0),
        count: 1,
      ),
    ];
    await pumpPrismApp(
      tester,
      viewSize: const Size(1400, 900),
      tagSummaries: summaries,
      extraOverrides: [appDatabaseProvider.overrideWithValue(database)],
    );
    await tester.tap(
      find.descendant(
        of: find.byType(GroupedSidebar),
        matching: find.text('标签管理'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TagsPage), findsOneWidget);

    Rect rectOf(Finder f) => tester.getRect(f);
    void dump(String label, Finder f) {
      if (f.evaluate().isEmpty) {
        // ignore: avoid_print
        print('PROBE $label: <missing>');
        return;
      }
      // ignore: avoid_print
      print('PROBE $label: ${rectOf(f)}');
    }

    Finder inPage(Finder f) =>
        find.descendant(of: find.byType(TagsPage), matching: f);
    dump('appbar-title', inPage(find.text('标签管理')));
    dump('page', find.byType(TagsPage));
    dump('listview', inPage(find.byType(ListView)).first);
    dump('card0', inPage(find.byType(Card)).first);
    dump('row0-title', inPage(find.text('猫')).first);
    dump('scaffoldbar', inPage(find.byType(ScaffoldBar)));
    dump('appbar', inPage(find.byType(AppBar)));
    final mq = tester.widget<MediaQuery>(
      find
          .ancestor(
            of: find.byType(TagsPage),
            matching: find.byType(MediaQuery),
          )
          .last,
    );
    // ignore: avoid_print
    print('PROBE outer-mediaQuery.padding: ${mq.data.padding}');
    final innerMq = find
        .descendant(
          of: find.byType(TagsPage),
          matching: find.byType(MediaQuery),
        )
        .evaluate();
    for (final e in innerMq) {
      final w = e.widget as MediaQuery;
      // ignore: avoid_print
      print('PROBE inner-MQ padding=${w.data.padding} viewInsets=${w.data.viewInsets}');
    }
    // 从 ListView 向上回溯每个祖先的类型与所见 MediaQuery padding。
    var node = inPage(find.byType(ListView)).evaluate().first;
    for (var i = 0; i < 22 && node != null; i++) {
      final w = node.widget;
      final mq = node.findAncestorWidgetOfType<MediaQuery>();
      // ignore: avoid_print
      print('PROBE anc[$i] ${w.runtimeType} mqPadding=${mq?.data.padding}');
      node = node.parent;
    }
  });
}
