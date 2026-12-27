import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/image/thumbnail_generator.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/meme_storage.dart';
import 'package:little_meme/features/import/application/thumbnail_queue.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late AppPaths paths;
  late MemeStorage storage;
  late AppDatabase database;
  late ThumbnailQueue queue;
  final generatedThumbs = <String>[];

  setUp(() async {
    root = Directory.systemTemp.createTempSync('little_meme_thumb_test_');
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
    generatedThumbs.clear();
    queue = ThumbnailQueue(
      dao: database.memeDao,
      storage: storage,
      generator: (file) async {
        generatedThumbs.add(file.path);
        final image = img.Image(width: 8, height: 8);
        img.fill(image, color: img.ColorRgb8(1, 2, 3));
        return ThumbnailBytes(bytes: img.encodePng(image), extension: 'webp');
      },
    );
  });

  tearDown(() async {
    await database.close();
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  Future<Meme> insertMeme(String fileName) async {
    final id = await database.memeDao.insertMeme(
      MemesCompanion.insert(
        fileName: fileName,
        contentHash: 'hash-$fileName',
        format: 'png',
        width: 8,
        height: 8,
        byteSize: 1,
        importedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    // 源文件落地，供缩略图生成器读取（本测试生成器不真正读文件）。
    await storage.paths.memeFile(fileName).create(recursive: true);
    return (await database.memeDao.all()).singleWhere((m) => m.id == id);
  }

  test('enqueue 生成缩略图并更新 thumb_name', () async {
    final meme = await insertMeme('ab/cd/test1234567890.png');

    queue.enqueue(meme);
    await queue.drain();

    final updated = (await database.memeDao.all()).single;
    expect(updated.thumbName, isNotNull);
    // 缩略图路径按编码重新分片（te/st/…），与源文件目录无关。
    expect(updated.thumbName, 'te/st/test1234567890.webp');
    expect(await paths.thumbFile(updated.thumbName!).exists(), isTrue);
  });

  test('同一条目不重复排队', () async {
    final meme = await insertMeme('ab/cd/onlyone1234567890.png');

    queue.enqueue(meme);
    queue.enqueue(meme);
    await queue.drain();

    expect(generatedThumbs, hasLength(1));
  });

  test('生成失败重试一次，仍失败保留 NULL', () async {
    var attempts = 0;
    final failingQueue = ThumbnailQueue(
      dao: database.memeDao,
      storage: storage,
      generator: (file) async {
        attempts += 1;
        throw const FileSystemException('boom');
      },
    );
    final meme = await insertMeme('ab/cd/failing123456789.png');

    failingQueue.enqueue(meme);
    await failingQueue.drain();

    expect(attempts, 2); // 首次 + 重试 1 次。
    final updated = (await database.memeDao.all()).single;
    expect(updated.thumbName, isNull);
  });

  test('backfillMissing 只补缺缩略图的记录（已有缩略图文件不重建）', () async {
    final missing = await insertMeme('ab/cd/missing123456789.png');
    final done = await insertMeme('ab/cd/done1234567890.png');
    final thumbName = 'ab/cd/done1234567890.webp';
    await database.memeDao.setThumbName(done.id, thumbName);
    await paths.thumbFile(thumbName).create(recursive: true);

    await queue.backfillMissing();

    expect(generatedThumbs, hasLength(1));
    expect(generatedThumbs.single, contains(missing.fileName));
  });

  test('backfillMissing 重建 thumb_name 存在但文件缺失的缩略图', () async {
    final lost = await insertMeme('ab/cd/lost123456789.png');
    // 记录已指向缩略图，但文件被删除（模拟历史版本启动自检误删）。
    await database.memeDao.setThumbName(lost.id, 'ab/cd/lost123456789.webp');

    await queue.backfillMissing();

    expect(generatedThumbs, hasLength(1));
    expect(generatedThumbs.single, contains(lost.fileName));
    final updated = (await database.memeDao.all()).single;
    expect(await paths.thumbFile(updated.thumbName!).exists(), isTrue);
  });
}
