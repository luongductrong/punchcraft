import '../../../shared/formatting/exact_value.dart';

class PayrollGroup {
  const PayrollGroup({
    required this.name,
    required this.amount,
    required this.quantity,
    this.unit,
  });

  final String name;
  final ExactValue quantity;
  final String? unit;

  /// Whole Vietnamese đồng.
  final BigInt amount;
}

class PayrollTotals {
  const PayrollTotals({required this.total, required this.groups});

  /// Whole Vietnamese đồng.
  final BigInt total;
  final List<PayrollGroup> groups;
}
