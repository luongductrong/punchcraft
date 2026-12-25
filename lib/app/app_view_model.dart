import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../core/database/app_database.dart';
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
    this._tasks,
    this._payrollStartDay,
  );

  static Future<AppViewModel> open() async {
    final database = await openAppDatabase();
    try {
      final taskRepository = TaskRepository(database);
      final workLog = WorkLogRepository(database, taskRepository);
      final payroll = PayrollRepository(database, workLog);
      return AppViewModel._(
        database,
        taskRepository,
        workLog,
        payroll,
        List.unmodifiable(await taskRepository.load()),
        await payroll.loadStartDay(),
      );
    } catch (_) {
      await database.close();
      rethrow;
    }
  }

  final Database _database;
  final TaskRepository _taskRepository;
  final WorkLogRepository workLog;
  final PayrollRepository payroll;

  List<TaskDefinition> _tasks;
  List<TaskDefinition> get tasks => _tasks;

  int _payrollStartDay;
  int get payrollStartDay => _payrollStartDay;

  bool _disposed = false;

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
    unawaited(_database.close());
    super.dispose();
  }
}
