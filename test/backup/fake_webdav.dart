import 'dart:io';

/// 内存版 WebDAV 服务：支持 PROPFIND / MKCOL / PUT / GET，供备份 / 恢复测试用。
class FakeWebdavServer {
  FakeWebdavServer._(this._server);

  final HttpServer _server;
  final Map<String, List<int>> _files = {};
  final Map<String, DateTime> _modified = {};

  int get port => _server.port;

  Uri get baseUri => Uri.parse('http://127.0.0.1:$port/');

  /// 已上传对象的路径 → 内容。
  Map<String, List<int>> get files => Map.unmodifiable(_files);

  /// 设置 PROPFIND 返回的文件修改时间，供排序测试使用。
  void setModified(String path, DateTime modified) {
    _modified[path] = modified;
  }

  static Future<FakeWebdavServer> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fake = FakeWebdavServer._(server);
    server.listen((request) async {
      try {
        await fake._handle(request);
      } catch (_) {
        request.response.statusCode = 500;
        await request.response.close();
      }
    });
    return fake;
  }

  Future<void> close() => _server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    switch (request.method) {
      case 'MKCOL':
        request.response.statusCode = 201;
        await request.response.close();
      case 'PUT':
        final bytes = await request.fold<List<int>>(
          <int>[],
          (all, chunk) => all..addAll(chunk),
        );
        _files[request.uri.path] = bytes;
        request.response.statusCode = 201;
        await request.response.close();
      case 'GET':
        final bytes = _files[request.uri.path];
        if (bytes == null) {
          request.response.statusCode = 404;
          await request.response.close();
        } else {
          request.response
            ..statusCode = 200
            ..add(bytes);
          await request.response.close();
        }
      case 'PROPFIND':
        await _handlePropfind(request);
      default:
        request.response.statusCode = 405;
        await request.response.close();
    }
  }

  Future<void> _handlePropfind(HttpRequest request) async {
    final depth = request.headers.value('depth') ?? '0';
    final body = StringBuffer()
      ..write('<?xml version="1.0" encoding="utf-8"?>')
      ..write('<d:multistatus xmlns:d="DAV:">');
    if (depth == '1') {
      for (final path in _files.keys) {
        if (_isDirectChild(path, request.uri.path)) {
          body
            ..write('<d:response>')
            ..write('<d:href>$path</d:href>')
            ..write('<d:propstat><d:prop>')
            ..write(
              '<d:getlastmodified>${HttpDate.format((_modified[path] ?? DateTime.utc(2026, 1, 1)).toUtc())}</d:getlastmodified>',
            )
            ..write(
              '<d:getcontentlength>${_files[path]!.length}</d:getcontentlength>',
            )
            ..write(
              '</d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat>',
            )
            ..write('</d:response>');
        }
      }
    }
    body.write('</d:multistatus>');
    request.response
      ..statusCode = 207
      ..headers.contentType = ContentType(
        'application',
        'xml',
        charset: 'utf-8',
      )
      ..write(body.toString());
    await request.response.close();
  }

  bool _isDirectChild(String path, String dir) {
    final normalized = dir.endsWith('/') ? dir : '$dir/';
    return path.startsWith(normalized) &&
        path.substring(normalized.length).split('/').length == 1;
  }
}
