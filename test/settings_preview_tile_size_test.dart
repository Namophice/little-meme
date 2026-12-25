import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/settings/data/settings_repository.dart';
import 'package:little_meme/features/settings/domain/app_settings.dart';
import 'package:prism_ui/prism_ui.dart' show Chip, NavigationDock;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_prism_app.dart';

/// 预览图片框尺寸档位测试（FR-UX19 / T-UX20 / AC-UX20 / AC-UX22）。
void main() {
  group('PreviewTileSize.parse', () {
    test('五档键值 → 对应档位', () {
      expect(PreviewTileSize.parse('xs'), PreviewTileSize.extraSmall);
      expect(PreviewTileSize.parse('s'), PreviewTileSize.small);
      expect(PreviewTileSize.parse('m'), PreviewTileSize.medium);
      expect(PreviewTileSize.parse('l'), PreviewTileSize.large);
      expect(PreviewTileSize.parse('xl'), PreviewTileSize.extraLarge);
    });

    test('缺键 / 非法值回退标准', () {
      expect(PreviewTileSize.parse(null), PreviewTileSize.medium);
      expect(PreviewTileSize.parse('bogus'), PreviewTileSize.medium);
    });

    test('档位边长符合规格（96/128/160/208/264）', () {
      expect(PreviewTileSize.extraSmall.extent, 96);
      expect(PreviewTileSize.small.extent, 128);
      expect(PreviewTileSize.medium.extent, 160);
      expect(PreviewTileSize.large.extent, 208);
      expect(PreviewTileSize.extraLarge.extent, 264);
    });
  });

  group('预览尺寸持久化', () {
    test('保存与读取回环', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      await repository.savePreviewTileSize(PreviewTileSize.extraLarge);
      final loaded = repository.load(systemLanguageCode: 'zh');
      expect(loaded.previewTileSize, PreviewTileSize.extraLarge);
    });

    test('缺键回退标准', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      expect(
        repository.load(systemLanguageCode: 'zh').previewTileSize,
        PreviewTileSize.medium,
      );
    });
  });

  group('设置页预览图片框尺寸', () {
    const viewSize = Size(400, 800);

    /// 指定文案所在的 Chip（用于断言选中态）。
    Finder chipWithLabel(String label) => find.ancestor(
      of: find.text(label),
      matching: find.byType(Chip),
    );

    Future<SharedPreferences> openSettings(WidgetTester tester) async {
      final preferences = await pumpPrismApp(tester, viewSize: viewSize);
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationDock),
          matching: find.text('设置'),
        ),
      );
      await tester.pumpAndSettle();
      return preferences;
    }

    testWidgets('显示五档且默认选中「标准」（AC-UX20）', (tester) async {
      await openSettings(tester);

      await tester.ensureVisible(find.text('预览图片框尺寸'));
      for (final label in ['特小', '小', '标准', '大', '特大']) {
        expect(find.text(label), findsWidgets, reason: '应有档位「$label」');
      }
      expect(tester.widget<Chip>(chipWithLabel('标准')).selected, isTrue);
    });

    testWidgets('切换「特大」即时持久化（AC-UX20 / AC-UX22）', (tester) async {
      final preferences = await openSettings(tester);

      await tester.ensureVisible(find.text('特大'));
      await tester.tap(find.text('特大'));
      await tester.pumpAndSettle();

      expect(preferences.getString('settings.preview_tile_size'), 'xl');
      expect(tester.widget<Chip>(chipWithLabel('特大')).selected, isTrue);
    });
  });
}
