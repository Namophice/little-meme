import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/meme_filter.dart';
import 'package:little_meme/core/db/tables.dart' show searchCacheRecordSource;
import 'package:little_meme/core/image/thumbnail_generator.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/meme_storage.dart';
import 'package:little_meme/features/import/application/import_pipeline.dart';
import 'package:little_meme/features/import/application/thumbnail_queue.dart';
import 'package:little_meme/features/import/domain/cancel_token.dart';
import 'package:little_meme/features/import/domain/import_models.dart';
import 'package:little_meme/features/online_search/application/search_result_cache.dart';
import 'package:little_meme/features/online_search/domain/meme_market.dart';
import 'package:path/path.dart' as p;

Uint8List _pngBytes({int red = 40, int width = 16, int height = 16}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(red, 120, 200));
  return img.encodePng(image);
}

MarketItem _item({
  required String id,
  required String url,
  String marketId = 'doutula',
}) {
  return MarketItem(
    id: id,
    marketId: marketId,
    originalUrl: url,
    isAnimated: false,
  );
}

void main() {
  late Directory root;
  late AppPaths paths;
  late AppDatabase database;
  late MemeStorage storage;
  late ImportPipeline pipeline;
  late ThumbnailQueue thumbnailQueue;
  late DateTime fixedNow;

  SearchResultCache buildCache({int maxCacheBytes = 256 * 1024 * 1024}) {
    return SearchResultCache(
      dao: database.memeDao,
      paths: paths,
      pipeline: pipeline,
      thumbnailQueue: thumbnailQueue,
      now: () => fixedNow,
      maxCacheBytes: maxCacheBytes,
    );
  }

  setUp(() async {
    root = Directory.systemTemp.createTempSync('little_meme_result_cache_');
    paths = AppPaths(
      root: root,
      memes: Directory(p.join(root.path, 'memes')),
      thumbs: Directory(p.join(root.path, 'thumbs')),
      tmp: Directory(p.join(root.path, 'tmp')),
      logs: Directory(p.join(root.path, 'logs')),
    );
    await paths.ensureLayout();
    database = AppDatabase(NativeDatabase.memory());
    storage = MemeStorage(paths);
    fixedNow = DateTime.utc(2027, 1, 1, 12);
    pipeline = ImportPipeline(
      dao: database.memeDao,
      storage: storage,
      now: () => fixedNow,
    );
    thumbnailQueue = ThumbnailQueue(
      dao: database.memeDao,
      storage: storage,
      generator: (file) async =>
          ThumbnailBytes(bytes: _pngBytes(red: 7), extension: 'png'),
    );
  });

  tearDown(() async {
    await database.close();
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  /// 写入一张临时源图并返回文件。
  Future<File> writeSource(String name, Uint8List bytes) async {
    final file = File(p.join(root.path, name));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  group('可见集单点化（D-I49-01 / AC-I49-06）', () {
    test('缓存行不进入网格、计数、随机一张与仅收藏筛选；all() 仍返回全量', () async {
      final dao = database.memeDao;
      final cache = buildCache();

      // 一条用户导入记录 + 一条缓存记录。
      await dao.insertMeme(
        MemesCompanion.insert(
          fileName: 'aa/bb/user.png',
          contentHash: 'user-hash',
          format: 'png',
          width: 16,
          height: 16,
          byteSize: 100,
          importedAt: 1,
        ),
      );
      final source = await writeSource('cache.png', _pngBytes(red: 90));
      final stored = await cache.store(
        _item(id: 'p1', url: 'https://example.com/p1.png'),
        sourceFile: source,
      );
      expect(stored, isNotNull);
      expect(stored!.meme.recordSource, searchCacheRecordSource);

      const filter = MemeFilter();
      expect(await dao.watchFilteredCount(filter).first, 1);
      expect((await dao.watchFilteredPage(filter).first).length, 1);
      expect(await dao.watchCount().first, 1);
      expect((await dao.page()).length, 1);
      expect(await dao.pickRandom(filter), isNotNull);
      expect(await dao.allFavorited(), isEmpty);

      // 内部全量查询不过滤：启动自检依赖它，否则缓存文件会被当孤儿删除。
      expect((await dao.all()).length, 2);
      expect(await dao.pendingThumbs(), hasLength(2));
      expect(await dao.findByHash('user-hash'), isNotNull);
    });

    test('缓存行不进入收藏优先面板', () async {
      final dao = database.memeDao;
      final cache = buildCache();
      final source = await writeSource('c.png', _pngBytes(red: 33));
      await cache.store(
        _item(id: 'p2', url: 'https://example.com/p2.png'),
        sourceFile: source,
      );

      final page = await dao
          .watchFavoritesFirstPage(const MemeFilter())
          .first;
      expect(page, isEmpty);
    });
  });

  group('缓存命中（CACHE-LOOKUP / D-I49-08）', () {
    test('同（市场 + 地址）二次查询命中本地资源，且不新增行', () async {
      final cache = buildCache();
      final item = _item(id: 'p3', url: 'https://example.com/p3.png');
      final source = await writeSource('p3.png', _pngBytes(red: 55));

      expect(await cache.lookup(item), isNull);

      final stored = await cache.store(item, sourceFile: source);
      expect(stored, isNotNull);

      final hit = await cache.lookup(item);
      expect(hit, isNotNull);
      expect(hit!.originalFile.existsSync(), isTrue);
      expect(hit.meme.sourceMarket, 'doutula');
      expect(hit.meme.sourceUrl, 'https://example.com/p3.png');

      // 命中不产生第二行。
      expect((await database.memeDao.all()).length, 1);
    });

    test('地址不同不命中；市场不同不命中', () async {
      final cache = buildCache();
      final item = _item(id: 'p4', url: 'https://example.com/p4.png');
      final source = await writeSource('p4.png', _pngBytes(red: 66));
      await cache.store(item, sourceFile: source);

      expect(
        await cache.lookup(_item(id: 'p4', url: 'https://example.com/other.png')),
        isNull,
      );
      expect(
        await cache.lookup(
          _item(id: 'p4', url: 'https://example.com/p4.png', marketId: 'other'),
        ),
        isNull,
      );
    });

    test('记录在但原图文件缺失时按未命中处理', () async {
      final cache = buildCache();
      final item = _item(id: 'p5', url: 'https://example.com/p5.png');
      final source = await writeSource('p5.png', _pngBytes(red: 77));
      final stored = await cache.store(item, sourceFile: source);
      expect(stored, isNotNull);

      stored!.originalFile.deleteSync();
      expect(await cache.lookup(item), isNull);
    });

    test('同内容哈希已存在（用户行）时不新增行，仅补记缓存键且保持可见', () async {
      final dao = database.memeDao;
      final cache = buildCache();
      final bytes = _pngBytes(red: 88);
      final source = await writeSource('dup.png', bytes);

      // 用户先导入了同内容图片。
      final userResult = await pipeline.process(
        ImportCandidate(
          sourcePath: source.path,
          displayName: 'dup.png',
          byteSize: bytes.length,
        ),
        cancel: CancelToken(),
      );
      expect(userResult.status, ImportItemStatus.succeeded);

      // 搜索缓存再落同内容 → 不新增行。
      final stored = await cache.store(
        _item(id: 'p6', url: 'https://example.com/p6.png'),
        sourceFile: source,
      );
      expect(stored, isNotNull);
      expect((await dao.all()).length, 1);

      final meme = (await dao.all()).single;
      expect(meme.recordSource, isNull, reason: '用户导入记录必须保持可见');
      expect(meme.sourceUrl, 'https://example.com/p6.png', reason: '缺地址时补记缓存键');
      expect(await dao.watchCount().first, 1, reason: '用户行仍在可见集');
    });
  });

  group('缓存行提升为用户记录（裁定 / 步骤 9）', () {
    test('隐性导入命中缓存行后清空来源标记、保留地址、不产生第二行', () async {
      final dao = database.memeDao;
      final cache = buildCache();
      final bytes = _pngBytes(red: 99);
      final source = await writeSource('p7.png', bytes);
      final item = _item(id: 'p7', url: 'https://example.com/p7.png');

      await cache.store(item, sourceFile: source);
      expect(await dao.watchCount().first, 0, reason: '缓存行不可见');

      // 用户点击搜索结果 → 走导入流水线（无 cacheMark）。
      final result = await pipeline.process(
        ImportCandidate(
          sourcePath: source.path,
          displayName: 'p7.png',
          byteSize: bytes.length,
        ),
        cancel: CancelToken(),
      );
      expect(result.status, ImportItemStatus.skipped);

      final rows = await dao.all();
      expect(rows.length, 1, reason: 'contentHash 唯一，不得产生第二行');
      final promoted = rows.single;
      expect(promoted.recordSource, isNull, reason: '提升后进入可见集');
      expect(promoted.sourceUrl, 'https://example.com/p7.png', reason: '保留缓存地址');
      expect(await dao.watchCount().first, 1);
    });
  });

  group('容量淘汰（DM-I49-03）', () {
    test('超限时按最近使用时间淘汰最旧，行 + 原图 + 缩略图一并删除', () async {
      final dao = database.memeDao;
      // 上限压到 1 字节：每次落库后都会触发淘汰。
      final cache = buildCache(maxCacheBytes: 1);

      final older = await cache.store(
        _item(id: 'old', url: 'https://example.com/old.png'),
        sourceFile: await writeSource('old.png', _pngBytes(red: 10)),
      );
      expect(older, isNotNull);
      final olderPath = older!.originalFile.path;

      fixedNow = fixedNow.add(const Duration(minutes: 5));
      final newer = await cache.store(
        _item(id: 'new', url: 'https://example.com/new.png'),
        sourceFile: await writeSource('new.png', _pngBytes(red: 20)),
      );
      expect(newer, isNotNull);

      // 上限极小 → 全部缓存行被淘汰，文件一并删除。
      expect(await dao.cacheUsage(), (count: 0, bytes: 0));
      expect(File(olderPath).existsSync(), isFalse);
    });

    test('淘汰绝不触碰收藏与用户导入记录', () async {
      final dao = database.memeDao;
      final cache = buildCache(maxCacheBytes: 1);

      await dao.insertMeme(
        MemesCompanion.insert(
          fileName: 'cc/dd/fav.png',
          contentHash: 'fav-hash',
          format: 'png',
          width: 16,
          height: 16,
          byteSize: 5000,
          importedAt: 1,
          favoritedAt: const Value(2),
        ),
      );
      await cache.store(
        _item(id: 'x', url: 'https://example.com/x.png'),
        sourceFile: await writeSource('x.png', _pngBytes(red: 30)),
      );

      final rows = await dao.all();
      expect(rows.length, 1);
      expect(rows.single.contentHash, 'fav-hash');
      expect(await dao.allFavorited(), hasLength(1));
    });
  });

  group('最近使用时间节流（步骤 10）', () {
    test('命中只在内存累计，flushUsage 才落盘', () async {
      final dao = database.memeDao;
      final cache = buildCache();
      final item = _item(id: 'p8', url: 'https://example.com/p8.png');
      final source = await writeSource('p8.png', _pngBytes(red: 44));
      final stored = await cache.store(item, sourceFile: source);
      expect(stored, isNotNull);

      fixedNow = fixedNow.add(const Duration(hours: 3));
      await cache.lookup(item);

      var row = (await dao.all()).single;
      expect(
        row.cacheLastUsedAt,
        stored!.meme.cacheLastUsedAt,
        reason: '命中不应立即写库（避免 drift 流重跑导致网格抖动）',
      );

      await cache.flushUsage();
      row = (await dao.all()).single;
      expect(row.cacheLastUsedAt, fixedNow.toUtc().millisecondsSinceEpoch);
    });

    test('touchUsage 在间隔内不落盘，超过间隔才落盘', () async {
      final dao = database.memeDao;
      final cache = buildCache();
      final item = _item(id: 'p9', url: 'https://example.com/p9.png');
      final source = await writeSource('p9.png', _pngBytes(red: 45));
      await cache.store(item, sourceFile: source);

      // 先强制落盘一次，建立节流基线（未落盘过时 touchUsage 会立即写，
      // 以限定“最近使用时间”的最大陈旧度）。
      await cache.flushUsage();
      final baseline = fixedNow.toUtc().millisecondsSinceEpoch;
      expect((await dao.all()).single.cacheLastUsedAt, baseline);

      fixedNow = fixedNow.add(const Duration(minutes: 1));
      await cache.lookup(item);
      await cache.touchUsage();
      expect(
        (await dao.all()).single.cacheLastUsedAt,
        baseline,
        reason: '距上次落盘不足间隔时不写库',
      );

      fixedNow = fixedNow.add(const Duration(minutes: 30));
      await cache.lookup(item);
      await cache.touchUsage();
      expect(
        (await dao.all()).single.cacheLastUsedAt,
        fixedNow.toUtc().millisecondsSinceEpoch,
        reason: '超过间隔后批量落盘',
      );
    });
  });
}

