import 'package:equatable/equatable.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

class ChartTitle extends Equatable {
  final bool show;
  final Align align;
  final Offset offset;
  final EdgeInsets margin;

  final String text;
  final String subText;
  final double gap;
  final bool triggerEvent;
  final Align textAlign;
  final Align textVerticalAlign;
  final EdgeInsets padding;
  final LabelStyle textStyle;
  final LabelStyle subTextStyle;
  final Decoration decoration;

  const ChartTitle({
    this.show = false,
    this.align = Align.center,
    this.offset = Offset.zero,
    this.margin = const EdgeInsets.all(0),
    this.text = '',
    this.subText = '',
    this.gap = 10,
    this.triggerEvent = false,
    this.textAlign = Align.center,
    this.textVerticalAlign = Align.center,
    this.padding = const EdgeInsets.all(5),
    this.textStyle = const LabelStyle(),
    this.subTextStyle = const LabelStyle(),
    this.decoration = const BoxDecoration(),
  });

  @override
  List<Object?> get props => [
    show,
    align,
    offset,
    margin,
    text,
    subText,
    gap,
    triggerEvent,
    textAlign,
    textVerticalAlign,
    padding,
    textStyle,
    subTextStyle,
    decoration,
  ];
}
