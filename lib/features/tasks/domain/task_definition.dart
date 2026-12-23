import '../../../shared/formatting/exact_value.dart';

final class TaskDefinition {
  const TaskDefinition({
    required this.id,
    required this.name,
    this.rate,
    this.targetId,
  });

  static const int vndId = 1;

  final int id;
  final String name;
  final ExactValue? rate;
  final int? targetId;

  bool get isCurrency => id == vndId;

  TaskDefinition copyWithRule(ExactValue rate, int targetId) =>
      TaskDefinition(id: id, name: name, rate: rate, targetId: targetId);
}

final class TaskValidationException implements Exception {
  const TaskValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}
