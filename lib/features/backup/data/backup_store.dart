import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../../shared/formatting/exact_value.dart';
import '../../tasks/domain/task_conversion.dart';
import '../../tasks/domain/task_definition.dart';
import 'backup_api.dart';

final class BackupStore {
  BackupStore(this._database);

  static const configKey = 'config';

  final Database _database;

  static Future<void> createTables(Database db) async {
    // Databases from earlier builds already have the settings row.
    final columns = await db.rawQuery('PRAGMA table_info(settings)');
    if (!columns.any((column) => column['name'] == 'backup_code')) {
      await db.execute('ALTER TABLE settings ADD COLUMN backup_code TEXT');
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS backup_link (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        backup_id TEXT NOT NULL,
        server_url TEXT NOT NULL,
        last_backed_up_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS backup_items (
        "key" TEXT PRIMARY KEY NOT NULL,
        revision INTEGER NOT NULL CHECK (revision > 0),
        acked_revision INTEGER NOT NULL DEFAULT 0
          CHECK (acked_revision >= 0 AND acked_revision <= revision),
        backed_up_at TEXT,
        error_code TEXT,
        error_message TEXT
      )
    ''');
  }

  Future<void> markChanged(Transaction tx, String key) async {
    final updated = await tx.rawUpdate(
      '''
        UPDATE backup_items
        SET revision = revision + 1, error_code = NULL, error_message = NULL
        WHERE "key" = ?
      ''',
      [key],
    );
    if (updated == 0) {
      await tx.insert('backup_items', {
        'key': key,
        'revision': 1,
        'acked_revision': 0,
      });
    }
  }

  Future<BackupLink?> loadLink() async {
    final rows = await _database.rawQuery('''
      SELECT backup_link.backup_id, backup_link.server_url, settings.backup_code
      FROM backup_link
      LEFT JOIN settings ON settings.id = backup_link.id
      WHERE backup_link.id = 1
    ''');
    if (rows.isEmpty) return null;
    return BackupLink(
      rows.single['backup_id'] as String,
      rows.single['server_url'] as String,
      rows.single['backup_code'] as String?,
    );
  }

  Future<void> saveCode(String? code, {DatabaseExecutor? executor}) async {
    await (executor ?? _database).update('settings', {
      'backup_code': code,
    }, where: 'id = 1');
  }

  Future<bool> hasLocalData() => _database.transaction(_hasLocalData);

  Future<void> linkEmptyRemote(BackupLink link) async {
    _validateLink(link);
    await _database.transaction((tx) async {
      await tx.delete('backup_items');
      await _saveLink(tx, link, lastBackedUpAt: null);
      if (!await _hasLocalData(tx)) return;

      final days = await tx.query(
        'work_days',
        columns: ['date'],
        orderBy: 'date',
      );
      for (final day in days) {
        await markChanged(tx, day['date'] as String);
      }
      await markChanged(tx, configKey);
    });
  }

  Future<void> restore(BackupLink link, BackupRemote backup) async {
    _validateLink(link);
    final validated = _validateBackup(link, backup);

    try {
      await _database.transaction((tx) async {
        await tx.delete('work_entries');
        await tx.delete('work_days');
        var maximumSnapshotTaskId = 1;
        for (final day in validated.days) {
          for (final task in day.snapshot) {
            if (task.id > maximumSnapshotTaskId) {
              maximumSnapshotTaskId = task.id;
            }
          }
        }
        await _replaceTasks(
          tx,
          validated.config?.tasks ?? [_vnd],
          maximumSnapshotTaskId,
        );

        final payrollStartDay = validated.config?.payrollStartDay ?? 1;
        final settingsUpdated = await tx.update('settings', {
          'payroll_start_day': payrollStartDay,
        }, where: 'id = 1');
        if (settingsUpdated == 0) {
          await tx.insert('settings', {
            'id': 1,
            'payroll_start_day': payrollStartDay,
          });
        }

        for (final day in validated.days) {
          await tx.insert('work_days', {
            'date': day.date,
            'tasks_snapshot': _encodeSnapshot(day.snapshot),
          });
          for (final entry in day.entries) {
            await tx.insert('work_entries', {
              'id': entry.id,
              'work_date': day.date,
              'task_id': entry.taskId,
              'quantity': entry.quantity.toString(),
            });
          }
        }

        await tx.delete('backup_items');
        if (validated.config case final config?) {
          await _insertAcknowledgedItem(
            tx,
            configKey,
            config.revision,
            config.backedUpAt,
          );
        }
        for (final day in validated.days) {
          await _insertAcknowledgedItem(
            tx,
            day.date,
            day.revision,
            day.backedUpAt,
          );
        }
        await _saveLink(tx, link, lastBackedUpAt: validated.lastBackedUpAt);
      });
    } on BackupStoreException {
      rethrow;
    } on DatabaseException {
      throw const BackupStoreException(
        'Không khôi phục được bản sao lưu. Dữ liệu trên thiết bị chưa bị thay đổi.',
      );
    }
  }

  Future<List<BackupItem>> pending() async {
    final rows = await _database.query(
      'backup_items',
      where: 'revision > acked_revision',
    );
    final items = [
      for (final row in rows)
        BackupItem(
          key: row['key'] as String,
          revision: row['revision'] as int,
          errorCode: row['error_code'] as String?,
          errorMessage: row['error_message'] as String?,
        ),
    ];
    items.sort((first, second) {
      if (first.key == configKey) return second.key == configKey ? 0 : -1;
      if (second.key == configKey) return 1;
      return first.key.compareTo(second.key);
    });
    return List.unmodifiable(items);
  }

  Future<DateTime?> lastBackedUpAt() async {
    final rows = await _database.query(
      'backup_link',
      columns: ['last_backed_up_at'],
      where: 'id = 1',
      limit: 1,
    );
    final value = rows.isEmpty ? null : rows.single['last_backed_up_at'];
    return value is String ? DateTime.parse(value).toUtc() : null;
  }

  Future<({int revision, Map<String, Object?> payload})?> loadPayload(
    String key,
  ) async {
    try {
      return await _database.transaction((tx) async {
        final itemRows = await tx.query(
          'backup_items',
          columns: ['revision', 'acked_revision'],
          where: '"key" = ?',
          whereArgs: [key],
          limit: 1,
        );
        if (itemRows.isEmpty) return null;
        final item = itemRows.single;
        final revision = item['revision'] as int;
        final ackedRevision = item['acked_revision'] as int;
        if (revision <= ackedRevision) return null;

        final Map<String, Object?> payload;
        if (key == configKey) {
          final settings = await tx.query(
            'settings',
            columns: ['payroll_start_day'],
            where: 'id = 1',
            limit: 1,
          );
          final taskRows = await tx.query('tasks', orderBy: 'id');
          final tasks = [
            for (final row in taskRows)
              _taskFromRow(row, error: _invalidLocalPayload),
          ];
          _validateTasks(tasks, error: _invalidLocalPayload);
          payload = {
            'revision': revision,
            'payrollStartDay': settings.isEmpty
                ? 1
                : settings.single['payroll_start_day'] as int,
            'tasks': [for (final task in tasks) _taskToWire(task)],
          };
        } else {
          _validateDateKey(key, error: _invalidLocalPayload);
          final dayRows = await tx.query(
            'work_days',
            where: 'date = ?',
            whereArgs: [key],
            limit: 1,
          );
          if (dayRows.isEmpty) throw _invalidLocalPayload;
          final snapshot = _decodeSnapshot(
            dayRows.single['tasks_snapshot'] as String,
          );
          final entryRows = await tx.query(
            'work_entries',
            where: 'work_date = ?',
            whereArgs: [key],
            orderBy: 'id',
          );
          final entries = <Map<String, Object?>>[];
          for (final row in entryRows) {
            final quantity = _parseExact(
              row['quantity'],
              allowFractions: false,
              error: _invalidLocalPayload,
            );
            if (!quantity.isPositive || !quantity.isFiniteDecimal) {
              throw _invalidLocalPayload;
            }
            entries.add({
              'id': row['id'] as int,
              'taskId': row['task_id'] as int,
              'quantity': _toWireExact(quantity),
            });
          }
          payload = {
            'revision': revision,
            'snapshot': [for (final task in snapshot) _taskToWire(task)],
            'entries': entries,
          };
        }

        return (revision: revision, payload: payload);
      });
    } on BackupStoreException {
      rethrow;
    } on DatabaseException {
      rethrow;
    } on Object {
      throw _invalidLocalPayload;
    }
  }

  Future<void> acknowledge(String key, BackupReceipt receipt) async {
    if (receipt.revision <= 0) return;
    await _database.transaction((tx) async {
      final rows = await tx.query(
        'backup_items',
        columns: ['revision', 'acked_revision'],
        where: '"key" = ?',
        whereArgs: [key],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final currentRevision = rows.single['revision'] as int;
      final previousAck = rows.single['acked_revision'] as int;
      if (receipt.revision > currentRevision) return;
      final updates = <String, Object?>{};
      if (receipt.revision > previousAck) {
        updates['acked_revision'] = receipt.revision;
        updates['backed_up_at'] = receipt.backedUpAt.toUtc().toIso8601String();
      }
      if (receipt.revision == currentRevision) {
        updates['error_code'] = null;
        updates['error_message'] = null;
      }
      if (updates.isNotEmpty) {
        await tx.update(
          'backup_items',
          updates,
          where: '"key" = ?',
          whereArgs: [key],
        );
        await _refreshLinkTimestamp(tx);
      }
    });
  }

  Future<void> markError(
    String key,
    int revision,
    String code,
    String message,
  ) async {
    if (revision <= 0) return;
    await _database.update(
      'backup_items',
      {'error_code': code, 'error_message': message},
      where: '"key" = ? AND revision = ?',
      whereArgs: [key, revision],
    );
  }

  Future<bool> _hasLocalData(DatabaseExecutor executor) async {
    final rows = await executor.rawQuery('''
      SELECT
        EXISTS (SELECT 1 FROM work_days LIMIT 1) AS has_days,
        EXISTS (SELECT 1 FROM tasks WHERE id <> 1 LIMIT 1) AS has_tasks,
        EXISTS (
          SELECT 1 FROM settings
          WHERE id = 1 AND payroll_start_day <> 1
          LIMIT 1
        ) AS has_custom_settings
    ''');
    final row = rows.single;
    return row['has_days'] == 1 ||
        row['has_tasks'] == 1 ||
        row['has_custom_settings'] == 1;
  }

  Future<void> _saveLink(
    DatabaseExecutor executor,
    BackupLink link, {
    required DateTime? lastBackedUpAt,
  }) async {
    final fields = <String, Object?>{
      'backup_id': link.id,
      'server_url': link.serverUrl,
      'last_backed_up_at': lastBackedUpAt?.toUtc().toIso8601String(),
    };
    final updated = await executor.update(
      'backup_link',
      fields,
      where: 'id = 1',
    );
    if (updated == 0) {
      await executor.insert('backup_link', {'id': 1, ...fields});
    }
    await saveCode(link.code, executor: executor);
  }

  Future<void> _replaceTasks(
    Transaction tx,
    List<TaskDefinition> tasks,
    int maximumSnapshotTaskId,
  ) async {
    final existingRows = await tx.query('tasks', columns: ['id', 'target_id']);
    final remaining = <int, int?>{
      for (final row in existingRows)
        row['id'] as int: row['target_id'] as int?,
    };

    while (remaining.keys.any((id) => id != TaskDefinition.vndId)) {
      final referencedIds = remaining.values.whereType<int>().toSet();
      final deletable = remaining.keys
          .where(
            (id) => id != TaskDefinition.vndId && !referencedIds.contains(id),
          )
          .toList();
      if (deletable.isEmpty) throw _invalidBackup;
      for (final id in deletable) {
        await tx.delete('tasks', where: 'id = ?', whereArgs: [id]);
        remaining.remove(id);
      }
    }
    await tx.delete('tasks', where: 'id = 1');

    for (final task in _targetFirst(tasks)) {
      await tx.insert('tasks', {
        'id': task.id,
        'name': task.name,
        'unit': task.unit,
        'rate': task.rate?.toString(),
        'target_id': task.targetId,
      });
    }

    var maximumHistoricalId = maximumSnapshotTaskId;
    for (final task in tasks) {
      if (task.id > maximumHistoricalId) maximumHistoricalId = task.id;
    }
    final sequenceRows = await tx.query(
      'sqlite_sequence',
      columns: ['seq'],
      where: 'name = ?',
      whereArgs: ['tasks'],
      limit: 1,
    );
    if (sequenceRows.isEmpty) {
      await tx.insert('sqlite_sequence', {
        'name': 'tasks',
        'seq': maximumHistoricalId,
      });
    } else {
      final currentSequence = sequenceRows.single['seq'] as int? ?? 0;
      if (maximumHistoricalId > currentSequence) {
        await tx.update(
          'sqlite_sequence',
          {'seq': maximumHistoricalId},
          where: 'name = ?',
          whereArgs: ['tasks'],
        );
      }
    }
  }

  Future<void> _refreshLinkTimestamp(DatabaseExecutor executor) async {
    final rows = await executor.query(
      'backup_items',
      columns: ['backed_up_at'],
      where: 'backed_up_at IS NOT NULL',
    );
    DateTime? latest;
    for (final row in rows) {
      final timestamp = DateTime.parse(row['backed_up_at'] as String).toUtc();
      if (latest == null || timestamp.isAfter(latest)) latest = timestamp;
    }
    await executor.update('backup_link', {
      'last_backed_up_at': latest?.toIso8601String(),
    }, where: 'id = 1');
  }

  Future<void> _insertAcknowledgedItem(
    Transaction tx,
    String key,
    int revision,
    DateTime backedUpAt,
  ) async {
    await tx.insert('backup_items', {
      'key': key,
      'revision': revision,
      'acked_revision': revision,
      'backed_up_at': backedUpAt.toUtc().toIso8601String(),
    });
  }

  _ValidatedBackup _validateBackup(BackupLink link, BackupRemote backup) {
    if (backup.id != link.id) throw _invalidBackup;
    final config = backup.config == null
        ? null
        : _validateConfig(backup.config!);
    final seenDates = <String>{};
    final seenEntryIds = <int>{};
    final days = <_ValidatedDay>[];
    for (final value in backup.days) {
      final day = _validateDay(value, seenEntryIds);
      if (!seenDates.add(day.date)) throw _invalidBackup;
      days.add(day);
    }
    days.sort((first, second) => first.date.compareTo(second.date));

    DateTime? latest = config?.backedUpAt;
    for (final day in days) {
      if (latest == null || day.backedUpAt.isAfter(latest)) {
        latest = day.backedUpAt;
      }
    }
    return _ValidatedBackup(config: config, days: days, lastBackedUpAt: latest);
  }

  _ValidatedConfig _validateConfig(Map<String, Object?> value) {
    final revision = _positiveInt(value['revision']);
    final backedUpAt = _parseTimestamp(value['backedUpAt']);
    final startDay = value['payrollStartDay'];
    if (startDay is! int || startDay < 1 || startDay > 31) {
      throw _invalidBackup;
    }
    final tasks = _parseTasks(value['tasks'], enforceUniqueNames: true);
    return _ValidatedConfig(
      revision: revision,
      backedUpAt: backedUpAt,
      payrollStartDay: startDay,
      tasks: tasks,
    );
  }

  _ValidatedDay _validateDay(
    Map<String, Object?> value,
    Set<int> seenEntryIds,
  ) {
    final date = _validateDateKey(value['date']);
    final revision = _positiveInt(value['revision']);
    final backedUpAt = _parseTimestamp(value['backedUpAt']);
    final snapshot = _parseTasks(value['snapshot']);
    final taskIds = {for (final task in snapshot) task.id};
    final entriesValue = value['entries'];
    if (entriesValue is! List) throw _invalidBackup;
    final entries = <_ValidatedEntry>[];
    for (final value in entriesValue) {
      final map = _asStringMap(value);
      if (!map.containsKey('id') ||
          !map.containsKey('taskId') ||
          !map.containsKey('quantity')) {
        throw _invalidBackup;
      }
      final id = _positiveInt(map['id']);
      final taskId = _positiveInt(map['taskId']);
      if (taskId == TaskDefinition.vndId ||
          !taskIds.contains(taskId) ||
          !seenEntryIds.add(id)) {
        throw _invalidBackup;
      }
      final quantity = _parseExact(map['quantity'], allowFractions: false);
      if (!quantity.isPositive || !quantity.isFiniteDecimal) {
        throw _invalidBackup;
      }
      entries.add(_ValidatedEntry(id: id, taskId: taskId, quantity: quantity));
    }
    entries.sort((first, second) => first.id.compareTo(second.id));
    return _ValidatedDay(
      date: date,
      revision: revision,
      backedUpAt: backedUpAt,
      snapshot: snapshot,
      entries: entries,
    );
  }

  List<TaskDefinition> _parseTasks(
    Object? value, {
    BackupStoreException error = _invalidBackup,
    bool enforceUniqueNames = false,
  }) {
    if (value is! List) throw error;
    final tasks = <TaskDefinition>[];
    final ids = <int>{};
    final names = <String>{};
    for (final row in value) {
      final map = _asStringMap(row, error: error);
      if (!map.containsKey('id') ||
          !map.containsKey('name') ||
          !map.containsKey('rate') ||
          !map.containsKey('targetId')) {
        throw error;
      }
      final id = _positiveInt(map['id'], error: error);
      final nameValue = map['name'];
      final unitValue = map['unit'];
      final rateRaw = map['rate'];
      final targetRaw = map['targetId'];
      if (nameValue is! String || nameValue.trim().isEmpty) throw error;
      if ((unitValue != null && unitValue is! String) ||
          (rateRaw != null && rateRaw is! String) ||
          (targetRaw != null && targetRaw is! int)) {
        throw error;
      }
      final name = nameValue;
      final unit = unitValue is String ? unitValue : null;
      final rateValue = rateRaw is String ? rateRaw : null;
      final targetId = targetRaw is int ? targetRaw : null;
      final rate = rateValue == null
          ? null
          : _parseExact(rateValue, allowFractions: true, error: error);
      if (!ids.add(id) || (enforceUniqueNames && !names.add(name.trim()))) {
        throw error;
      }
      if (validateTaskUnit(unit) != null) throw error;
      if (id == TaskDefinition.vndId) {
        if (name != 'VND' || unit != null || rate != null || targetId != null) {
          throw error;
        }
      } else if (rate == null ||
          !rate.isPositive ||
          targetId == null ||
          targetId <= 0) {
        throw error;
      }
      tasks.add(
        TaskDefinition(
          id: id,
          name: name,
          unit: unit,
          rate: rate,
          targetId: targetId,
        ),
      );
    }
    _validateTasks(tasks, error: error);
    return tasks;
  }

  void _validateTasks(
    List<TaskDefinition> tasks, {
    BackupStoreException error = _invalidBackup,
  }) {
    final currencies = tasks.where((task) => task.id == TaskDefinition.vndId);
    if (currencies.length != 1) throw error;
    try {
      TaskConversion(tasks).validate();
    } on TaskValidationException {
      throw error;
    }
  }

  List<TaskDefinition> _decodeSnapshot(String value) {
    try {
      return _parseTasks(jsonDecode(value), error: _invalidLocalPayload);
    } on Object {
      throw _invalidLocalPayload;
    }
  }

  TaskDefinition _taskFromRow(
    Map<String, Object?> row, {
    BackupStoreException error = _invalidBackup,
  }) {
    final rateValue = row['rate'];
    return TaskDefinition(
      id: row['id'] as int,
      name: row['name'] as String,
      unit: row['unit'] as String?,
      rate: rateValue is String
          ? _parseExact(rateValue, allowFractions: true, error: error)
          : null,
      targetId: row['target_id'] as int?,
    );
  }

  List<TaskDefinition> _targetFirst(List<TaskDefinition> tasks) {
    final byId = {for (final task in tasks) task.id: task};
    final ordered = <TaskDefinition>[];
    final added = <int>{};

    void add(int id) {
      if (!added.add(id)) return;
      final task = byId[id]!;
      if (task.targetId case final targetId?) add(targetId);
      ordered.add(task);
    }

    for (final task in tasks) {
      add(task.id);
    }
    return ordered;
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

  Map<String, Object?> _taskToWire(TaskDefinition task) => {
    'id': task.id,
    'name': task.name,
    'unit': task.unit,
    'rate': task.rate == null ? null : _toWireExact(task.rate!),
    'targetId': task.targetId,
  };

  ExactValue _parseExact(
    Object? value, {
    required bool allowFractions,
    BackupStoreException error = _invalidBackup,
  }) {
    if (value is! String) throw error;
    try {
      final exact = ExactValue.parse(value);
      if (!allowFractions && !exact.isFiniteDecimal) throw error;
      return exact;
    } on FormatException {
      throw error;
    }
  }

  String _toWireExact(ExactValue value) =>
      value.toString().replaceAll(',', '.');

  int _positiveInt(
    Object? value, {
    BackupStoreException error = _invalidBackup,
  }) {
    if (value is! int || value <= 0) throw error;
    return value;
  }

  String _validateDateKey(
    Object? value, {
    BackupStoreException error = _invalidBackup,
  }) {
    if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      throw error;
    }
    try {
      final date = DateTime.parse(value);
      if (date.year < 1 || _dateKey(date) != value) throw error;
      return value;
    } on FormatException {
      throw error;
    }
  }

  DateTime _parseTimestamp(Object? value) {
    if (value is! String) throw _invalidBackup;
    try {
      return DateTime.parse(value).toUtc();
    } on FormatException {
      throw _invalidBackup;
    }
  }

  Map<String, Object?> _asStringMap(
    Object? value, {
    BackupStoreException error = _invalidBackup,
  }) {
    if (value is! Map) throw error;
    final result = <String, Object?>{};
    for (final entry in value.entries) {
      if (entry.key is! String) throw error;
      result[entry.key as String] = entry.value;
    }
    return result;
  }

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  void _validateLink(BackupLink link) {
    if (link.id.trim().isEmpty || link.serverUrl.trim().isEmpty) {
      throw const BackupStoreException(
        'Mã sao lưu hoặc địa chỉ máy chủ không hợp lệ.',
      );
    }
  }

  static const _vnd = TaskDefinition(id: TaskDefinition.vndId, name: 'VND');

  static const _invalidBackup = BackupStoreException(
    'Bản sao lưu có dữ liệu không hợp lệ. Dữ liệu trên thiết bị chưa bị thay đổi.',
  );
  static const _invalidLocalPayload = BackupStoreException(
    'Không thể chuẩn bị dữ liệu sao lưu. Dữ liệu trên thiết bị vẫn được giữ nguyên.',
  );
}

final class BackupLink {
  const BackupLink(this.id, this.serverUrl, this.code);

  final String id;
  final String serverUrl;
  final String? code;
}

final class BackupItem {
  const BackupItem({
    required this.key,
    required this.revision,
    this.errorCode,
    this.errorMessage,
  });

  final String key;
  final int revision;
  final String? errorCode;
  final String? errorMessage;
}

final class BackupStoreException implements Exception {
  const BackupStoreException(this.message);

  final String message;

  @override
  String toString() => message;
}

final class _ValidatedBackup {
  const _ValidatedBackup({
    required this.config,
    required this.days,
    required this.lastBackedUpAt,
  });

  final _ValidatedConfig? config;
  final List<_ValidatedDay> days;
  final DateTime? lastBackedUpAt;
}

final class _ValidatedConfig {
  const _ValidatedConfig({
    required this.revision,
    required this.backedUpAt,
    required this.payrollStartDay,
    required this.tasks,
  });

  final int revision;
  final DateTime backedUpAt;
  final int payrollStartDay;
  final List<TaskDefinition> tasks;
}

final class _ValidatedDay {
  const _ValidatedDay({
    required this.date,
    required this.revision,
    required this.backedUpAt,
    required this.snapshot,
    required this.entries,
  });

  final String date;
  final int revision;
  final DateTime backedUpAt;
  final List<TaskDefinition> snapshot;
  final List<_ValidatedEntry> entries;
}

final class _ValidatedEntry {
  const _ValidatedEntry({
    required this.id,
    required this.taskId,
    required this.quantity,
  });

  final int id;
  final int taskId;
  final ExactValue quantity;
}
