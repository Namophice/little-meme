import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart';

void main() {
  test('schema v1 supports memes, tags and empty-tag cleanup', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    expect(await database.memeDao.watchCount().first, 0);

    await database.memeDao.insertMeme(
      MemesCompanion.insert(
        fileName: 'a1/b2/test.gif',
        contentHash: 'abc123',
        format: 'gif',
        width: 128,
        height: 128,
        byteSize: 1024,
        importedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    expect(await database.memeDao.watchCount().first, 1);
    final found = await database.memeDao.findByHash('abc123');
    expect(found?.contentHash, 'abc123');

    await database.tagDao.createTag(name: '猫');
    final tag = (await database.tagDao.watchAllWithCounts().first).single;
    expect(tag.tag.name, '猫');
    expect(tag.count, 0);

    final memes = await database.memeDao.page();
    await database.tagDao.attachToMemes(
      memeIds: [memes.single.id],
      tagId: tag.tag.id,
    );
    final attached = (await database.tagDao.watchAllWithCounts().first).single;
    expect(attached.count, 1);

    await database.tagDao.detachFromMemes(
      memeIds: [memes.single.id],
      tagId: tag.tag.id,
    );
    await database.tagDao.purgeEmptyTags();
    expect(await database.tagDao.watchAllWithCounts().first, isEmpty);
  });

  test('content hash is unique', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final meme = MemesCompanion.insert(
      fileName: 'aa/bb/same.gif',
      contentHash: 'duplicate',
      format: 'gif',
      width: 16,
      height: 16,
      byteSize: 1,
      importedAt: 0,
    );
    await database.memeDao.insertMeme(meme);

    expect(
      () => database.memeDao.insertMeme(
        const MemesCompanion(
          fileName: Value('cc/dd/other.gif'),
          contentHash: Value('duplicate'),
          format: Value('gif'),
          width: Value(16),
          height: Value(16),
          byteSize: Value(1),
          importedAt: Value(0),
        ),
      ),
      throwsA(anything),
    );
  });
}
