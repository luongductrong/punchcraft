/// A payroll period represented as a half-open range of civil dates.
class PayrollPeriod {
  const PayrollPeriod({required this.start, required this.endExclusive});

  final DateTime start;
  final DateTime endExclusive;

  DateTime get endInclusive =>
      DateTime(endExclusive.year, endExclusive.month, endExclusive.day - 1);

  /// Returns the period containing [date], clamping [startDay] to the last
  /// available day in each month.
  factory PayrollPeriod.containing(DateTime date, int startDay) {
    RangeError.checkValueInInterval(startDay, 1, 31);
    final currentStart = _startForMonth(date.year, date.month, startDay);
    final start = _civilDate(date).isBefore(currentStart)
        ? _startForMonth(date.year, date.month - 1, startDay)
        : currentStart;
    final nextMonth = DateTime(start.year, start.month + 1);
    return PayrollPeriod(
      start: start,
      endExclusive: _startForMonth(nextMonth.year, nextMonth.month, startDay),
    );
  }

  PayrollPeriod previous(int startDay) => PayrollPeriod.containing(
    DateTime(start.year, start.month, start.day - 1),
    startDay,
  );

  PayrollPeriod next(int startDay) =>
      PayrollPeriod.containing(endExclusive, startDay);

  static DateTime _startForMonth(int year, int month, int startDay) {
    final first = DateTime(year, month);
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(
      first.year,
      first.month,
      startDay.clamp(1, lastDay).toInt(),
    );
  }

  static DateTime _civilDate(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}
