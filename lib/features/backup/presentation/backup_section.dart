import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/logging/app_logger.dart';
import '../application/backup_restore_controller.dart';
import '../application/backup_service.dart';
import '../application/restore_service.dart';
import '../data/webdav_client.dart';
import '../domain/backup_error_code.dart';
import '../domain/backup_models.dart';
import '../domain/webdav_config.dart';
import 'backup_error_text.dart';

/// 设置页「备份与恢复」分区（cloud-sync S-SYNC-01/02/03）。
class BackupSection extends ConsumerStatefulWidget {
  const BackupSection({super.key});

  @override
  ConsumerState<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends ConsumerState<BackupSection> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(backupRestoreControllerProvider.notifier).loadConfig(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(backupRestoreControllerProvider);
    final enabled = state.isConfigured && !state.busy;
    return _Section(
      title: l10n.settingsBackup,
      children: [
        if (!state.isConfigured)
          _Row(
            title: l10n.backupNotConfigured,
            trailing: TextButton(
              onPressed: () => unawaited(_editConfig()),
              child: Text(l10n.backupConfigure),
            ),
          )
        else ...[
          _Row(
            title: l10n.backupWebdavAddress,
            subtitle: state.config!.baseUrl,
            trailing: TextButton(
              onPressed: () => unawaited(_editConfig()),
              child: Text(l10n.backupConfigure),
            ),
          ),
          _Row(
            title: l10n.backupLastTimeLabel,
            subtitle: _formatLastBackup(context, state.lastBackupAt),
          ),
        ],
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: enabled ? () => unawaited(_startBackup()) : null,
                  child: Text(l10n.backupNow),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextButton(
                  onPressed: enabled ? () => unawaited(_startRestore()) : null,
                  child: Text(l10n.backupRestore),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatLastBackup(BuildContext context, int? millis) {
    final l10n = AppLocalizations.of(context);
    if (millis == null) {
      return l10n.backupNever;
    }
    final time = DateTime.fromMillisecondsSinceEpoch(millis);
    return l10n.backupLastTime(DateFormat('yyyy-MM-dd HH:mm').format(time));
  }

  Future<void> _editConfig() async {
    final current = ref.read(backupRestoreControllerProvider).config;
    final saved = await showFloatingDialog<WebdavConfig>(
      context: context,
      child: _ConfigDialog(initial: current),
    );
    if (saved == null || !mounted) {
      return;
    }
    await ref.read(backupRestoreControllerProvider.notifier).saveConfig(saved);
  }

  Future<void> _startBackup() async {
    final controller = ref.read(backupRestoreControllerProvider.notifier);
    final result = await showFloatingDialog<BackupOpResult<String>>(
      context: context,
      child: _ProgressDialog<String>(
        title: AppLocalizations.of(context).backupNow,
        isRestore: false,
        run: controller.startBackup,
      ),
    );
    if (result == null || !mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    if (result.isSuccess) {
      _showBanner(context, l10n.backupSuccess, BannerLevel.success);
    } else {
      _showBanner(
        context,
        _failureText(l10n, result.failure),
        BannerLevel.error,
      );
    }
  }

  Future<void> _startRestore() async {
    final l10n = AppLocalizations.of(context);
    final entry = await showFloatingDialog<BackupListingEntry>(
      context: context,
      child: const _BackupListDialog(),
    );
    if (entry == null || !mounted) {
      return;
    }
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialogContext) => AlertDialog(
          title: l10n.backupRestoreConfirmTitle,
          destructive: true,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.backupRestoreConfirmAction),
            ),
          ],
          child: Text(l10n.backupRestoreConfirmBody),
        ),
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final controller = ref.read(backupRestoreControllerProvider.notifier);
    var result = await _runRestore(controller, entry);
    if (result == null || !mounted) {
      return;
    }

    // 本地原图损坏导致自动备份失败：询问是否跳过自动备份继续恢复。
    if (result.isFailure &&
        result.failure!.code == BackupErrorCode.sourceFileCorrupted) {
      final skipConfirmed = await showFloatingDialog<bool>(
        context: context,
        child: Builder(
          builder: (dialogContext) => AlertDialog(
            title: l10n.backupRestoreCorruptedTitle,
            destructive: true,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.commonCancel),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.backupRestoreCorruptedAction),
              ),
            ],
            child: Text(l10n.backupRestoreCorruptedBody),
          ),
        ),
      );
      if (skipConfirmed != true || !mounted) {
        return;
      }
      result = await _runRestore(
        controller,
        entry,
        allowSkipAutoBackupOnCorruption: true,
      );
      if (result == null || !mounted) {
        return;
      }
    }

    if (result.isSuccess) {
      final skipped = result.value == RestoreOutcome.autoBackupSkipped;
      _showBanner(
        context,
        skipped
            ? l10n.backupRestoreSuccessSkipped
            : l10n.backupRestoreSuccess,
        BannerLevel.success,
      );
    } else {
      _showBanner(
        context,
        _failureText(l10n, result.failure),
        BannerLevel.error,
      );
    }
  }

  Future<BackupOpResult<RestoreOutcome>?> _runRestore(
    BackupRestoreController controller,
    BackupListingEntry entry, {
    bool allowSkipAutoBackupOnCorruption = false,
  }) {
    return showFloatingDialog<BackupOpResult<RestoreOutcome>>(
      context: context,
      child: _ProgressDialog<RestoreOutcome>(
        title: AppLocalizations.of(context).backupRestore,
        isRestore: true,
        run: () => controller.startRestore(
          entry,
          allowSkipAutoBackupOnCorruption: allowSkipAutoBackupOnCorruption,
        ),
      ),
    );
  }

  String _failureText(AppLocalizations l10n, BackupFailure? failure) {
    if (failure == null) {
      return l10n.backupErrUnknown;
    }
    if (failure.code == BackupErrorCode.unknown) {
      return failure.message;
    }
    return backupErrorText(l10n, failure.code);
  }

  void _showBanner(BuildContext context, String message, BannerLevel level) {
    BannerHost.maybeOf(context)?.show(message, level: level);
  }
}

