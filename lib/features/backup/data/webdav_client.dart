import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:xml/xml.dart';

import '../domain/backup_error_code.dart';
import '../domain/webdav_config.dart';

/// 备份目录中的一项备份文件。
class BackupListingEntry {
  const BackupListingEntry({
    required this.name,
    required this.size,
    required this.modified,
  });

  final String name;
  final int size;
  final DateTime modified;
}

/// 最小 WebDAV 客户端（cloud-sync S-SYNC-01 / R-SYNC-01）。
///
/// 基于 `dart:io` 的 [HttpClient] 实现，仅 Basic 认证；支持流式 PUT / GET、
/// 进度回调与取消；不记录密码 / 认证头 / 文件内容。
class WebdavClient {
  WebdavClient(this.config, {HttpClient? httpClient, Duration? timeout})
    : _http = httpClient ?? (HttpClient()..connectionTimeout = connectTimeout),
      timeout = timeout ?? defaultTimeout;

  /// 短操作（连接测试 / 列举 / 建目录）的请求总超时；测试可注入更短值。
  static const Duration defaultTimeout = Duration(minutes: 10);

  /// 上传 / 下载数据流的逐块空闲超时：慢网大文件不误杀，断网卡死可退出。
  static const Duration transferIdleTimeout = Duration(minutes: 5);

  /// TCP 连接建立超时（由 dart:io HttpClient 在连接阶段生效）。
  static const Duration connectTimeout = Duration(seconds: 60);

  final WebdavConfig config;
  final HttpClient _http;

  /// 连接与列举超时（测试可注入更短值）。
  final Duration timeout;

  /// 旧格式前缀，仅用于兼容识别既有备份文件。
  static const String backupFilePrefix = 'littlememe-backup-';
  static const String backupFileSuffix = '.zip';
  static const String restoreMarker = '-restore';
  static final RegExp _backupNamePattern = RegExp(
    '^(?:${RegExp.escape(backupFilePrefix)})?'
    r'(?<stamp>\d{8}-\d{6})'
    '(?:${RegExp.escape(restoreMarker)})?'
    r'(?:-\d+)?'
    '${RegExp.escape(backupFileSuffix)}',
  );

  static const String _propfindBody =
      '<?xml version="1.0" encoding="utf-8"?>'
      '<d:propfind xmlns:d="DAV:"><d:prop>'
      '<d:resourcetype/><d:getlastmodified/><d:getcontentlength/>'
      '</d:prop></d:propfind>';

  String get _authHeader {
    final token = base64Encode(
      utf8.encode('${config.username}:${config.password}'),
    );
    return 'Basic $token';
  }

  /// 归一化的基地址（保证以 `/` 结尾）。
  String get _base {
    final base = config.baseUrl.trim();
    return base.endsWith('/') ? base : '$base/';
  }

  /// 备份目录的完整 URL（按段编码）。
  Uri get _backupDirUri {
    var url = _base;
    for (final segment in config.backupDir.split('/')) {
      if (segment.isEmpty) {
        continue;
      }
      url = '$url${Uri.encodeComponent(segment)}/';
    }
    return Uri.parse(url);
  }

  Uri _fileUri(String name) =>
      Uri.parse('$_backupDirUri${Uri.encodeComponent(name)}');

