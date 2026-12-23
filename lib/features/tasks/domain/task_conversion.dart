import '../../../shared/formatting/exact_value.dart';
import 'task_definition.dart';

/// Resolves each task against one table, whether current or captured for a day.
final class TaskConversion {
  TaskConversion(Iterable<TaskDefinition> tasks)
    : _tasks = {for (final task in tasks) task.id: task};

  final Map<int, TaskDefinition> _tasks;

  void validate() {
    final one = ExactValue.parse('1');
    for (final task in _tasks.values) {
      if (!task.isCurrency) {
        convertToVnd(task.id, one);
      }
    }
  }

  ExactValue convertToVnd(int taskId, ExactValue quantity) {
    final visited = <int>{};
    var currentId = taskId;
    var amount = quantity;
    while (currentId != TaskDefinition.vndId) {
      if (!visited.add(currentId)) {
        throw const TaskValidationException(
          'Quy đổi bị trỏ vòng. Hãy chọn một công việc đích khác.',
        );
      }
      final task = _tasks[currentId];
      final rate = task?.rate;
      final targetId = task?.targetId;
      if (rate == null || !rate.isPositive || targetId == null) {
        throw const TaskValidationException(
          'Mỗi công việc cần có tỷ lệ dương và quy đổi được đến VND.',
        );
      }
      amount *= rate;
      currentId = targetId;
    }
    if (!_tasks.containsKey(TaskDefinition.vndId)) {
      throw const TaskValidationException(
        'Danh sách công việc thiếu đích VND.',
      );
    }
    return amount;
  }
}
