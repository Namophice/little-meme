import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/shell/grouped_sidebar.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/daos/tag_dao.dart';

import 'support/pump_prism_app.dart';

void main() {
    testWidgets('semantics tree probe', (tester) async {
        final summaries = [
            TagWithCount(
                tag: Tag(id: 1, name: '猫', color: 0xFFFF7A45, createdAt: 0),
                count: 2,
            ),
        ];
        await pumpPrismApp(
            tester,
            viewSize: const Size(1400, 900),
            tagSummaries: summaries,
        );
        await tester.tap(
            find.descendant(
                of: find.byType(GroupedSidebar),
                matching: find.text('标签管理'),
            ),
        );
        await tester.pumpAndSettle();

        final handle = tester.ensureSemantics();
        final root = tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode;
        void walk(SemanticsNode node, int depth) {
            final data = node.getSemanticsData();
            if (data.label.isNotEmpty ||
                data.value.isNotEmpty ||
                (data.tooltip?.isNotEmpty ?? false)) {
                debugPrint('${'  ' * depth}#${node.id} '
                    'rect=${node.rect} label=[${data.label}] '
                    'value=[${data.value}] tooltip=[${data.tooltip}] '
                    'flags=${data.flagsCollection} actions=${data.actions}');
            }
            node.visitChildren((child) {
                walk(child, depth + 1);
                return true;
            });
        }

        walk(root!, 0);
        handle.dispose();
    });
}
