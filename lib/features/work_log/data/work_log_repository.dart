import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../../shared/formatting/exact_value.dart';
import '../../backup/data/backup_store.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/task_conversion.dart';
import '../../tasks/domain/task_definition.dart';
import '../domain/work_day.dart';

final class WorkLogRepository {
  WorkLogRepository(
    this._database,
    this._taskRepository,
    this._backup,
    this._onLocalChange,
  );

  final Database _database;
  final TaskRepository _taskRepository;
  final BackupStore _backup;
  final void Function() _onLocalChange;

  Future<List<WorkDay>> loadDays(DateTime start, DateTime endExclusive) async {
    try {
      return await _database.transaction((transaction) async {
        final bounds = [_dateKey(start), _dateKey(endExclusive)];
        final days = await transaction.query(
          'work_days',
          where: 'date >= ? AND date < ?',
          whereArgs: bounds,
          orderBy: 'date',
        );
        final entries = await transaction.query(
          'work_entries',
          where: 'work_date >= ? AND work_date < ?',
          whereArgs: bounds,
          orderBy: 'id',
        );
        final entriesByDate = <String, List<Map<String, Object?>>>{};
        for (final entry in entries) {
          final date = entry['work_date'] as String;
          (entriesByDate[date] ??= []).add(entry);
        }
        return [
          for (final day in days)
            _readDay(day, entriesByDate[day['date']] ?? const []),
        ];
      });
    } on DatabaseException {
      throw const WorkLogException('Không đọc được sổ công. Hãy thử lại.');
    }
  }

  Future<WorkDay> loadDay(DateTime date) async {
    final days = await loadDays(
      date,
      DateTime(date.year, date.month, date.day + 1),
    );
    if (days.isNotEmpty) return days.single;
    return WorkDay(
      date: date,
      hasSnapshot: false,
      tasks: await loadTasksForDay(null),
      entries: const [],
    );
  }

  Future<List<TaskDefinition>> loadTasksForDay(WorkDay? day) async {
    if (day != null && !day.hasSnapshot) return day.tasks;
    try {
      final currentTasks = await _taskRepository.load();
      if (day == null) return currentTasks;

      final tasks = {for (final task in day.tasks) task.id: task};
      for (final task in currentTasks) {
        tasks.putIfAbsent(task.id, () => task);
      }
      return tasks.values.toList(growable: false);
    } on DatabaseException {
      throw const WorkLogException(
        'Không đọc được danh sách công việc. Hãy thử lại.',
      );
    }
  }

  Future<void> saveEntry(
    WorkDay day, {
    int? entryId,
    required int taskId,
    required ExactValue quantity,
    List<TaskDefinition> overrideRules = const [],
  }) async {
    if (!quantity.isPositive || !quantity.isFiniteDecimal) {
      throw const WorkLogException('Số lượng phải là số thập phân dương.');
    }
    if (taskId == TaskDefinition.vndId) {
      throw const WorkLogException('Hãy chọn công việc để ghi công.');
    }

    try {
      await _database.transaction((transaction) async {
        final date = _dateKey(day.date);
        final rows = await transaction.query(
          'work_days',
          where: 'date = ?',
          whereArgs: [date],
        );
        final hasSnapshot = rows.isNotEmpty;
        final tasks = hasSnapshot
            ? _decodeSnapshot(rows.single['tasks_snapshot'] as String)
            : {for (final task in day.tasks) task.id: task};

        if (overrideRules.isNotEmpty) {
          if (hasSnapshot) {
            throw const WorkLogException(
              'Không áp dụng được quy đổi cho ngày này. Hãy mở lại ngày để thử lại.',
            );
          }
          _applyConfirmedRules(tasks, taskId, overrideRules);
        }

        final needsExtension = !tasks.containsKey(taskId);
        if (needsExtension) {
          final catalog = {
            for (final task in await _taskRepository.load(
              executor: transaction,
            ))
              task.id: task,
          };
          int? missingId = taskId;
          while (missingId != null && !tasks.containsKey(missingId)) {
            final task = catalog[missingId];
            if (task == null) {
              throw const WorkLogException(
                'Công việc này không còn trong danh sách.',
              );
            }
            tasks[task.id] = task;
            missingId = task.targetId;
          }
        }

        TaskConversion(tasks.values).validate();
        if (!hasSnapshot) {
          await transaction.insert('work_days', {
            'date': date,
            'tasks_snapshot': _encodeSnapshot(tasks.values),
          });
        } else if (needsExtension) {
          await transaction.update(
            'work_days',
            {'tasks_snapshot': _encodeSnapshot(tasks.values)},
            where: 'date = ?',
            whereArgs: [date],
          );
        }

        final fields = {
          'work_date': date,
          'task_id': taskId,
          'quantity': quantity.toString(),
        };
        if (entryId == null) {
          await transaction.insert('work_entries', fields);
        } else {
          final updated = await transaction.update(
            'work_entries',
            fields,
            where: 'id = ? AND work_date = ?',
            whereArgs: [entryId, date],
          );
          if (updated == 0) {
            throw const WorkLogException('Dòng công này không còn tồn tại.');
          }
        }
        await _backup.markChanged(transaction, date);
      });
      _onLocalChange();
    } on DatabaseException {
      throw const WorkLogException('Không lưu được dòng công. Hãy thử lại.');
    }
  }

