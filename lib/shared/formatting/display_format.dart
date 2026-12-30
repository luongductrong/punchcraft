import '../l10n/app_strings.dart';
import 'exact_value.dart';

String formatVnd(BigInt amount) =>
    AppStrings.vndAmount(_groupThousands(amount.toString()));

String formatExactValue(ExactValue value) =>
    groupNumberDigits(value.toString());

/// Groups the integer parts of a number written with a decimal comma.
String groupNumberDigits(String text) {
  final decimalIndex = text.indexOf(',');
  if (decimalIndex >= 0) {
    final integer = _groupThousands(text.substring(0, decimalIndex));
    return '$integer${text.substring(decimalIndex)}';
  }
  return text.split('/').map(_groupThousands).join('/');
}

String formatQuantity(ExactValue quantity, String? unit) {
  final number = formatExactValue(quantity);
  return unit == null || unit.isEmpty ? number : '$number $unit';
}

String _groupThousands(String integer) {
  final firstDigit = integer.startsWith('-') || integer.startsWith('+') ? 1 : 0;
  final result = StringBuffer(integer.substring(0, firstDigit));
  for (var index = firstDigit; index < integer.length; index++) {
    if (index > firstDigit && (integer.length - index) % 3 == 0) {
      result.write('.');
    }
    result.write(integer[index]);
  }
  return result.toString();
}
