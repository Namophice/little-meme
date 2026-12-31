import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/backup/data/webdav_client.dart';
import 'package:little_meme/features/backup/domain/backup_error_code.dart';
import 'package:little_meme/features/backup/domain/webdav_config.dart';

import 'fake_webdav.dart';

void main() {
  late FakeWebdavServer server;
  late WebdavConfig config;

  setUp(() async {
    server = await FakeWebdavServer.start();
    config = WebdavConfig(
      baseUrl: server.baseUri.toString(),
      username: 'user',
      password: 'pass',
      backupDir: 'backups',
    );
  });

  tearDown(() async {
    await server.close();
  });

  test('连接测试成功（PROPFIND Depth 0 返回 207）', () async {
    final client = WebdavClient(config);
    await expectLater(client.testConnection(), completes);
  });

  test('上传后列表可见且按时间倒序', () async {
    final client = WebdavClient(config);
    await client.ensureBackupDirectory();
    final file = File.fromUri(
      Uri.parse('${Directory.systemTemp.path}/webdav_upload_test.bin'),
    );
    await file.writeAsBytes(List.filled(100, 7));

    await client.upload(file, 'littlememe-backup-20260101-000001.zip');
    await client.upload(file, 'littlememe-backup-20260101-000002.zip');

    final entries = await client.listBackups();
    expect(
      entries.map((e) => e.name),
      containsAll([
        'littlememe-backup-20260101-000001.zip',
        'littlememe-backup-20260101-000002.zip',
      ]),
    );
    expect(entries.map((e) => e.name), [
      'littlememe-backup-20260101-000002.zip',
      'littlememe-backup-20260101-000001.zip',
    ]);
    expect(entries.first.size, 100);

    await file.delete();
  });

  test('新旧格式同时识别、按文件名时间排序并过滤无关 zip（AC-BL-04）', () async {
    final client = WebdavClient(config);
    await client.ensureBackupDirectory();
    final file = File.fromUri(
      Uri.parse('${Directory.systemTemp.path}/webdav_names_test.bin'),
    );
    await file.writeAsBytes([1]);
    final names = [
      '20260101-000002.zip',
      '20260102-000004-1.zip',
      '20260103-000003-restore.zip',
      'littlememe-backup-20260104-000001.zip',
    ];
    for (final name in names) {
      await client.upload(file, name);
    }
    for (final name in ['notes.zip', 'photo-20260101.zip']) {
      await client.upload(file, name);
    }

    final entries = await client.listBackups();

    expect(entries.map((e) => e.name), [
      'littlememe-backup-20260104-000001.zip',
      '20260103-000003-restore.zip',
      '20260102-000004-1.zip',
      '20260101-000002.zip',
    ]);
    await file.delete();
  });

  test('合法日期优先文件名，非法日期回退到服务端修改时间', () async {
    final client = WebdavClient(config);
    await client.ensureBackupDirectory();
    final file = File.fromUri(
      Uri.parse('${Directory.systemTemp.path}/webdav_sort_fallback.bin'),
    );
    await file.writeAsBytes([1]);
    await client.upload(file, '20260101-000001.zip');
    await client.upload(file, '20260101-000002.zip');
    await client.upload(file, '20260230-000001.zip');
    await client.upload(file, '20260231-000001.zip');
    server.setModified(
      '/backups/20260101-000001.zip',
      DateTime.utc(2026, 1, 9),
    );
    server.setModified(
      '/backups/20260101-000002.zip',
      DateTime.utc(2026, 1, 1),
    );
    server.setModified(
      '/backups/20260230-000001.zip',
      DateTime.utc(2026, 1, 3),
    );
    server.setModified(
      '/backups/20260231-000001.zip',
      DateTime.utc(2026, 1, 2),
    );

    final entries = await client.listBackups();

    expect(entries.map((e) => e.name), [
      '20260230-000001.zip',
      '20260231-000001.zip',
      '20260101-000002.zip',
      '20260101-000001.zip',
    ]);
    await file.delete();
  });

  test('删除远端备份成功后文件从服务端与列表消失（AC-V20-03）', () async {
    final client = WebdavClient(config);
    await client.ensureBackupDirectory();
    server.putFile('/backups/20260101-000001.zip', [1, 2, 3]);
    server.putFile('/backups/20260102-000002.zip', [4, 5, 6]);

    await client.delete('20260101-000001.zip');

    expect(server.files.containsKey('/backups/20260101-000001.zip'), isFalse);
    expect(server.files.containsKey('/backups/20260102-000002.zip'), isTrue);
    final entries = await client.listBackups();
    expect(entries.map((e) => e.name), ['20260102-000002.zip']);
  });

  test('删除不存在的远端备份（404）映射为 notFound（AC-V20-04）', () async {
    final client = WebdavClient(config);
    await client.ensureBackupDirectory();

    await expectLater(
      client.delete('20260101-999999.zip'),
      throwsA(
        isA<BackupException>().having(
          (e) => e.code,
          'code',
          BackupErrorCode.notFound,
        ),
      ),
    );
  });

  test('下载与上传内容一致', () async {
    final client = WebdavClient(config);
    await client.ensureBackupDirectory();
    final source = File.fromUri(
      Uri.parse('${Directory.systemTemp.path}/webdav_src.bin'),
    );
    final bytes = List<int>.generate(256, (i) => i);
    await source.writeAsBytes(bytes);
    await client.upload(source, 'littlememe-backup-20260101-000003.zip');

    final target = File.fromUri(
      Uri.parse('${Directory.systemTemp.path}/webdav_dst.bin'),
    );
    await client.download('littlememe-backup-20260101-000003.zip', target);
    expect(await target.readAsBytes(), bytes);

    await source.delete();
    await target.delete();
  });

  test('认证失败映射为 authFailed', () async {
    // 指向一个恒定返回 401 的服务。
    final authServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    authServer.listen((request) async {
      request.response.statusCode = 401;
      await request.response.close();
    });
    addTearDown(() => authServer.close(force: true));

    final failing = WebdavClient(
      WebdavConfig(
        baseUrl: 'http://127.0.0.1:${authServer.port}/',
        username: 'u',
        password: 'p',
        backupDir: 'b',
      ),
    );
    await expectLater(
      failing.testConnection(),
      throwsA(
        isA<BackupException>().having(
          (e) => e.code,
          'code',
          BackupErrorCode.authFailed,
        ),
      ),
    );
  });

  test('存储不足（507）映射为 insufficientStorage', () async {
    final storageServer = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    storageServer.listen((request) async {
      request.response.statusCode = 507;
      await request.response.close();
    });
    addTearDown(() => storageServer.close(force: true));

    final client = WebdavClient(
      WebdavConfig(
        baseUrl: 'http://127.0.0.1:${storageServer.port}/',
        username: 'u',
        password: 'p',
        backupDir: 'b',
      ),
    );
    final file = File.fromUri(
      Uri.parse('${Directory.systemTemp.path}/webdav_507.bin'),
    );
    await file.writeAsBytes([1, 2, 3]);
    await expectLater(
      client.upload(file, 'littlememe-backup-20260101-000004.zip'),
      throwsA(
        isA<BackupException>().having(
          (e) => e.code,
          'code',
          BackupErrorCode.insufficientStorage,
        ),
      ),
    );
    await file.delete();
  });
}
