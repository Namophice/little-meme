import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../app/widgets/app_glyphs.dart';
import '../../../core/logging/app_logger.dart';
import '../../common/widgets/banner_feedback.dart';
import '../../common/widgets/progress_dialog_guard.dart';
import '../../library/application/library_grid.dart';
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // I49 / D-I49-03：明示备份范围已收窄为「仅收藏」。
              Text(
                l10n.backupScopeHint,
                key: const ValueKey('backup_scope_hint'),
                style: AppTextStyle.caption2.of(context),
              ),
              const SizedBox(height: 8),
              Row(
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
    // 结果原地由进度弹框展示，关闭后不再发底层 Toast（D-PDG-03）。
    await showLockedProgressDialog<BackupOpResult<String>>(
      context: context,
      lockKey: 'backup',
      child: _ProgressDialog<String>(
        title: AppLocalizations.of(context).backupNow,
        isRestore: false,
        run: controller.startBackup,
      ),
    );
  }

  Future<void> _startRestore() async {
    final l10n = AppLocalizations.of(context);
    final entry = await showLockedProgressDialog<BackupListingEntry>(
      context: context,
      lockKey: 'backupList',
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
    final result = await _runRestore(controller, entry);
    if (result != null && result.isSuccess && mounted) {
      ref.invalidate(libraryResultCountProvider);
    }
  }

  Future<BackupOpResult<RestoreOutcome>?> _runRestore(
    BackupRestoreController controller,
    BackupListingEntry entry,
  ) {
    return showLockedProgressDialog<BackupOpResult<RestoreOutcome>>(
      context: context,
      lockKey: 'restore',
      child: _ProgressDialog<RestoreOutcome>(
        title: AppLocalizations.of(context).backupRestore,
        isRestore: true,
        run: () => controller.startRestore(entry),
        runSkipAutoBackup: () => controller.startRestore(
          entry,
          allowSkipAutoBackupOnCorruption: true,
        ),
      ),
    );
  }
}

/// 把备份 / 恢复分类错误码映射为本地化文案；`unknown` 时用原始 message。
String _failureText(AppLocalizations l10n, BackupFailure? failure) {
  if (failure == null) {
    return l10n.backupErrUnknown;
  }
  if (failure.code == BackupErrorCode.unknown) {
    return failure.message;
  }
  return backupErrorText(l10n, failure.code);
}

/// 进度对话框：展示阶段与进度，支持取消（恢复进入自动备份 / 写入后不可取消）；
/// 完成后原地转入结果态，不再自动关闭（D-PDG-03）。
class _ProgressDialog<T> extends ConsumerStatefulWidget {
  const _ProgressDialog({
    required this.title,
    required this.isRestore,
    required this.run,
    this.runSkipAutoBackup,
  });

  final String title;
  final bool isRestore;
  final Future<BackupOpResult<T>> Function() run;

  /// 恢复遇到损坏源时的「跳过自动备份继续恢复」重跑入口（仅恢复提供）。
  final Future<BackupOpResult<T>> Function()? runSkipAutoBackup;

  @override
  ConsumerState<_ProgressDialog<T>> createState() => _ProgressDialogState<T>();
}

