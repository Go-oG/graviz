import 'dart:ui' show Color;

import 'package:equatable/equatable.dart';
import 'package:graviz/graviz.dart';

///引导线
class GuideLine extends Equatable {
  final bool show;
  final num length;
  final PaintStyle style;
  final List<num> gap; //线和文字之间的距离

  const GuideLine({
    this.show = true,
    this.length = 16,
    this.style = const PaintStyle(strokeColor: Color(0x00000000)),
    this.gap = const [4, 0],
  });

  GuideLine copyWith({bool? show, double? length, PaintStyle? style, List<num>? gap}) {
    return GuideLine(
      show: show ?? this.show,
      length: length ?? this.length,
      style: style ?? this.style,
      gap: gap ?? this.gap,
    );
  }

  @override
  List<Object?> get props => [show, length, style, gap];
}
