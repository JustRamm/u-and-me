import 'package:flutter/services.dart';

/// Automatically capitalizes the first letter of a message and the first
/// letter following sentence-ending punctuation (`.`, `!`, `?`) or newlines.
class SentenceCapitalizationFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty || text.length <= oldValue.text.length) {
      return newValue;
    }

    final cursor = newValue.selection.baseOffset;
    if (cursor <= 0 || cursor > text.length) {
      return newValue;
    }

    final idx = cursor - 1;
    final ch = text[idx];
    if (ch.toLowerCase() == ch.toUpperCase() || ch == ch.toUpperCase()) {
      return newValue;
    }

    bool shouldCapitalize = idx == 0;
    if (!shouldCapitalize) {
      final before = text.substring(0, idx);
      if (RegExp(r'(?:[.!?]\s+|\n)$').hasMatch(before)) {
        shouldCapitalize = true;
      }
    }

    if (!shouldCapitalize) {
      return newValue;
    }

    final updated =
        text.substring(0, idx) + ch.toUpperCase() + text.substring(idx + 1);
    return newValue.copyWith(text: updated);
  }
}
