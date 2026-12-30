import '../../../core/logging/app_log.dart';
import '../../../shared/l10n/app_strings.dart';
import 'backup_api.dart';
import 'backup_store.dart';

final class BackupRepository {
  BackupRepository(this._store, Uri? server)
    : _serverUrl = server?.toString(),
      _api = server == null ? null : BackupApi(server);

  static final _codePattern = RegExp(r'^[A-Za-z0-9._~+/\-]+=*$');

  final BackupStore _store;
  final String? _serverUrl;
  final BackupApi? _api;
  BackupLink? _link;
  bool _rejectedCode = false;

  bool get isLinked => _link != null;

  bool get needsCode =>
      isLinked &&
      configurationError == null &&
      (_link?.code == null || _rejectedCode);

  bool get canPush => isLinked && configurationError == null && !needsCode;

  String? get configurationError {
    if (_api == null) return AppStrings.backupServerNotConfigured;
    final link = _link;
    if (link != null && link.serverUrl != _serverUrl) {
      return AppStrings.backupServerChanged;
    }
    return null;
  }

  Future<void> initialize() async {
    _link = await _store.loadLink();
  }

  Future<bool> connect(
    String code,
    Future<bool> Function() confirmRestore,
  ) async {
    final error = configurationError;
    if (error != null) throw BackupConnectionException(error);
    final trimmed = code.trim();
    if (!_codePattern.hasMatch(trimmed)) {
      throw const BackupConnectionException(AppStrings.invalidBackupCode);
    }

    final backup = await _api!.getBackup(trimmed);
    final link = _link;
    if (link != null && link.id != backup.id) {
      throw const BackupConnectionException(
        AppStrings.backupCodeForDifferentStore,
      );
    }

    final hasRemoteData = backup.config != null || backup.days.isNotEmpty;
    if (link == null &&
        hasRemoteData &&
        await _store.hasLocalData() &&
        !await confirmRestore()) {
      return false;
    }

    final newLink = BackupLink(backup.id, _serverUrl!, trimmed);
    if (link != null) {
      await _store.saveCode(trimmed);
    } else if (hasRemoteData) {
      await _store.restore(newLink, backup);
    } else {
      await _store.linkEmptyRemote(newLink);
    }
    _link = newLink;
    _rejectedCode = false;
    return true;
  }

  Future<List<BackupItem>> pending() => _store.pending();

  Future<DateTime?> lastBackedUpAt() => _store.lastBackedUpAt();

  Future<bool> pushNext() async {
    if (!canPush) return false;
    final code = _link!.code!;
    final next = (await _store.pending())
        .where((item) => item.errorCode == null)
        .firstOrNull;
    if (next == null) return false;

    final ({int revision, Map<String, Object?> payload})? request;
    try {
      request = await _store.loadPayload(next.key);
    } on BackupStoreException catch (error, stackTrace) {
      final kind = next.key == BackupStore.configKey ? 'config' : 'day';
      logError(
        'backup.prepare $kind revision=${next.revision} code=INVALID_LOCAL_DATA',
        error: error,
        stackTrace: stackTrace,
      );
      await _store.markError(
        next.key,
        next.revision,
        'INVALID_LOCAL_DATA',
        error.message,
      );
      return true;
    }
    if (request == null) return true;
    try {
      final receipt = next.key == BackupStore.configKey
          ? await _api!.putConfig(code, request.payload)
          : await _api!.putDay(code, next.key, request.payload);
      if (receipt.revision != request.revision) {
        throw const BackupConnectionException(
          AppStrings.unexpectedConfirmedBackupRevision,
        );
      }
      await _store.acknowledge(next.key, receipt);
    } on BackupApiException catch (error) {
      switch (error.kind) {
        case BackupApiErrorKind.authentication:
          _rejectedCode = true;
          rethrow;
        case BackupApiErrorKind.temporary:
          rethrow;
        case BackupApiErrorKind.data:
          await _store.markError(
            next.key,
            request.revision,
            error.code,
            error.message,
          );
      }
    }
    return true;
  }

  void close() => _api?.close();
}

final class BackupConnectionException implements Exception {
  const BackupConnectionException(this.message);

  final String message;

  @override
  String toString() => message;
}
