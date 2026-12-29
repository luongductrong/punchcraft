import 'dart:io';

import 'package:sqflite/sqflite.dart';

Future<Database> openAppDatabase() async {
  final directory = await getDatabasesPath();
  return openDatabase(
    '$directory${Platform.pathSeparator}punchcraft.db',
    version: 1,
    onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
    onCreate: (db, version) async {
      final batch = db.batch();
      batch.execute('''
        CREATE TABLE tasks (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL UNIQUE,
          unit TEXT,
          rate TEXT,
          target_id INTEGER REFERENCES tasks(id) ON DELETE RESTRICT,
          CHECK (
            (id = 1 AND rate IS NULL AND target_id IS NULL)
            OR (id <> 1 AND rate IS NOT NULL AND target_id IS NOT NULL)
          )
        )
      ''');
      batch.insert('tasks', {'id': 1, 'name': 'VND'});
      batch.execute('''
        CREATE TABLE work_days (
          date TEXT PRIMARY KEY NOT NULL,
          tasks_snapshot TEXT NOT NULL
        )
      ''');
      batch.execute('''
        CREATE TABLE work_entries (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          work_date TEXT NOT NULL REFERENCES work_days(date),
          task_id INTEGER NOT NULL CHECK (task_id <> 1),
          quantity TEXT NOT NULL
        )
      ''');
      batch.execute(
        'CREATE INDEX work_entries_date ON work_entries(work_date)',
      );
      batch.execute('''
        CREATE TABLE settings (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          payroll_start_day INTEGER NOT NULL
            CHECK (payroll_start_day BETWEEN 1 AND 31),
          backup_code TEXT
        )
      ''');
      batch.insert('settings', {'id': 1, 'payroll_start_day': 1});
      await batch.commit(noResult: true);
    },
  );
}
