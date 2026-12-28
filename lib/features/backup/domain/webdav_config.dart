/// WebDAV 连接配置（cloud-sync D-SYNC-01 / D-SYNC-06 / D-SYNC-07）。
///
/// 凭据本体（用户名 / 密码或令牌）由系统安全存储保存，不进入备份、不写日志；
/// 本值对象仅承载内存中的配置快照。
class WebdavConfig {
  const WebdavConfig({
    required this.baseUrl,
    required this.username,
    required this.password,
    required this.backupDir,
  });

  /// 服务基地址，如 `https://dav.example.com/remote.php/dav/files/user/`。
  final String baseUrl;

  final String username;

  /// 应用密码或令牌。
  final String password;

  /// WebDAV 上的备份子目录（相对基地址，如 `backups/little-meme`）。
  final String backupDir;

  bool get isComplete =>
      baseUrl.trim().isNotEmpty &&
      username.trim().isNotEmpty &&
      backupDir.trim().isNotEmpty;
}
