import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

///仅根据首尾字符判断是否可能是 JSON，不做内容解析
bool looksLikeJsonString(String text) {
  final s = text.trim();
  if (s.isEmpty) return false;
  return (s.startsWith('{') && s.endsWith('}')) || (s.startsWith('[') && s.endsWith(']'));
}

bool isJsonString(String text) {
  final s = text.trim();
  if (!looksLikeJsonString(s)) return false;

  try {
    jsonDecode(s);
    return true;
  } catch (_) {
    return false;
  }
}

bool isLikelyCsvString(String text, [List<String> delimiter = const [',', ';']]) {
  final s = text.trim();
  if (s.isEmpty) return false;

  final lines = s.split(RegExp(r'\r?\n')).where((e) => e.trim().isNotEmpty).toList();

  for (final sep in delimiter) {
    final c1 = _splitCsvLine(lines[0], sep).length;
    if (c1 <= 1) {
      continue;
    }

    if (lines.length < 2) {
      if (c1 >= 2) {
        return true;
      }
      continue;
    }
    final c2 = _splitCsvLine(lines[1], sep).length;
    if (c1 == c2) {
      return true;
    }
  }

  return false;
}

List<String> _splitCsvLine(String line, String sep) => line.split(sep);

TextSize measureTextSize(String text, num fontSize, FontWeight fontWeight, [String? fontFamily]) {
  var style = TextStyle(fontSize: fontSize.toDouble(), fontWeight: fontWeight, fontFamily: fontFamily);
  var textPainter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  );
  textPainter.layout();
  var w = textPainter.width;
  var h = textPainter.height;
  final metrics = textPainter.computeLineMetrics();
  final ascent = metrics.isEmpty ? 0.0 : metrics.first.ascent;
  final descent = metrics.isEmpty ? 0.0 : metrics.first.descent;
  textPainter.dispose();
  return TextSize(w, h, ascent, descent);
}
