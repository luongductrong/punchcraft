import 'package:sqflite/sqflite.dart';

import '../../../shared/formatting/exact_value.dart';
import '../domain/task_conversion.dart';
import '../domain/task_definition.dart';

final class TaskRepository {
  TaskRepository(this._database);

  final Database _database;

  Future<List<TaskDefinition>> load({DatabaseExecutor? executor}) async {
    final rows = await (executor ?? _database).query('tasks', orderBy: 'id');
    return [
      for (final row in rows)
        TaskDefinition(
          id: row['id'] as int,
          name: row['name'] as String,
          unit: row['unit'] as String?,
          rate: switch (row['rate']) {
            final String rate => ExactValue.parse(rate),
            _ => null,
          },
          targetId: row['target_id'] as int?,
        ),
    ];
  }

  Future<List<TaskDefinition>> save(
    int? id,
    String name,
    ExactValue rate,
    int targetId, {
    String? unit,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const TaskValidationException('Hãy nhập tên công việc.');
    }
    if (id == TaskDefinition.vndId) {
      throw const TaskValidationException('VND là đích quy đổi mặc định.');
    }
    if (validateTaskUnit(unit) case final message?) {
      throw TaskValidationException(message);
    }

    try {
      return await _database.transaction((transaction) async {
        final tasks = await load(executor: transaction);
        if (tasks.any((task) => task.id != id && task.name == trimmedName)) {
          throw const TaskValidationException('Tên công việc đã được sử dụng.');
        }
        if (id != null && !tasks.any((task) => task.id == id)) {
          throw const TaskValidationException(
            'Công việc này không còn tồn tại.',
          );
        }

        final task = TaskDefinition(
          id: id ?? 0,
          name: trimmedName,
          unit: unit == '' ? null : unit,
          rate: rate,
          targetId: targetId,
        );
        TaskConversion([
          for (final existing in tasks)
            if (existing.id != id) existing,
          task,
        ]).validate();

        final fields = {
          'name': task.name,
          'unit': task.unit,
          'rate': rate.toString(),
          'target_id': targetId,
        };
        if (id == null) {
          await transaction.insert('tasks', fields);
        } else {
          await transaction.update(
            'tasks',
            fields,
            where: 'id = ?',
            whereArgs: [id],
          );
        }
        return load(executor: transaction);
      });
    } on DatabaseException {
      throw const TaskValidationException(
        'Không lưu được công việc. Hãy thử lại.',
      );
    }
  }

  Future<List<TaskDefinition>> delete(int id) async {
    if (id == TaskDefinition.vndId) {
      throw const TaskValidationException('VND là đích quy đổi mặc định.');
    }

    try {
      return await _database.transaction((transaction) async {
        final tasks = await load(executor: transaction);
        for (final task in tasks) {
          if (task.targetId == id) {
            throw TaskValidationException(
              'Công việc “${task.name}” đang quy đổi đến mục này.',
            );
          }
        }
        await transaction.delete('tasks', where: 'id = ?', whereArgs: [id]);
        return load(executor: transaction);
      });
    } on DatabaseException {
      throw const TaskValidationException(
        'Không xoá được công việc. Hãy thử lại.',
      );
    }
  }
}
