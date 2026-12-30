import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/logging/app_log.dart';
import '../../../shared/l10n/app_strings.dart';
import '../data/backup_api.dart';
import '../data/backup_repository.dart';
import '../data/backup_store.dart';
import '../domain/backup_status.dart';

final class BackupViewModel extends ValueNotifier<BackupStatus> {
  BackupViewModel(this._repository) : super(const BackupStatus());

  final BackupRepository _repository;
  Timer? _timer;
  Future<void>? _send;
  Future<bool>? _connection;
  bool _closing = false;
  bool _foreground = false;
  bool _changedDuringSend = false;
  int _refreshGeneration = 0;
  int _retrySeconds = 2;
  String? _connectionError;

  bool get isLinked => _repository.isLinked;

  Future<void> initialize() async {
    await _repository.initialize();
    await _refresh();
  }

  Future<bool> connect(String code, Future<bool> Function() confirmRestore) {
    if (_closing) return Future.value(false);
    return _connection ??= _connect(code, confirmRestore).whenComplete(() {
      _connection = null;
      _schedule(const Duration(milliseconds: 500));
    });
  }

  Future<bool> _connect(
    String code,
    Future<bool> Function() confirmRestore,
  ) async {
    _timer?.cancel();
    await _send;
    if (_closing) return false;
    final bool connected;
    try {
      connected = await _repository.connect(code, confirmRestore);
    } on BackupApiException {
      rethrow;
    } on BackupConnectionException catch (error, stackTrace) {
      logError('backup.connect ${error.message}', stackTrace: stackTrace);
      rethrow;
    } on BackupStoreException catch (error, stackTrace) {
      logError('backup.restore', error: error, stackTrace: stackTrace);
      rethrow;
    } catch (error, stackTrace) {
      logError('backup.connect', error: error, stackTrace: stackTrace);
      throw const BackupConnectionException(AppStrings.cannotSetUpBackup);
    }
    if (connected) {
      _connectionError = null;
      _retrySeconds = 2;
      await _refresh();
    }
    return connected;
  }

  void setForeground(bool foreground) {
    _foreground = foreground;
    if (foreground) {
      _schedule(const Duration(milliseconds: 500));
    } else {
      _timer?.cancel();
    }
  }

  void onLocalChange() {
    if (_closing) return;
    unawaited(_refresh());
    if (_send != null) {
      _changedDuringSend = true;
    } else {
      _schedule(const Duration(milliseconds: 500));
    }
  }

  void _schedule(Duration delay) {
    if (_closing ||
        !_foreground ||
        _connection != null ||
        !_repository.canPush ||
        (_timer?.isActive ?? false)) {
      return;
    }
    _timer = Timer(delay, () => unawaited(backupNow()));
  }

  Future<void> backupNow() {
    if (_closing ||
        !_foreground ||
        _connection != null ||
        !_repository.canPush) {
      return Future.value();
    }
    if (_send case final active?) return active;

    _timer?.cancel();
    _changedDuringSend = false;
    return _send = _push();
  }

  Future<void> _push() async {
    // Give backupNow a chance to assign _send before publishing its status.
    await Future<void>.value();
    bool shouldRetry = false;
    Duration? retryAfter;
    _connectionError = null;
    await _refresh();
    try {
      while (!_closing && _foreground && await _repository.pushNext()) {
        await _refresh();
      }
      _retrySeconds = 2;
    } on BackupApiException catch (error) {
      _connectionError = error.message;
      shouldRetry = error.kind == BackupApiErrorKind.temporary;
      retryAfter = error.retryAfter;
    } on BackupConnectionException catch (error, stackTrace) {
      logError('backup.push ${error.message}', stackTrace: stackTrace);
      _connectionError = error.message;
    } catch (error, stackTrace) {
      logError('backup.push', error: error, stackTrace: stackTrace);
      _connectionError = AppStrings.cannotFinishBackup;
    } finally {
      _send = null;
      await _refresh();
      if (shouldRetry) {
        _schedule(retryAfter ?? Duration(seconds: _retrySeconds));
        _retrySeconds = (_retrySeconds * 2).clamp(2, 60);
      } else if (_changedDuringSend) {
        _schedule(const Duration(milliseconds: 500));
      }
    }
  }

  Future<void> _refresh() async {
    if (_closing) return;
    final generation = ++_refreshGeneration;
    try {
      final pending = await _repository.pending();
      final lastBackedUpAt = await _repository.lastBackedUpAt();
      if (_closing || generation != _refreshGeneration) return;
      value = BackupStatus(
        items: List.unmodifiable([
          for (final item in pending)
            BackupItemStatus(
              label: _labelFor(item.key),
              errorCode: item.errorCode,
              errorMessage: item.errorMessage,
            ),
        ]),
        lastBackedUpAt: lastBackedUpAt,
        isSending: _send != null,
        needsCode: _repository.needsCode,
        connectionError: _repository.configurationError ?? _connectionError,
      );
    } catch (error, stackTrace) {
      logError('backup.refresh', error: error, stackTrace: stackTrace);
      if (_closing || generation != _refreshGeneration) return;
      value = BackupStatus(
        items: value.items,
        lastBackedUpAt: value.lastBackedUpAt,
        isSending: _send != null,
        needsCode: _repository.needsCode,
        connectionError: AppStrings.cannotReadBackupStatus,
      );
    }
  }

  String _labelFor(String key) {
    if (key == BackupStore.configKey) return AppStrings.backupSettings;
    final parts = key.split('-');
    return parts.length == 3 ? '${parts[2]}/${parts[1]}/${parts[0]}' : key;
  }

  Future<void> close() async {
    _closing = true;
    _timer?.cancel();
    _repository.close();
    await _send;
    try {
      await _connection;
    } catch (_) {
      // Closing the HTTP client can interrupt a connection attempt.
    }
    dispose();
  }
}
