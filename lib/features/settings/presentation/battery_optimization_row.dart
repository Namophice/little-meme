import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../platform/battery_optimization_service.dart';
import '../../common/widgets/banner_feedback.dart';

/// 电池优化白名单状态行（FR-UX25 后半句）：副标题显示当前是否已加入白名单，
/// 点按直接打开系统「忽略电池优化」列表页；从系统页返回应用时自动刷新状态。
///
/// 独立部件（风格参照 [ThemeColorPicker]），文件内自管理状态便于测试。
class BatteryOptimizationRow extends ConsumerStatefulWidget {
  const BatteryOptimizationRow({super.key});

  @override
  ConsumerState<BatteryOptimizationRow> createState() =>
      _BatteryOptimizationRowState();
}

class _BatteryOptimizationRowState extends ConsumerState<BatteryOptimizationRow>
    with WidgetsBindingObserver {
  /// null = 尚未查询到结果（副标题暂不显示）。
  bool? _ignoring;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 从系统设置页返回应用时刷新白名单状态。
    if (state == AppLifecycleState.resumed) {
      unawaited(_refresh());
    }
  }

  Future<void> _refresh() async {
    final service = ref.read(batteryOptimizationServiceProvider);
    final ignoring = await service.isIgnoringBatteryOptimizations();
    if (!mounted) {
      return;
    }
    setState(() => _ignoring = ignoring);
  }

  Future<void> _openSettings() async {
    final service = ref.read(batteryOptimizationServiceProvider);
    final opened = await service.openSettings();
    if (!opened && mounted) {
      showAppBanner(
        context,
        AppLocalizations.of(context).settingsBatteryOptimizationOpenFailed,
        BannerLevel.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ignoring = _ignoring;
    final subtitle = switch (ignoring) {
      null => null,
      true => l10n.settingsBatteryOptimizationAdded,
      false => l10n.settingsBatteryOptimizationNotAdded,
    };
    return PressRegion(
      onTap: () => unawaited(_openSettings()),
      overlay: PressRegion.pressOverlay,
      child: ListRow(
        title: Text(l10n.settingsBatteryOptimization),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: const GlyphIcon(Glyphs.chevronForward),
      ),
    );
  }
}
