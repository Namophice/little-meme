import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/doutula_market.dart';

/// 表情包市场对外元数据（D-OS-06 / D-OS-07 / D-OS-16）。
///
/// 设置页与 README 致谢均从注册表读取，后续新增启用市场时同步展示。
class MarketDescriptor {
  const MarketDescriptor({
    required this.id,
    required this.displayName,
    required this.homeUrl,
    required this.attributionNote,
  });

  final String id;
  final String displayName;
  final String homeUrl;

  /// 来源与版权提示文案（供设置页展示，呼应 R-OS-03）。
  final String attributionNote;
}

/// 当前启用的斗图啦市场信息（D-OS-16：经确认由源站不可达的 doutuba.com 改为斗图啦）。
const MarketDescriptor doutulaMarketDescriptor = MarketDescriptor(
  id: DoutulaMarket.marketId,
  displayName: DoutulaMarket.marketDisplayName,
  homeUrl: DoutulaMarket.defaultHomeUrl,
  attributionNote: '图片版权归原作者与市场所有',
);

/// 当前应用注册并启用的表情包市场列表（D-OS-06：当前仅启用一个市场）。
const List<MarketDescriptor> defaultEnabledMarkets = <MarketDescriptor>[
  doutulaMarketDescriptor,
];

/// 市场注册表 Provider：设置页关于区与搜索入口共享此来源。
final marketRegistryProvider = Provider<List<MarketDescriptor>>(
  (ref) => defaultEnabledMarkets,
);
