final class BackupStatus {
  const BackupStatus({
    this.items = const [],
    this.lastBackedUpAt,
    this.isSending = false,
    this.connectionError,
    this.needsCode = false,
  });

  final List<BackupItemStatus> items;
  final DateTime? lastBackedUpAt;
  final bool isSending;
  final String? connectionError;
  final bool needsCode;
}

final class BackupItemStatus {
  const BackupItemStatus({
    required this.label,
    this.errorCode,
    this.errorMessage,
  });

  final String label;
  final String? errorCode;
  final String? errorMessage;

  bool get hasError => errorCode != null || errorMessage != null;
}
