import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

///动态文本
///只接受String、TextSpan、
class DynamicText {
  static final DynamicText empty = DynamicText('');
  final dynamic text;

  DynamicText(this.text) {
    if (text is! String && text is! TextSpan) {
      throw ChartError('只能是 String、TextSpan');
    }
  }

  DynamicText.fromString(String s) : text = s;

  DynamicText.fromTextSpan(TextSpan t) : text = t;

  bool get isString => text is String;

  bool get isTextSpan => text is TextSpan;

  bool get isParagraph => text is Paragraph;

  bool get isEmpty {
    if (isString) {
      return (text as String).isEmpty;
    }
    if (isTextSpan) {
      return (text as TextSpan).text?.isEmpty ?? true;
    }
    return false;
  }

  bool get isNotEmpty {
    return !isEmpty;
  }

  int get length {
    if (isString) {
      return (text as String).length;
    }
    if (isTextSpan) {
      return (text as TextSpan).text?.length ?? 0;
    }
    Paragraph p = text as Paragraph;
    p.layout(const ParagraphConstraints(width: double.infinity));
    return p.width.toInt();
  }

  static const TextStyle _textStyle = TextStyle(fontSize: 15);

  Size getTextSize([TextStyle? style]) {
    var ts = style ?? _textStyle;
    if (isString) {
      TextPainter painter = ts.toPainter(text as String);
      painter.layout(maxWidth: double.infinity);
      final size = painter.size;
      painter.dispose();
      return size;
    }
    if (isTextSpan) {
      TextPainter painter = TextPainter(text: text as TextSpan, textAlign: TextAlign.center);
      painter.layout(maxWidth: double.infinity);
      final size = painter.size;
      painter.dispose();
      return size;
    }
    return Size.zero;
  }

  @override
  String toString() {
    return '$text';
  }

  static Widget toWidget(Object text, TextStyle style, {int? maxLines}) {
    if (text is String) {
      return Text(
        text,
        style: style,
        maxLines: maxLines,
      );
    }
    if (text is TextSpan) {
      return Text.rich(text);
    }
    throw UnimplementedError();
  }
}

String getText(dynamic data) {
  if (data is String) {
    return data;
  }

  if (data is num) {
    return formatNumber(data, 1);
  }
  if (data is DateTime) {
    return data.toString();
  }
  throw ChartError("only support String num DateTime");
}

String formatNumber(num number, [int fractionDigits = 2]) {
  String s = number.toStringAsFixed(fractionDigits);
  int index = s.indexOf('.');
  if (index == -1) {
    return s;
  }

  while (s.isNotEmpty) {
    if (s.endsWith('0')) {
      s = s.substring(0, s.length - 1);
    } else if (s.endsWith('.')) {
      s = s.substring(0, s.length - 1);
      break;
    } else {
      break;
    }
  }
  if (s.isEmpty) {
    return '0';
  }
  return s;
}