/// 进度对话框：展示阶段与进度，支持取消（恢复进入自动备份后不可取消）。
class _ProgressDialog<T> extends ConsumerStatefulWidget {
  const _ProgressDialog({
    required this.title,
    required this.isRestore,
    required this.run,
  });

  final String title;
  final bool isRestore;
  final Future<BackupOpResult<T>> Function() run;

  @override
  ConsumerState<_ProgressDialog<T>> createState() => _ProgressDialogState<T>();
}

class _ProgressDialogState<T> extends ConsumerState<_ProgressDialog<T>> {
  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    final result = await widget.run();
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(backupRestoreControllerProvider);
    final label = widget.isRestore
        ? _restoreStageLabel(l10n, state.restoreStage)
        : _backupStageLabel(l10n, state.backupStage);
    final canCancel = widget.isRestore
        ? state.restoreStage == RestoreStage.downloading ||
              state.restoreStage == RestoreStage.validating
        : state.phase == BackupPhase.backingUp;
    final progress = state.total > 0 ? state.processed / state.total : null;

    return AlertDialog(
      title: widget.title,
      actions: [
        TextButton(
          onPressed: canCancel
              ? () =>
                    ref.read(backupRestoreControllerProvider.notifier).cancel()
              : null,
          child: Text(l10n.commonCancel),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null) Text(label),
          const SizedBox(height: 12),
          LinearProgressIndicator(value: progress),
        ],
      ),
    );
  }
}

String? _backupStageLabel(AppLocalizations l10n, BackupStage? stage) {
  return switch (stage) {
    BackupStage.packaging => l10n.backupPackaging,
    BackupStage.uploading => l10n.backupUploading,
    null => null,
  };
}

String? _restoreStageLabel(AppLocalizations l10n, RestoreStage? stage) {
  return switch (stage) {
    RestoreStage.downloading => l10n.backupRestoreDownloading,
    RestoreStage.validating => l10n.backupRestoreValidating,
    RestoreStage.backingUp => l10n.backupRestoreBackingUp,
    RestoreStage.restoring => l10n.backupRestoreRestoring,
    null => null,
  };
}

/// 配置表单对话框（FR-SYNC-01）：地址 / 用户名 / 密码（遮蔽）/ 备份目录。
class _ConfigDialog extends StatefulWidget {
  const _ConfigDialog({required this.initial});

  final WebdavConfig? initial;

  @override
  State<_ConfigDialog> createState() => _ConfigDialogState();
}

class _ConfigDialogState extends State<_ConfigDialog> {
  late final TextEditingController _address;
  late final TextEditingController _username;
  late final TextEditingController _password;
  late final TextEditingController _backupDir;

  bool _testing = false;
  bool? _testOk;
  String? _testMessage;

  @override
  void initState() {
    super.initState();
    _address = TextEditingController(text: widget.initial?.baseUrl ?? '');
    _username = TextEditingController(text: widget.initial?.username ?? '');
    _password = TextEditingController();
    _backupDir = TextEditingController(text: widget.initial?.backupDir ?? '');
  }

