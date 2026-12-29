import 'package:sqflite/sqflite.dart';

import '../../backup/data/backup_store.dart';
import '../../work_log/data/work_log_repository.dart';
import '../domain/payroll_period.dart';
import '../domain/payroll_totals.dart';

final class PayrollRepository {
  PayrollRepository(
    this._database,
    this._workLog,
    this._backup,
    this._onLocalChange,
  );

  final Database _database;
  final WorkLogRepository _workLog;
  final BackupStore _backup;
  final void Function() _onLocalChange;

  Future<int> loadStartDay() async {
    final rows = await _database.query('settings', where: 'id = 1');
    return rows.single['payroll_start_day'] as int;
  }

  Future<void> saveStartDay(int day) async {
    RangeError.checkValueInInterval(day, 1, 31);
    final changed = await _database.transaction((transaction) async {
      final updated = await transaction.update(
        'settings',
        {'payroll_start_day': day},
        where: 'id = 1 AND payroll_start_day <> ?',
        whereArgs: [day],
      );
      if (updated > 0) {
        await _backup.markChanged(transaction, BackupStore.configKey);
      }
      return updated > 0;
    });
    if (changed) _onLocalChange();
  }

  Future<PayrollTotals> loadTotals(PayrollPeriod period) async {
    final days = await _workLog.loadDays(period.start, period.endExclusive);
    final groups = <int, PayrollGroup>{};
    var total = BigInt.zero;
    for (final day in days) {
      for (final entry in day.entries) {
        final previous = groups[entry.taskId];
        groups[entry.taskId] = PayrollGroup(
          name: entry.taskName,
          amount: (previous?.amount ?? BigInt.zero) + entry.amount,
          quantity: previous == null
              ? entry.quantity
              : previous.quantity + entry.quantity,
          // The latest entry supplies the display unit for the whole group.
          unit: entry.unit,
        );
        total += entry.amount;
      }
    }
    final sortedGroups = groups.values.toList()
      ..sort((first, second) {
        final amountOrder = second.amount.compareTo(first.amount);
        return amountOrder == 0
            ? first.name.compareTo(second.name)
            : amountOrder;
      });
    return PayrollTotals(total: total, groups: sortedGroups);
  }
}
