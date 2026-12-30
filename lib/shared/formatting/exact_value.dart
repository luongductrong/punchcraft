import '../l10n/app_strings.dart';

/// A reduced fraction used for quantities and conversion rates.
final class ExactValue {
  ExactValue._(this.numerator, this.denominator);

  factory ExactValue._reduced(BigInt numerator, BigInt denominator) {
    if (denominator == BigInt.zero) {
      throw const FormatException(AppStrings.zeroDenominator);
    }
    if (denominator.isNegative) {
      numerator = -numerator;
      denominator = -denominator;
    }
    final divisor = numerator.gcd(denominator);
    return ExactValue._(numerator ~/ divisor, denominator ~/ divisor);
  }

  factory ExactValue.parse(String input) {
    final text = input.trim();
    final fraction = _fractionPattern.firstMatch(text);
    if (fraction != null) {
      return ExactValue._reduced(
        BigInt.parse(fraction[1]!),
        BigInt.parse(fraction[2]!),
      );
    }

    final decimal = _decimalPattern.firstMatch(text);
    if (decimal == null) {
      throw const FormatException(AppStrings.invalidNumber);
    }
    final digits = decimal[3] ?? '';
    return ExactValue._reduced(
      BigInt.parse('${decimal[1]}${decimal[2]}$digits'),
      BigInt.from(10).pow(digits.length),
    );
  }

  static final _fractionPattern = RegExp(r'^([+-]?\d+)\s*/\s*([+-]?\d+)$');
  static final _decimalPattern = RegExp(r'^([+-]?)(\d+)(?:[.,](\d+))?$');

  final BigInt numerator;
  final BigInt denominator;

  bool get isPositive => numerator > BigInt.zero;

  bool get isFiniteDecimal {
    var remainder = denominator;
    for (final factor in [BigInt.two, BigInt.from(5)]) {
      while (remainder % factor == BigInt.zero) {
        remainder ~/= factor;
      }
    }
    return remainder == BigInt.one;
  }

  ExactValue operator *(ExactValue other) => ExactValue._reduced(
    numerator * other.numerator,
    denominator * other.denominator,
  );

  ExactValue operator +(ExactValue other) => ExactValue._reduced(
    numerator * other.denominator + other.numerator * denominator,
    denominator * other.denominator,
  );

  BigInt round() {
    final rounded =
        (numerator.abs() * BigInt.two + denominator) ~/
        (denominator * BigInt.two);
    return numerator.isNegative ? -rounded : rounded;
  }

  @override
  String toString() {
    if (denominator == BigInt.one) return numerator.toString();
    if (!isFiniteDecimal) return '$numerator/$denominator';

    final absolute = numerator.abs();
    final sign = numerator.isNegative ? '-' : '';
    final result = StringBuffer('$sign${absolute ~/ denominator},');
    var remainder = absolute % denominator;
    while (remainder != BigInt.zero) {
      remainder *= BigInt.from(10);
      result.write(remainder ~/ denominator);
      remainder %= denominator;
    }
    return result.toString();
  }
}
