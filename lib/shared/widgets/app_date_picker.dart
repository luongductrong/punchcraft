import 'package:material_ui/material_ui.dart';

Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  required String helpText,
}) => showDialog<DateTime>(
  context: context,
  builder: (context) => DatePickerDialog(
    initialDate: initialDate,
    firstDate: firstDate,
    lastDate: lastDate,
    helpText: helpText,
    insetPadding:
        DialogTheme.of(context).insetPadding ??
        const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
  ),
);