  @override
  void dispose() {
    _address.dispose();
    _username.dispose();
    _password.dispose();
    _backupDir.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: l10n.backupConfigure,
      hasFields: true,
      actions: [
        TextButton(
          onPressed: _testing ? null : () => unawaited(_test()),
          child: Text(l10n.backupTestConnection),
        ),
        TextButton(
          onPressed: _testing ? null : _save,
          child: Text(l10n.backupSave),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _address,
            decoration: InputDecoration(hintText: l10n.backupWebdavAddressHint),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _username,
            decoration: InputDecoration(hintText: l10n.backupUsername),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: InputDecoration(hintText: l10n.backupPassword),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _backupDir,
            decoration: InputDecoration(hintText: l10n.backupBackupDirHint),
          ),
          if (_testMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _testMessage!,
              style: TextStyle(
                color: _testOk == true ? scheme.primary : scheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }

  WebdavConfig _formConfig() {
    final password = _password.text.isEmpty
        ? (widget.initial?.password ?? '')
        : _password.text;
    return WebdavConfig(
      baseUrl: _address.text.trim(),
      username: _username.text.trim(),
      password: password,
      backupDir: _backupDir.text.trim(),
    );
  }

  void _save() {
    final l10n = AppLocalizations.of(context);
    final config = _formConfig();
    if (!_validUrl(config.baseUrl)) {
      setState(() {
        _testOk = false;
        _testMessage = l10n.backupErrInvalidAddress;
      });
      return;
    }
    if (config.username.isEmpty || config.backupDir.isEmpty) {
      setState(() {
        _testOk = false;
        _testMessage = l10n.backupErrInvalidConfig;
      });
      return;
    }
    Navigator.of(context).pop(config);
  }

  Future<void> _test() async {
    final l10n = AppLocalizations.of(context);
    final config = _formConfig();
    if (!_validUrl(config.baseUrl)) {
      setState(() {
        _testOk = false;
        _testMessage = l10n.backupErrInvalidAddress;
      });
      return;
    }
    setState(() {
      _testing = true;
      _testMessage = null;
    });
    try {
      final client = WebdavClient(config);
      await client.testConnection();
      if (!mounted) {
        return;
      }
      setState(() {
        _testing = false;
        _testOk = true;
        _testMessage = l10n.backupTestSuccess;
      });
    } on BackupException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _testing = false;
        _testOk = false;
        _testMessage = backupErrorText(l10n, error.code);
      });
    } catch (error) {
      AppLogger.error('连接测试失败', error);
      if (!mounted) {
        return;
      }
      setState(() {
        _testing = false;
        _testOk = false;
        _testMessage = l10n.backupTestFailed;
      });
    }
  }

  bool _validUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
  }
}

/// 备份文件列表对话框（FR-SYNC-04）。
class _BackupListDialog extends ConsumerStatefulWidget {
  const _BackupListDialog();

  @override
  ConsumerState<_BackupListDialog> createState() => _BackupListDialogState();
}

class _BackupListDialogState extends ConsumerState<_BackupListDialog> {
  @override
  void initState() {
    super.initState();
    unawaited(ref.read(backupRestoreControllerProvider.notifier).loadBackups());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(backupRestoreControllerProvider);
    return AlertDialog(
      title: l10n.backupRestoreTitle,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
      ],
      child: SizedBox(
        width: 320,
        child: switch (state.phase) {
          BackupPhase.listing => const Center(child: ActivityIndicator()),
          _ when state.backups.isEmpty => Text(l10n.backupRestoreEmpty),
          _ => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final entry in state.backups)
                BackupFileTile(
                  entry: entry,
                  onTap: () => Navigator.of(context).pop(entry),
                ),
            ],
          ),
        },
      ),
    );
  }
}

/// 恢复列表中的单个备份文件（D-BL-03：紧凑字号与 44 dp 点击目标）。
class BackupFileTile extends StatelessWidget {
  const BackupFileTile({super.key, required this.entry, required this.onTap});

  final BackupListingEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle =
        '${DateFormat('yyyy-MM-dd HH:mm').format(entry.modified)}'
        ' · ${_formatBytes(entry.size)}';
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Card(
        onPressed: onTap,
        padding: EdgeInsets.zero,
        child: ListRow(
          title: Text(entry.name, style: AppTextStyle.footnote.of(context)),
          subtitle: Text(subtitle, style: AppTextStyle.caption2.of(context)),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          minVerticalPadding: 0,
          minHeight: 44,
        ),
      ),
    );
  }
}

String _formatBytes(int bytes) {
  if (bytes < 1024) {
    return '$bytes B';
  }
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

/// 复刻 `_SettingsSection` 视觉（本文件自包含，避免跨文件依赖私有类）。
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title,
              style: AppTextStyle.subheadline
                  .of(context, emphasized: true)
                  .copyWith(color: Theme.of(context).colorScheme.primary),
            ),
          ),
          Card(
            inert: true,
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.title, this.subtitle, this.trailing});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListRow(
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: trailing,
    );
  }
}
