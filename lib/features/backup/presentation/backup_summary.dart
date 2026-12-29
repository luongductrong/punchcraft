import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../domain/backup_status.dart';

class BackupSummary extends StatelessWidget {
  const BackupSummary({super.key, required this.status, required this.onOpen});

  final ValueListenable<BackupStatus> status;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<BackupStatus>(
    valueListenable: status,
    builder: (context, value, child) {
      final pendingCount = value.items.where((item) => !item.hasError).length;
      final errorCount = value.items.length - pendingCount;
      final lastBackedUpAt = value.lastBackedUpAt;

      final title = switch (true) {
        _ when value.isSending => 'Đang sao lưu...',
        _ when value.needsCode => 'Cần kiểm tra mã sao lưu',
        _ when pendingCount > 0 => 'Còn $pendingCount mục chờ sao lưu',
        _ when errorCount > 0 => 'Có $errorCount mục báo lỗi',
        _ when value.connectionError != null =>
          'Không kết nối được kho sao lưu',
        _ when lastBackedUpAt != null =>
          'Sao lưu lần cuối lúc ${_formatDateTime(context, lastBackedUpAt)}',
        _ => 'Chưa có bản sao lưu',
      };

      final details = <String>[];
      final connectionError = value.connectionError?.trim();
      if (connectionError != null && connectionError.isNotEmpty) {
        details.add(connectionError);
      }
      if (errorCount > 0 && pendingCount > 0) {
        details.add('$errorCount mục có lỗi khi sao lưu.');
      }
      return Card(
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onOpen,
          leading: Icon(
            value.connectionError != null || value.needsCode || errorCount > 0
                ? Icons.cloud_off_outlined
                : Icons.cloud_upload_outlined,
          ),
          title: Text(title),
          subtitle: details.isEmpty ? null : Text(details.join('\n')),
          trailing: const Icon(Icons.chevron_right),
        ),
      );
    },
  );
}

String _formatDateTime(BuildContext context, DateTime dateTime) {
  final localDateTime = dateTime.toLocal();
  final localizations = MaterialLocalizations.of(context);
  final date = localizations.formatCompactDate(localDateTime);
  final time = localizations.formatTimeOfDay(
    TimeOfDay.fromDateTime(localDateTime),
  );
  return '$date, $time';
}
