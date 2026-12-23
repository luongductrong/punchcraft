class PayrollGroup {
  const PayrollGroup({required this.name, required this.amount});

  final String name;

  /// Whole Vietnamese đồng.
  final BigInt amount;
}

class PayrollTotals {
  const PayrollTotals({required this.total, required this.groups});

  /// Whole Vietnamese đồng.
  final BigInt total;
  final List<PayrollGroup> groups;
}
