import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/meme_storage.dart';
import 'package:little_meme/features/import/application/import_pipeline.dart';
import 'package:little_meme/features/import/application/thumbnail_queue.dart';
import 'package:little_meme/features/import/domain/import_models.dart';
import 'package:little_meme/features/online_search/application/search_image_cache.dart';
import 'package:little_meme/features/online_search/application/search_import_service.dart';
import 'package:little_meme/features/online_search/domain/meme_market.dart';
import 'package:path/path.dart' as p;

Uint8List _pngBytes({int seed = 1}) {
  final image = img.Image(width: 16, height: 16);
  img.fill(image, color: img.ColorRgb8(seed * 10 % 255, 100, 150));
  return img.encodePng(image);
}

class _StubMarket implements MemeMarket {
  _StubMarket(this.bytesById);

  final Map<String, Uint8List> bytesById;
  final Set<String> failIds = <String>{};

  @override
  String get id => 'stub';

  @override
  String get displayName => '测试市场';

  @override
  Uri get homeUrl => Uri.parse('https://example.com');

  @override
  Future<MarketSearchPage> search(
    String keyword, {
    int page = 1,
    MarketCancelToken? cancel,
  }) async => const MarketSearchPage(items: [], hasMore: false);

  @override
  Future<MarketImageStream> fetchImage(
    MarketItem item, {
    MarketCancelToken? cancel,
    bool allowReferer = false,
    int? maxBytes,
  }) async {
    if (failIds.contains(item.id)) {
      throw const MarketException(MarketErrorCode.network, '模拟下载失败');
    }
    final bytes = bytesById[item.id]!;
    return MarketImageStream(
      stream: Stream.value(bytes),
      contentLength: bytes.length,
      contentType: 'image/png',
    );
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  late Directory root;
  late AppPaths paths;
  late MemeStorage storage;
  late AppDatabase database;
  late _StubMarket market;
  late SearchImageCache cache;
  late SearchImportService service;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('little_meme_search_import_');
    paths = AppPaths(
      root: root,
      memes: Directory(p.join(root.path, 'memes')),
      thumbs: Directory(p.join(root.path, 'thumbs')),
      tmp: Directory(p.join(root.path, 'tmp')),
      logs: Directory(p.join(root.path, 'logs')),
    );
    await paths.ensureLayout();
    storage = MemeStorage(paths);
    database = AppDatabase(NativeDatabase.memory());
    market = _StubMarket({
      'm1': _pngBytes(seed: 1),
      'm2': Uint8List.fromList([1, 2, 3, 4, 5]), // 非法图片格式
    });
    cache = SearchImageCache(paths: paths, market: market);
    final pipeline = ImportPipeline(
      dao: database.memeDao,
      storage: storage,
      now: () => DateTime.utc(2026, 12, 31, 10),
    );
    final thumbQueue = ThumbnailQueue(
      dao: database.memeDao,
      storage: storage,
      generator: (file) async => throw const FormatException('skip'),
    );
    service = SearchImportService(
      imageCache: cache,
      pipeline: pipeline,
      thumbnailQueue: thumbQueue,
      dao: database.memeDao,
    );
  });

  tearDown(() async {
    cache.cancelDisplayDownloads();
    await database.close();
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  test('首次隐性导入正式入库返回 Meme；重复导入复用既有记录不产生重复行（AC-OS-09）', () async {
    const item = MarketItem(
      id: 'm1',
      marketId: 'stub',
      originalUrl: 'https://example.com/m1.png',
      title: '猫猫表情',
      isAnimated: false,
    );

    final first = await service.importItem(item);
    expect(first, isNotNull);
    expect(first!.isSuccess, isTrue);
    expect(first.success!.wasNewlyImported, isTrue);
    expect(await database.memeDao.all(), hasLength(1));
    expect(paths.memeFile(first.meme!.fileName).existsSync(), isTrue);

    // 重复点击同一结果（甚至换一个市场 id 但同内容）：命中去重，返回既有 Meme，库内仍 1 条。
    const sameContentOtherId = MarketItem(
      id: 'm1-dup',
      marketId: 'stub',
      originalUrl: 'https://example.com/m1-dup.png',
      isAnimated: false,
    );
    market.bytesById['m1-dup'] = market.bytesById['m1']!;

    final second = await service.importItem(sameContentOtherId);
    expect(second, isNotNull);
    expect(second!.isSuccess, isTrue);
    expect(second.success!.wasNewlyImported, isFalse);
    expect(second.meme!.id, first.meme!.id);
    expect(await database.memeDao.all(), hasLength(1));
    // 临时 import_*.part 文件已清理。
    expect(
      cache.cacheDirectory.listSync().whereType<File>().where(
        (f) => p.basename(f.path).startsWith('import_'),
      ),
      isEmpty,
    );
  });

  test('下载失败或格式不支持时返回失败结果，不写库（AC-OS-08）', () async {
    const downloadFailItem = MarketItem(
      id: 'm1',
      marketId: 'stub',
      originalUrl: 'https://example.com/m1.png',
    );
    market.failIds.add('m1');
    final downloadFail = await service.importItem(downloadFailItem);
    expect(downloadFail!.isSuccess, isFalse);
    expect(downloadFail.marketFailureCode, MarketErrorCode.network);
    expect(await database.memeDao.all(), isEmpty);
    market.failIds.remove('m1');

    const badFormatItem = MarketItem(
      id: 'm2',
      marketId: 'stub',
      originalUrl: 'https://example.com/bad.png',
    );
    final formatFail = await service.importItem(badFormatItem);
    expect(formatFail!.isSuccess, isFalse);
    expect(formatFail.importFailureCode, ImportFailureCode.unsupportedFormat);
    expect(await database.memeDao.all(), isEmpty);
  });
}
