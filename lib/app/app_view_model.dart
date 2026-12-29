import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../core/database/app_database.dart';
import '../features/backup/data/backup_repository.dart';
import '../features/backup/data/backup_store.dart';
import '../features/backup/presentation/backup_view_model.dart';
import '../features/payroll/data/payroll_repository.dart';
import '../features/tasks/data/task_repository.dart';
import '../features/tasks/domain/task_definition.dart';
import '../features/work_log/data/work_log_repository.dart';
import '../shared/formatting/exact_value.dart';

final class AppViewModel extends ChangeNotifier {
  AppViewModel._(
    this._database,
    this._taskRepository,
    this.workLog,
    this.payroll,
    this.backup,
    this._tasks,
    this._payrollStartDay,
  );

  static Future<AppViewModel> open() async {
    final database = await openAppDatabase();
    final store = BackupStore(database);
    final backup = BackupViewModel(BackupRepository(store, _backupServer()));
    try {
      await BackupStore.createTables(database);
      await backup.initialize();
      final taskRepository = TaskRepository(
        database,
        store,
        backup.onLocalChange,
      );
      final workLog = WorkLogRepository(
        database,
        taskRepository,
        store,
        backup.onLocalChange,
      );
      final payroll = PayrollRepository(
        database,
        workLog,
        store,
        backup.onLocalChange,
      );
      return AppViewModel._(
        database,
        taskRepository,
        workLog,
        payroll,
        backup,
        List.unmodifiable(await taskRepository.load()),
        await payroll.loadStartDay(),
      );
    } catch (_) {
      await backup.close();
      await database.close();
      rethrow;
    }
  }

  final Database _database;
  final TaskRepository _taskRepository;
  final WorkLogRepository workLog;
  final PayrollRepository payroll;
  final BackupViewModel backup;

  List<TaskDefinition> _tasks;
  List<TaskDefinition> get tasks => _tasks;

  int _payrollStartDay;
  int get payrollStartDay => _payrollStartDay;

  bool _disposed = false;

  Future<bool> connectBackup(
    String code,
    Future<bool> Function() confirmRestore,
  ) async {
    final connected = await backup.connect(code, confirmRestore);
    if (connected && !_disposed) {
      _tasks = List.unmodifiable(await _taskRepository.load());
      _payrollStartDay = await payroll.loadStartDay();
      if (!_disposed) notifyListeners();
    }
    return connected;
  }

  Future<void> saveTask(
    int? id,
    String name,
    ExactValue rate,
    int targetId, {
    String? unit,
  }) async {
    _tasks = List.unmodifiable(
      await _taskRepository.save(id, name, rate, targetId, unit: unit),
    );
    if (!_disposed) notifyListeners();
  }

  Future<void> deleteTask(int id) async {
    _tasks = List.unmodifiable(await _taskRepository.delete(id));
    if (!_disposed) notifyListeners();
  }

  Future<void> setPayrollStartDay(int day) async {
    await payroll.saveStartDay(day);
    _payrollStartDay = day;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(backup.close().whenComplete(_database.close));
    super.dispose();
  }
}

Uri? _backupServer() {
  const address = String.fromEnvironment(
    'PUNCHCRAFT_BACKUP_URL',
    defaultValue: kDebugMode ? 'http://10.0.2.2:8080' : '',
  );
  final url = Uri.tryParse(address.replaceFirst(RegExp(r'/+$'), ''));
  if (url == null ||
      url.host.isEmpty ||
      url.userInfo.isNotEmpty ||
      url.hasQuery ||
      url.hasFragment ||
      (url.scheme != 'https' && !(kDebugMode && url.scheme == 'http'))) {
    return null;
  }
  return url;
}