  Future<void> deleteEntry(DateTime date, int entryId) async {
    try {
      final dateKey = _dateKey(date);
      final changed = await _database.transaction((transaction) async {
        final deleted = await transaction.delete(
          'work_entries',
          where: 'id = ? AND work_date = ?',
          whereArgs: [entryId, dateKey],
        );
        if (deleted > 0) await _backup.markChanged(transaction, dateKey);
        return deleted > 0;
      });
      if (changed) _onLocalChange();
    } on DatabaseException {
      throw const WorkLogException('Không xoá được dòng công. Hãy thử lại.');
    }
  }

  void _applyConfirmedRules(
    Map<int, TaskDefinition> tasks,
    int taskId,
    List<TaskDefinition> rules,
  ) {
    const invalidChain = WorkLogException(
      'Chuỗi quy đổi phải đi từ công việc đã chọn đến VND.',
    );
    var expectedId = taskId;
    final visited = <int>{};
    for (final rule in rules) {
      final task = tasks[expectedId];
      final rate = rule.rate;
      final targetId = rule.targetId;
      if (rule.id != expectedId ||
          task == null ||
          task.isCurrency ||
          !visited.add(expectedId) ||
          rate == null ||
          targetId == null) {
        throw invalidChain;
      }
      tasks[expectedId] = task.copyWithRule(rate, targetId);
      expectedId = targetId;
    }
    if (expectedId != TaskDefinition.vndId) throw invalidChain;
  }

  WorkDay _readDay(
    Map<String, Object?> row,
    List<Map<String, Object?>> entries,
  ) {
    final tasks = _decodeSnapshot(row['tasks_snapshot'] as String);
    final conversion = TaskConversion(tasks.values);
    return WorkDay(
      date: DateTime.parse(row['date'] as String),
      hasSnapshot: true,
      tasks: tasks.values,
      entries: [
        for (final entry in entries) _readEntry(entry, tasks, conversion),
      ],
    );
  }

  WorkEntry _readEntry(
    Map<String, Object?> row,
    Map<int, TaskDefinition> tasks,
    TaskConversion conversion,
  ) {
    final taskId = row['task_id'] as int;
    final quantity = ExactValue.parse(row['quantity'] as String);
    final amount = conversion.convertToVnd(taskId, quantity).round();
    final task = tasks[taskId]!;
    return WorkEntry(
      id: row['id'] as int,
      taskId: taskId,
      taskName: task.name,
      unit: task.unit,
      quantity: quantity,
      amount: amount,
    );
  }

  String _dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  String _encodeSnapshot(Iterable<TaskDefinition> tasks) => jsonEncode([
    for (final task in tasks)
      {
        'id': task.id,
        'name': task.name,
        'unit': task.unit,
        'rate': task.rate?.toString(),
        'targetId': task.targetId,
      },
  ]);

  Map<int, TaskDefinition> _decodeSnapshot(String snapshot) {
    final rows = jsonDecode(snapshot) as List<dynamic>;
    final tasks = <int, TaskDefinition>{};
    for (final row in rows.cast<Map<String, dynamic>>()) {
      final id = row['id'] as int;
      final rate = row['rate'] as String?;
      tasks[id] = TaskDefinition(
        id: id,
        name: row['name'] as String,
        unit: row['unit'] as String?,
        rate: rate == null ? null : ExactValue.parse(rate),
        targetId: row['targetId'] as int?,
      );
    }
    return tasks;
  }
}

final class WorkLogException implements Exception {
  const WorkLogException(this.message);

  final String message;

  @override
  String toString() => message;
}
