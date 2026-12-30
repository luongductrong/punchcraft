import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../../core/logging/app_log.dart';
import '../../../shared/l10n/app_strings.dart';
import '../domain/backup_status.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({
    super.key,
    required this.status,
    required this.onBackup,
    required this.onReconnect,
  });

  final ValueListenable<BackupStatus> status;
  final Future<void> Function() onBackup;
  final VoidCallback onReconnect;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _backupActionPending = false;
  String? _backupActionError;

  Future<void> _backup() async {
    if (_backupActionPending) return;
    setState(() {
      _backupActionPending = true;
      _backupActionError = null;
    });
    try {
      await widget.onBackup();
    } catch (error, stackTrace) {
      logError('backup.manual', error: error, stackTrace: stackTrace);
      if (mounted) setState(() => _backupActionError = error.toString());
    } finally {
      if (mounted) setState(() => _backupActionPending = false);
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<BackupStatus>(
    valueListenable: widget.status,
    builder: (context, status, child) => Scaffold(
      appBar: AppBar(title: const Text(AppStrings.backup)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (status.connectionError != null || status.needsCode) ...[
            _ConnectionErrorCard(
              error: status.connectionError ?? AppStrings.reenterBackupCode,
              onReconnect: status.needsCode ? widget.onReconnect : null,
            ),
            const SizedBox(height: 12),
          ],
          if (_backupActionError case final error?) ...[
            _ErrorCard(message: error),
            const SizedBox(height: 12),
          ],
          _BackupAcknowledgementCard(lastBackedUpAt: status.lastBackedUpAt),
          const SizedBox(height: 18),
          Text(
            AppStrings.backupData,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (status.items.isEmpty)
            const _EmptyBackupItems()
          else
            for (var index = 0; index < status.items.length; index++) ...[
              if (index > 0) const SizedBox(height: 8),
              _BackupItemCard(item: status.items[index]),
            ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: FilledButton.icon(
            onPressed:
                _backupActionPending ||
                    status.isSending ||
                    status.needsCode ||
                    !status.items.any((item) => !item.hasError)
                ? null
                : _backup,
            icon: _backupActionPending || status.isSending
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_upload_outlined),
            label: Text(
              _backupActionPending || status.isSending
                  ? AppStrings.backingUp
                  : AppStrings.backUpNow,
            ),
          ),
        ),
      ),
    ),
  );
}

class _BackupAcknowledgementCard extends StatelessWidget {
  const _BackupAcknowledgementCard({required this.lastBackedUpAt});

  final DateTime? lastBackedUpAt;

  @override
  Widget build(BuildContext context) {
    final lastBackedUpAt = this.lastBackedUpAt;
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);
    final localDateTime = lastBackedUpAt?.toLocal();
    final description = switch (localDateTime) {
      null => AppStrings.noConfirmedBackup,
      final dateTime =>
        '${localizations.formatCompactDate(dateTime)}, '
            '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(dateTime))}',
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.cloud_done_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.lastBackup,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(description),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackupItemCard extends StatelessWidget {
  const _BackupItemCard({required this.item});

  final BackupItemStatus item;

  @override
  Widget build(BuildContext context) {
    final hasError = item.hasError;
    final theme = Theme.of(context);
    final details = <String>[];
    if (item.errorMessage case final message? when message.trim().isNotEmpty) {
      details.add(message.trim());
    }
    if (item.errorCode case final code? when code.trim().isNotEmpty) {
      details.add(AppStrings.backupErrorCode(code.trim()));
    }

    return Card(
      child: ListTile(
        leading: Icon(
          hasError ? Icons.error_outline : Icons.schedule_outlined,
          color: hasError ? theme.colorScheme.error : null,
        ),
        title: Text(item.label),
        subtitle: Text(
          hasError
              ? (details.isEmpty
                    ? AppStrings.backupItemFailed
                    : details.join('\n'))
              : AppStrings.backupItemPending,
        ),
        isThreeLine: details.length > 1,
      ),
    );
  }
}

class _ConnectionErrorCard extends StatelessWidget {
  const _ConnectionErrorCard({required this.error, this.onReconnect});

  final String error;
  final VoidCallback? onReconnect;

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.errorContainer,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            onReconnect == null
                ? AppStrings.connectionError
                : AppStrings.backupCodeNeedsReview,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 6),
          Text(error),
          if (onReconnect != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: OutlinedButton.icon(
                onPressed: onReconnect,
                icon: const Icon(Icons.refresh),
                label: const Text(AppStrings.checkBackupCode),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.errorContainer,
    child: Padding(padding: const EdgeInsets.all(16), child: Text(message)),
  );
}

class _EmptyBackupItems extends StatelessWidget {
  const _EmptyBackupItems();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Icon(Icons.cloud_done_outlined, size: 32),
          const SizedBox(height: 8),
          Text(
            AppStrings.noPendingBackupItems,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    ),
  );
}
