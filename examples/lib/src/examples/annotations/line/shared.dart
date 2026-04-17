import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

const annotationColor = Color(0xfff4664a);

const annotationStyle = PaintStyle.stroke(strokeColor: annotationColor, strokeWidth: 2);

LineXMark<num> fixedLineX(num value, {List<double> dash = const [3, 3]}) {
  return LineXMark<num>(
    shapeBuilder: referenceLineShape,
    encoders: [
      Encoder.of(dim: Dim.x, accessor: (e, _) => e),
      Encoder.valueOf(
        dim: Dim.style,
        value: const PaintStyle.stroke(strokeColor: Color(0x73000000)),
      ),
    ],
    dataProvider: ConstDataProvider([value]),
    dash: dash,
  );
}

LineYMark<num> fixedLineY(num value, {List<double> dash = const [3, 3]}) {
  return LineYMark<num>(
    shapeBuilder: referenceLineShape,
    encoders: [
      Encoder.of(dim: Dim.y, accessor: (e, _) => e),
      Encoder.valueOf(
        dim: Dim.style,
        value: const PaintStyle.stroke(strokeColor: Color(0x73000000)),
      ),
    ],
    dataProvider: ConstDataProvider([value]),
    dash: dash,
  );
}

/// 标注线通过坐标系换算位置，与数据图元共用缩放和纵轴翻转
Shape referenceLineShape(MarkView view, ShapeSpec type, ShapeDesc desc) {
  final vertical = view.mark is LineXMark;
  final binding = vertical ? view.xBinding : view.yBinding;
  final datum = desc.datum;
  if (binding == null || datum == null) return EmptyShape();
  final position = PositionPicker.pick(
    datum,
    view.scaleOf(view.mark, vertical ? Dim.x : Dim.y),
    isX: vertical,
  );
  if (position == null) return EmptyShape();
  final pixel = view.coord.pixelOf(binding, position);
  final rect = view.coord.paintBoundary?.asRect ?? Rect.fromLTWH(0, 0, view.width, view.height);
  final start = vertical ? Offset(pixel, rect.top) : Offset(rect.left, pixel);
  final end = vertical ? Offset(pixel, rect.bottom) : Offset(rect.right, pixel);
  if (view.mark.id == 'hazard-threshold') {
    return VectorShape(start: start, end: end, arrowSize: const Num.fixed(8), dash: desc.dash);
  }
  return LineShape(start, end, dash: desc.dash);
}

TextMark<num> lineText(
  String text,
  num value, {
  required bool vertical,
  Color color = const Color(0x73000000),
}) => TextMark<num>(
  encoders: [
    Encoder.of(dim: vertical ? Dim.x : Dim.y, accessor: (value, _) => value),
    Encoder.valueOf(dim: Dim.label, value: text),
  ],
  dataProvider: ConstDataProvider([value]),
  xFun: vertical ? null : (_, _) => const Num.percent(1),
  yFun: vertical ? (_, _) => Num.zero : null,
  align: (_, _) => vertical ? Alignment.topLeft : Alignment.bottomRight,
  offset: (_, _) => vertical ? const Offset(4, 4) : const Offset(-4, -4),
  style: (_, _) => LabelStyle(
    textStyle: TextStyle(fontFamily: 'NotoSansSC', color: color, fontSize: 11),
    decoration: BoxDecoration(
      color: color.withValues(alpha: color == annotationColor ? 0.25 : 0.15),
    ),
  ),
);