  /// 连接测试：对基地址发起 `PROPFIND Depth: 0`，验证认证与可达。
  Future<void> testConnection() async {
    try {
      final request = await _http
          .openUrl('PROPFIND', Uri.parse(_base))
          .timeout(timeout);
      _applyAuthAndDepth(request, depth: '0');
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/xml; charset=utf-8',
      );
      request.add(utf8.encode(_propfindBody));
      final response = await request.close().timeout(timeout);
      await response.drain<void>().timeout(timeout);
      if (response.statusCode != 207 && response.statusCode != 200) {
        throw _statusException(response.statusCode);
      }
    } catch (error) {
      throw _mapNetworkError(error);
    }
  }

  /// 逐级 `MKCOL` 确保备份目录存在；已存在（405）视为成功。
  Future<void> ensureBackupDirectory() async {
    try {
      var url = _base;
      for (final segment in config.backupDir.split('/')) {
        if (segment.isEmpty) {
          continue;
        }
        url = '$url${Uri.encodeComponent(segment)}/';
        await _mkcol(Uri.parse(url));
      }
    } catch (error) {
      throw _mapNetworkError(error);
    }
  }

  Future<void> _mkcol(Uri uri) async {
    final request = await _http.openUrl('MKCOL', uri).timeout(timeout);
    _applyAuth(request);
    final response = await request.close().timeout(timeout);
    await response.drain<void>().timeout(timeout);
    final status = response.statusCode;
    // 201 Created / 405 Method Not Allowed（已存在）均视为成功。
    if (status == 201 || status == 200 || status == 405) {
      return;
    }
    throw _statusException(status);
  }

  /// 列举备份目录下的备份文件，按文件名中的备份时间倒序。
  Future<List<BackupListingEntry>> listBackups() async {
    try {
      final request = await _http
          .openUrl('PROPFIND', _backupDirUri)
          .timeout(timeout);
      _applyAuthAndDepth(request, depth: '1');
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/xml; charset=utf-8',
      );
      request.add(utf8.encode(_propfindBody));
      final response = await request.close().timeout(timeout);
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(timeout);
      if (response.statusCode != 207) {
        throw _statusException(response.statusCode);
      }

      final entries = <BackupListingEntry>[];
      final XmlDocument document;
      try {
        document = XmlDocument.parse(body);
      } on XmlException {
        throw const BackupException(BackupErrorCode.unknown, 'WebDAV 响应无法解析');
      }
      for (final element in document.descendants.whereType<XmlElement>()) {
        if (element.localName != 'response') {
          continue;
        }
        final href = _localText(element, 'href');
        if (href == null || !href.endsWith(backupFileSuffix)) {
          continue;
        }
        final name = _decodeHrefName(href);
        if (name == null || !_backupNamePattern.hasMatch(name)) {
          continue;
        }
        final size = int.tryParse(
          _localText(element, 'getcontentlength') ?? '',
        );
        final modified = _parseHttpDate(_localText(element, 'getlastmodified'));
        entries.add(
          BackupListingEntry(
            name: name,
            size: size ?? 0,
            modified: modified ?? DateTime.fromMillisecondsSinceEpoch(0),
          ),
        );
      }
      entries.sort((a, b) {
        final timestampOrder = _sortTimestamp(b).compareTo(_sortTimestamp(a));
        if (timestampOrder != 0) {
          return timestampOrder;
        }
        final modifiedOrder = b.modified.compareTo(a.modified);
        if (modifiedOrder != 0) {
          return modifiedOrder;
        }
        return a.name.compareTo(b.name);
      });
      return entries;
    } catch (error) {
      throw _mapNetworkError(error);
    }
  }

  DateTime _sortTimestamp(BackupListingEntry entry) =>
      _backupTimestamp(entry.name) ?? entry.modified;

  /// 从新旧文件名格式中解析备份时间；非法日期返回 null。
  DateTime? _backupTimestamp(String name) {
    final stamp = _backupNamePattern.firstMatch(name)?.namedGroup('stamp');
    if (stamp == null) {
      return null;
    }
    final year = int.parse(stamp.substring(0, 4));
    final month = int.parse(stamp.substring(4, 6));
    final day = int.parse(stamp.substring(6, 8));
    final hour = int.parse(stamp.substring(9, 11));
    final minute = int.parse(stamp.substring(11, 13));
    final second = int.parse(stamp.substring(13, 15));
    final parsed = DateTime(year, month, day, hour, minute, second);
    if (parsed.year != year ||
        parsed.month != month ||
        parsed.day != day ||
        parsed.hour != hour ||
        parsed.minute != minute ||
        parsed.second != second) {
      return null;
    }
    return parsed;
  }

  /// 流式上传 [file] 到备份目录下名为 [remoteName] 的对象。
  Future<void> upload(
    File file,
    String remoteName, {
    void Function(int sent, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    try {
      final total = await file.length();
      final request = await _http
          .openUrl('PUT', _fileUri(remoteName))
          .timeout(timeout);
      _applyAuth(request);
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/octet-stream',
      );
      request.contentLength = total;

      var sent = 0;
      await for (final chunk in file.openRead().timeout(transferIdleTimeout)) {
        if (isCancelled?.call() ?? false) {
          request.abort();
          throw const BackupException(BackupErrorCode.cancelled, '已取消');
        }
        request.add(chunk);
        sent += chunk.length;
        onProgress?.call(sent, total);
      }
      final response = await request.close().timeout(transferIdleTimeout);
      await response.drain<void>().timeout(transferIdleTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _statusException(response.statusCode);
      }
    } catch (error) {
      throw _mapNetworkError(error);
    }
  }

  /// 流式下载 [remoteName] 到 [target]。
  Future<void> download(
    String remoteName,
    File target, {
    void Function(int received, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    try {
      final request = await _http
          .openUrl('GET', _fileUri(remoteName))
          .timeout(timeout);
      _applyAuth(request);
      final response = await request.close().timeout(timeout);
      if (response.statusCode != 200) {
        await response.drain<void>().timeout(timeout);
        throw _statusException(response.statusCode);
      }
      final total = response.contentLength;
      final sink = target.openWrite();
      var received = 0;
      try {
        await for (final chunk in response.timeout(transferIdleTimeout)) {
          if (isCancelled?.call() ?? false) {
            throw const BackupException(BackupErrorCode.cancelled, '已取消');
          }
          sink.add(chunk);
          received += chunk.length;
          onProgress?.call(received, total);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
    } catch (error) {
      throw _mapNetworkError(error);
    }
  }

  /// 删除备份目录下名为 [remoteName] 的远端备份文件（FR-V20-03 / D-V20-02）。
  Future<void> delete(String remoteName) async {
    final trimmedName = remoteName.trim();
    if (trimmedName.isEmpty) {
      throw const BackupException(BackupErrorCode.notFound, '备份文件名不能为空');
    }
    try {
      final request = await _http
          .openUrl('DELETE', _fileUri(trimmedName))
          .timeout(timeout);
      _applyAuth(request);
      final response = await request.close().timeout(timeout);
      await response.drain<void>().timeout(timeout);
      final status = response.statusCode;
      // HTTP DELETE 2xx（200 / 202 / 204）视为删除成功。
      if (status < 200 || status >= 300) {
        throw _statusException(status);
      }
    } catch (error) {
      throw _mapNetworkError(error);
    }
  }

  void _applyAuth(HttpClientRequest request) {
    request.headers.set(HttpHeaders.authorizationHeader, _authHeader);
  }

  void _applyAuthAndDepth(HttpClientRequest request, {required String depth}) {
    _applyAuth(request);
    request.headers.set('Depth', depth);
  }

  BackupException _statusException(int status) {
    final code = switch (status) {
      401 || 403 => BackupErrorCode.authFailed,
      404 => BackupErrorCode.notFound,
      409 => BackupErrorCode.conflict,
      413 => BackupErrorCode.requestTooLarge,
      507 => BackupErrorCode.insufficientStorage,
      _ => BackupErrorCode.unknown,
    };
    return BackupException(code, 'WebDAV 请求失败（HTTP $status）');
  }

  /// 把底层网络 / 超时异常统一映射为 [BackupException]，供 UI 选择本地化文案。
  /// 已分类的 [BackupException] 原样保留；其余异常原样传播，由服务层兜底。
  BackupException _mapNetworkError(Object error) {
    if (error is BackupException) {
      return error;
    }
    if (error is TimeoutException) {
      return const BackupException(BackupErrorCode.timeout, '连接超时');
    }
    if (error is SocketException || error is HttpException) {
      return BackupException(BackupErrorCode.networkError, '网络错误：$error');
    }
    throw error;
  }

  /// 在 [element] 的子孙元素中按本地名查找首个匹配文本。
  String? _localText(XmlElement element, String localName) {
    for (final node in element.descendants.whereType<XmlElement>()) {
      if (node.localName == localName) {
        return node.innerText;
      }
    }
    return null;
  }

  /// 从 href 提取文件名（取最后一段并 URL 解码）。
  String? _decodeHrefName(String href) {
    final trimmed = href.trim();
    final parts = trimmed.split('/');
    if (parts.isEmpty) {
      return null;
    }
    final raw = parts.last;
    try {
      return Uri.decodeComponent(raw);
    } on FormatException {
      return raw;
    }
  }

  DateTime? _parseHttpDate(String? value) {
    if (value == null) {
      return null;
    }
    try {
      return HttpDate.parse(value);
    } on Exception {
      return null;
    }
  }
}
