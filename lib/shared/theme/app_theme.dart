import 'package:material_ui/material_ui.dart';

const _fallbackSeed = Color(0xFF28664A);
const _lightPayrollCutoff = Color(0xFFFF0000);
const _darkPayrollCutoff = Color(
  0xFFF6C6C6
);
const _todayTintOpacity = 0.08;

ThemeData buildAppTheme(Brightness brightness, {ColorScheme? systemColors}) {
  final colors =
      systemColors ??
      ColorScheme.fromSeed(seedColor: _fallbackSeed, brightness: brightness);

  return ThemeData(
    colorScheme: colors,
    extensions: [
      CalendarColors(
        today: colors.primary,
        todayBackground: Color.alphaBlend(
          colors.primary.withValues(alpha: _todayTintOpacity),
          colors.surface,
        ),
        payrollCutoff: brightness == Brightness.dark
            ? _darkPayrollCutoff
            : _lightPayrollCutoff,
      ),
    ],
    dialogTheme: const DialogThemeData(
      insetPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 24),
      constraints: BoxConstraints(minWidth: 336, maxWidth: 640),
    ),
  );
}

class CalendarColors extends ThemeExtension<CalendarColors> {
  const CalendarColors({
    required this.today,
    required this.todayBackground,
    required this.payrollCutoff,
  });

  final Color today;
  final Color todayBackground;
  final Color payrollCutoff;

  @override
  CalendarColors copyWith({
    Color? today,
    Color? todayBackground,
    Color? payrollCutoff,
  }) => CalendarColors(
    today: today ?? this.today,
    todayBackground: todayBackground ?? this.todayBackground,
    payrollCutoff: payrollCutoff ?? this.payrollCutoff,
  );

  @override
  CalendarColors lerp(CalendarColors? other, double t) {
    if (other == null) return this;
    return CalendarColors(
      today: Color.lerp(today, other.today, t)!,
      todayBackground: Color.lerp(todayBackground, other.todayBackground, t)!,
      payrollCutoff: Color.lerp(payrollCutoff, other.payrollCutoff, t)!,
    );
  }
}
