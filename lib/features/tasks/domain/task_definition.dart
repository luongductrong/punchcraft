import '../../../shared/formatting/exact_value.dart';
import '../../../shared/l10n/app_strings.dart';

final class TaskDefinition {
  const TaskDefinition({
    required this.id,
    required this.name,
    this.unit,
    this.rate,
    this.targetId,
  });

  static const int vndId = 1;

  final int id;
  final String name;
  final String? unit;
  final ExactValue? rate;
  final int? targetId;

  bool get isCurrency => id == vndId;

  TaskDefinition copyWithRule(ExactValue rate, int targetId) => TaskDefinition(
    id: id,
    name: name,
    unit: unit,
    rate: rate,
    targetId: targetId,
  );
}

final _unitWhitespace = RegExp(r'\s', unicode: true);

String? validateTaskUnit(String? unit) =>
    unit != null && _unitWhitespace.hasMatch(unit)
    ? AppStrings.invalidTaskUnit
    : null;

final class TaskValidationException implements Exception {
  const TaskValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}
