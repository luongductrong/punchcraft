import 'exact_value.dart';

String formatVnd(BigInt amount) {
  final digits = amount.abs().toString();
  final result = StringBuffer(amount.isNegative ? '-' : '');
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) {
      result.write('.');
    }
    result.write(digits[index]);
  }
  return '${result.toString()} đ';
}

String formatQuantity(ExactValue quantity, String? unit) =>
    unit == null || unit.isEmpty ? quantity.toString() : '$quantity $unit';
