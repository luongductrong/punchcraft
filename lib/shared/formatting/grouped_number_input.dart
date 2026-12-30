import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import 'display_format.dart';
import 'exact_value.dart';

final _decimalDraft = RegExp(r'^[+-]?\d*(?:,\d*)?$');
final _fractionDraft = RegExp(r'^[+-]?\d*/[+-]?\d*$');
final _decimalWithDot = RegExp(r'^[+-]?\d*\.\d*$');
final _slashWhitespace = RegExp(r'\s*/\s*');
final _displaySeparators = RegExp(r'[.\s]');

ExactValue parseGroupedNumber(String input) {
  final text = _trimNumber(input);
  final raw = text.replaceAll('.', '');
  if (text.contains('.') && groupNumberDigits(raw) != text) {
    throw const FormatException(AppStrings.invalidThousandsSeparator);
  }
  return ExactValue.parse(raw);
}

String _trimNumber(String text) =>
    text.trim().replaceAll(_slashWhitespace, '/');

class GroupedNumberInputFormatter extends TextInputFormatter {
  const GroupedNumberInputFormatter({this.allowFraction = false});

  final bool allowFraction;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!newValue.composing.isCollapsed) return newValue;

    final text = _normalizeInsertedDot(oldValue, newValue);
    if (text == null) return oldValue;
    final raw = _trimNumber(text.replaceAll('.', ''));
    if (!_decimalDraft.hasMatch(raw) &&
        !(allowFraction && _fractionDraft.hasMatch(raw))) {
      return oldValue;
    }

    final grouped = groupNumberDigits(raw);
    if (grouped == newValue.text) return newValue;

    // Count digits and meaningful punctuation so inserting dots keeps the caret.
    int groupedOffset(int offset) {
      if (offset < 0) return offset;
      var remaining = text
          .substring(0, offset)
          .replaceAll(_displaySeparators, '')
          .length;
      var index = 0;
      while (index < grouped.length && remaining > 0) {
        if (grouped[index] != '.') remaining--;
        index++;
      }
      return index;
    }

    return TextEditingValue(
      text: grouped,
      selection: newValue.selection.copyWith(
        baseOffset: groupedOffset(newValue.selection.baseOffset),
        extentOffset: groupedOffset(newValue.selection.extentOffset),
      ),
    );
  }
}

String? _normalizeInsertedDot(
  TextEditingValue oldValue,
  TextEditingValue newValue,
) {
  final text = newValue.text;
  if (!newValue.selection.isCollapsed) return text;
  final replaced = oldValue.selection.isValid
      ? oldValue.selection
      : TextSelection(baseOffset: 0, extentOffset: oldValue.text.length);
  final start = replaced.start;
  final end = newValue.selection.extentOffset;
  if (end <= start ||
      !text.startsWith(oldValue.text.substring(0, start)) ||
      text.substring(end) != oldValue.text.substring(replaced.end)) {
    return text;
  }

  // Only new dots may be decimal points. Existing dots are our own grouping.
  final inserted = _trimNumber(text.substring(start, end));
  if (!inserted.contains('.') ||
      groupNumberDigits(inserted.replaceAll('.', '')) == inserted) {
    return text;
  }
  if (!_decimalWithDot.hasMatch(inserted)) return null;
  return text.replaceRange(
    start,
    end,
    text.substring(start, end).replaceFirst('.', ','),
  );
}
