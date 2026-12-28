import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/webdav_config.dart';

/// 系统安全存储的抽象，供测试用内存实现替换。
abstract class SecureCredentialStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}

/// 基于 [FlutterSecureStorage] 的实现（Windows DPAPI / Android Keystore /
/// macOS Keychain / Linux libsecret）。
class FlutterSecureCredentialStore implements SecureCredentialStore {
  FlutterSecureCredentialStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// WebDAV 配置与备份目录 / 上次备份时间的持久化（cloud-sync D-SYNC-06 / D-SYNC-07）。
///
/// 凭据本体（地址 + 用户名 + 密码 / 令牌）存入系统安全存储的单一 JSON 键；
/// 非秘密的备份目录路径与上次备份时间存 `shared_preferences`，均属本地配置、
/// 不进入备份。
class BackupConfigStore {
  BackupConfigStore({
    required this.credentials,
    required this.preferences,
  });

  final SecureCredentialStore credentials;
  final SharedPreferences preferences;

  static const String _credentialKey = 'backup.credentials';
  static const String _backupDirKey = 'backup.dir';
  static const String _lastBackupAtKey = 'backup.last_backup_at';

  /// 读取完整配置；凭据缺失时返回 null（备份目录单独保留，便于再次配置回填）。
  Future<WebdavConfig?> loadConfig() async {
    final raw = await credentials.read(_credentialKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    if (decoded is! Map<String, Object?>) {
      return null;
    }
    final baseUrl = decoded['baseUrl'];
    final username = decoded['username'];
    final password = decoded['password'];
    if (baseUrl is! String || username is! String || password is! String) {
      return null;
    }
    return WebdavConfig(
      baseUrl: baseUrl,
      username: username,
      password: password,
      backupDir: preferences.getString(_backupDirKey) ?? '',
    );
  }

  /// 保存完整配置：凭据入安全存储，备份目录入偏好。
  Future<void> saveConfig(WebdavConfig config) async {
    await credentials.write(
      _credentialKey,
      jsonEncode({
        'baseUrl': config.baseUrl,
        'username': config.username,
        'password': config.password,
      }),
    );
    await preferences.setString(_backupDirKey, config.backupDir);
  }

  /// 读取上次成功备份时间（UTC epoch millis）；从未备份返回 null。
  int? loadLastBackupAt() => preferences.getInt(_lastBackupAtKey);

  /// 记录上次成功备份时间。
  Future<void> saveLastBackupAt(int millis) async {
    await preferences.setInt(_lastBackupAtKey, millis);
  }

  /// 清除凭据与备份目录（保留上次备份时间）。
  Future<void> clearConfig() async {
    await credentials.delete(_credentialKey);
    await preferences.remove(_backupDirKey);
  }
}