class _ProgressDialogState<T> extends ConsumerState<_ProgressDialog<T>> {
  BackupOpResult<T>? _result;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    unawaited(_runInitial());
  }

  Future<void> _runInitial() async {
    final result = await widget.run();
    if (!mounted) {
      return;
    }
    setState(() => _result = result);
  }

  Future<void> _runSkipAutoBackup() async {
    setState(() {
      _result = null;
      _cancelling = false;
    });
    final result = await widget.runSkipAutoBackup!();
    if (!mounted) {
      return;
    }
    setState(() => _result = result);
  }

  Future<void> _confirmCancel() async {
    final l10n = AppLocalizations.of(context);
    final isRestore = widget.isRestore;
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: AlertDialog(
        title: isRestore
            ? l10n.restoreCancelConfirmTitle
            : l10n.backupCancelConfirmTitle,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              isRestore
                  ? l10n.restoreCancelConfirmContinue
                  : l10n.backupCancelConfirmContinue,
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              isRestore
                  ? l10n.restoreCancelConfirmAction
                  : l10n.backupCancelConfirmAction,
            ),
          ),
        ],
        child: Text(
          isRestore ? l10n.restoreCancelConfirmBody : l10n.backupCancelConfirmBody,
        ),
      ),
    );
    if (confirmed == true && mounted) {
      setState(() => _cancelling = true);
      ref.read(backupRestoreControllerProvider.notifier).cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final result = _result;
    if (result != null) {
      return _buildResult(context, l10n, result);
    }
    return _buildProgress(context, l10n);
  }

  Widget _buildProgress(BuildContext context, AppLocalizations l10n) {
    final state = ref.watch(backupRestoreControllerProvider);
    final isRestore = widget.isRestore;
    final label = isRestore
        ? _restoreStageLabel(l10n, state.restoreStage)
        : _backupStageLabel(l10n, state.backupStage);
    final canCancel = isRestore
        ? state.restoreStage == RestoreStage.downloading ||
              state.restoreStage == RestoreStage.validating
        : state.phase == BackupPhase.backingUp;
    final progress = state.total > 0 ? state.processed / state.total : null;

    return AlertDialog(
      title: widget.title,
      actions: [
        SafeEnabledButton(
          enabled: canCancel && !_cancelling,
          onPressed: () => _confirmCancel(),
          label: l10n.commonCancel,
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null) Text(label),
          if (isRestore && !canCancel) ...[
            const SizedBox(height: 8),
            Text(
              l10n.restoreCannotCancelHint,
              style: AppTextStyle.footnote.of(context),
            ),
          ],
          const SizedBox(height: 12),
          LinearProgressIndicator(value: progress),
          const SizedBox(height: 8),
          Text(
            l10n.progressLockedHint,
            style: AppTextStyle.footnote.of(context),
          ),
        ],
      ),
    );
  }

  Widget _buildResult(
    BuildContext context,
    AppLocalizations l10n,
    BackupOpResult<T> result,
  ) {
    // 恢复坏源跳过自动备份衔接（Issue #30）：原地两按钮，不叠弹窗。
    if (result.isFailure &&
        result.failure!.code == BackupErrorCode.sourceFileCorrupted &&
        widget.runSkipAutoBackup != null) {
      return AlertDialog(
        title: l10n.backupRestoreCorruptedTitle,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonClose),
          ),
          FilledButton(
            onPressed: () => _runSkipAutoBackup(),
            child: Text(l10n.backupRestoreCorruptedAction),
          ),
        ],
        child: Text(l10n.backupRestoreCorruptedBody),
      );
    }

    final text = _resultText(l10n, result);
    return AlertDialog(
      title: widget.title,
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(result),
          child: Text(l10n.commonClose),
        ),
      ],
      child: Text(text),
    );
  }

  String _resultText(AppLocalizations l10n, BackupOpResult<T> result) {
    if (result.isSuccess) {
      if (widget.isRestore) {
        return result.value == RestoreOutcome.autoBackupSkipped
            ? l10n.backupRestoreSuccessSkipped
            : l10n.backupRestoreSuccess;
      }
      return l10n.backupSuccess;
    }
    if (result.failure!.code == BackupErrorCode.cancelled) {
      return widget.isRestore ? l10n.restoreCanceled : l10n.backupCanceled;
    }
    return _failureText(l10n, result.failure);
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
///
/// 连接测试进行中与测完出结果后锁定弹窗（仅按钮可关），未测试时保持普通弹窗可
/// 自由关闭（D-PDG-01 / D-PDG-03）。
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
  bool _hasTested = false;
  bool? _testOk;
  String? _testMessage;

  bool get _locked => _testing || _hasTested;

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
    return DialogCloseGuard(
      locked: _locked,
      lockKey: 'webdavTest',
      child: AlertDialog(
        title: l10n.backupConfigure,
        hasFields: true,
        actions: [
          SafeEnabledButton(
            enabled: !_testing,
            onPressed: () => Navigator.of(context).pop(),
            label: l10n.commonCancel,
          ),
          SafeEnabledButton(
            enabled: !_testing,
            onPressed: _save,
            label: l10n.backupSave,
            primary: true,
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _address,
              enabled: !_testing,
              decoration: InputDecoration(
                hintText: l10n.backupWebdavAddressHint,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _username,
              enabled: !_testing,
              decoration: InputDecoration(hintText: l10n.backupUsername),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              enabled: !_testing,
              obscureText: true,
              decoration: InputDecoration(hintText: l10n.backupPassword),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _backupDir,
              enabled: !_testing,
              decoration: InputDecoration(hintText: l10n.backupBackupDirHint),
            ),
            const SizedBox(height: 16),
            if (_testing)
              Row(
                children: [
                  const ActivityIndicator(),
                  const SizedBox(width: 12),
                  Text(l10n.backupTesting),
                ],
              )
            else ...[
              SafeEnabledButton(
                enabled: true,
                onPressed: () => unawaited(_test()),
                label: l10n.backupTestConnection,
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
          ],
        ),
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
        _hasTested = true;
        _testOk = true;
        _testMessage = l10n.backupTestSuccess;
      });
    } on BackupException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _testing = false;
        _hasTested = true;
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
        _hasTested = true;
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

/// 备份文件列表对话框（FR-SYNC-04）：加载中锁定，加载完成仍仅限按钮关闭。
class _BackupListDialog extends ConsumerStatefulWidget {
  const _BackupListDialog();

  @override
  ConsumerState<_BackupListDialog> createState() => _BackupListDialogState();
}

class _BackupListDialogState extends ConsumerState<_BackupListDialog> {
  BackupOpResult<List<BackupListingEntry>>? _listResult;
  String? _deletingName;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        unawaited(_loadInitial());
      }
    });
  }

  Future<void> _loadInitial() async {
    final result = await ref
        .read(backupRestoreControllerProvider.notifier)
        .loadBackups();
    if (!mounted) {
      return;
    }
    setState(() => _listResult = result);
  }

  Future<void> _reload() async {
    setState(() => _listResult = null);
    final result = await ref
        .read(backupRestoreControllerProvider.notifier)
        .loadBackups();
    if (!mounted) {
      return;
    }
    setState(() => _listResult = result);
  }

  /// 二次确认后删除远端备份文件（D-V20-02 / FR-V20-03）。
  Future<void> _confirmDelete(BackupListingEntry entry) async {
    if (_deletingName != null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialogContext) => AlertDialog(
          title: l10n.backupDeleteConfirmTitle,
          destructive: true,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.backupDeleteConfirmAction),
            ),
          ],
          child: Text(l10n.backupDeleteConfirmBody(entry.name)),
        ),
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await _deleteEntry(entry);
  }

  Future<void> _deleteEntry(BackupListingEntry entry) async {
    setState(() => _deletingName = entry.name);
    final controller = ref.read(backupRestoreControllerProvider.notifier);
    final result = await controller.deleteBackup(entry);
    if (!mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    if (result.isSuccess) {
      setState(() => _deletingName = null);
      showAppBanner(context, l10n.backupDeleteSuccess, BannerLevel.success);
      // 必须等待 deleteBackup 完成且 phase 复位为 idle 后再重新列举远端列表。
      await _reload();
      return;
    }
    setState(() => _deletingName = null);
    showAppBanner(
      context,
      _failureText(l10n, result.failure),
      BannerLevel.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final result = _listResult;
    if (result == null) {
      return AlertDialog(
        title: l10n.backupRestoreTitle,
        child: SizedBox(
          width: 320,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ActivityIndicator(),
                const SizedBox(height: 12),
                Text(l10n.backupRestoreLoading),
              ],
            ),
          ),
        ),
      );
    }
    if (result.isFailure) {
      return AlertDialog(
        title: l10n.backupRestoreTitle,
        actions: [
          TextButton(
            onPressed: () => _reload(),
            child: Text(l10n.commonRetry),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonClose),
          ),
        ],
        child: SizedBox(
          width: 320,
          child: Text(_failureText(l10n, result.failure)),
        ),
      );
    }
    final entries = result.value!;
    final deletingName = _deletingName;
    return AlertDialog(
      title: l10n.backupRestoreTitle,
      actions: [
        SafeEnabledButton(
          enabled: deletingName == null,
          onPressed: () => Navigator.of(context).pop(),
          label: l10n.commonClose,
          primary: true,
        ),
      ],
      child: SizedBox(
        width: 320,
        child: entries.isEmpty
            ? Text(l10n.backupRestoreEmpty)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final entry in entries)
                    BackupFileTile(
                      entry: entry,
                      deleting: deletingName == entry.name,
                      onTap: deletingName == null
                          ? () => Navigator.of(context).pop(entry)
                          : null,
                      onDelete: deletingName == null
                          ? () => unawaited(_confirmDelete(entry))
                          : null,
                    ),
                ],
              ),
      ),
    );
  }
}

