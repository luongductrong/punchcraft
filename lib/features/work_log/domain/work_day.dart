import '../../../shared/formatting/exact_value.dart';
import '../../tasks/domain/task_conversion.dart';
import '../../tasks/domain/task_definition.dart';

final class WorkDay {
  WorkDay({
    required this.date,
    required this.hasSnapshot,
    required Iterable<TaskDefinition> tasks,
    required Iterable<WorkEntry> entries,
  }) : tasks = List.unmodifiable(tasks),
       entries = List.unmodifiable(entries);

  final DateTime date;
  final bool hasSnapshot;
  final List<TaskDefinition> tasks;
  final List<WorkEntry> entries;

  BigInt get total =>
      entries.fold(BigInt.zero, (sum, entry) => sum + entry.amount);
}

final class WorkEntry {
  const WorkEntry({
    required this.id,
    required this.taskId,
    required this.taskName,
    required this.quantity,
    required this.amount,
    this.unit,
  });

  final int id;
  final int taskId;
  final String taskName;
  final ExactValue quantity;
  final BigInt amount;
  final String? unit;
}

BigInt calculateWorkAmount(
  List<TaskDefinition> tasks,
  int taskId,
  ExactValue quantity,
) => TaskConversion(tasks).convertToVnd(taskId, quantity).round();