/// 恢复列表中的单个备份文件（D-BL-03：紧凑字号与 44 dp 点击目标；
/// V20 #45：行尾常显删除按钮与删除中忙碌态）。
class BackupFileTile extends StatelessWidget {
  const BackupFileTile({
    super.key,
    required this.entry,
    required this.onTap,
    this.onDelete,
    this.deleting = false,
  });

  final BackupListingEntry entry;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final bool deleting;

  @override
  Widget build(BuildContext context) {
    final subtitle =
        '${DateFormat('yyyy-MM-dd HH:mm').format(entry.modified)}'
        ' · ${_formatBytes(entry.size)}';
    final deleteTooltip =
        Localizations.of<AppLocalizations>(
          context,
          AppLocalizations,
        )?.backupDeleteTooltip ??
        '删除备份';
    final trailing = deleting
        ? const SizedBox.square(
            dimension: 44,
            child: Center(child: ActivityIndicator(size: 16)),
          )
        : onDelete != null
        ? Semantics(
            button: true,
            label: deleteTooltip,
            child: IconButton(
              onPressed: onDelete,
              tooltip: deleteTooltip,
              icon: GlyphIcon(
                appTrashGlyph,
                size: 20,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              style: const ButtonStyle(
                minimumSize: Size.square(44),
                fixedSize: Size.square(44),
                padding: EdgeInsets.all(12),
              ),
            ),
          )
        : null;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Card(
        onPressed: deleting ? null : onTap,
        padding: EdgeInsets.zero,
        child: ListRow(
          title: Text(entry.name, style: AppTextStyle.footnote.of(context)),
          subtitle: Text(subtitle, style: AppTextStyle.caption2.of(context)),
          trailing: trailing,
          padding: const EdgeInsets.only(left: 12, right: 4),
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
