import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

const _background = Color(0xff141414);
const _palette = [
  Color(0xff5789ed),
  Color(0xff55ce9e),
  Color(0xff5a6a8b),
  Color(0xffeab416),
  Color(0xff695aee),
];
const _data = [
  {'id': 'c', 'value': 526},
  {'id': 'sass', 'value': 220},
  {'id': 'php', 'value': 325},
  {'id': 'elixir', 'value': 561},
  {'id': 'rust', 'value': 54},
];

final darkExample = ExampleItem(
  "暗色风格",
  'assets/previews/style/themes/dark.png',
  sourceCode: exampleSources['style/themes/dark.dart']!,
  option: ChartOption(
    theme: ChartTheme.dark.copyWith(
      background: _background,
      plotBackground: _background,
      palette: _palette,
    ),
    legend: const Legend(show: false),
    toolTip: const Tooltip(
      decoration: BoxDecoration(
        color: Color(0xff333333),
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
    ),
    coord: [_DarkPieTheta()],
    marks: [
      IntervalMark<Map<String, Object?>>(
        // 外侧标签超出扇区边界，关闭基于图元边界的瓦片缓存
        tileCache: false,
        clip: false,
        corner: const Corner.all(4),
        animation: const AnimationSpec(
          enter: AnimData(animation: WaveInAnimation(), duration: Duration(milliseconds: 1000)),
          update: null,
          exit: null,
        ),
        encoders: [
          Encoder.of(
            dim: Dim.y,
            fieldName: 'value',
            accessor: (datum, _) => datum['value'],
            scale: const ScaleSpec(nice: false),
          ),
          Encoder.of(
            dim: Dim.style,
            fieldName: 'id',
            accessor: (datum, _) => datum['id'],
            scale: ScaleSpec(
              ranges: [
                // 背景色描边在扇区边缘形成一像素的内缩留白
                for (final color in _palette)
                  PaintStyle(fillColor: color, strokeColor: _background, strokeWidth: 2),
              ],
            ),
          ),
        ],
        dataProvider: ConstDataProvider<Map<String, Object?>>(_data),
        transforms: [const StackMarkTransform()],
        label: DataLabel(
          position: (_) => LabelPosition.inside,
          ignoreViewportClip: true,
          text: (element) {
            if (element is! LeafElement) return null;
            final datum = element.datum.origin as Map<String, Object?>;
            return LabelData([LabelItem('${datum['value']}'), LabelItem('${datum['id']}')]);
          },
          style: (element) => LabelStyle(
            textStyle: TextStyle(
              fontFamily: 'NotoSansSC',
              color: Color(0xffadadad),
              fontSize: (element.coord!.width * 0.024).clamp(12.0, 22.0),
              fontWeight: FontWeight.bold,
            ),
          ),
          transform: const _DarkPieLabelTransform(),
        ),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  ),
);

/// 为外侧标签保留可见区域，避免按扇区范围过滤文字和引导线
class _DarkPieTheta extends Theta {
  _DarkPieTheta({super.id})
    : super(
        innerRadius: const Num.percent(0.25),
        outerRadius: const Num.percent(0.86),
        centerY: const Num.percent(0.52),
        startAngle: const Angle.degrees(-90),
        padding: const EdgeInsets.all(16),
      );

  @override
  CoordView<Coord> asCoordView(Context context) => _DarkPieThetaView(context, this);

  @override
  Coord copyWith({required String id}) => _DarkPieTheta(id: id);
}

class _DarkPieThetaView extends ThetaCoordView {
  _DarkPieThetaView(super.context, super.coord);

  @override
  Rect get visibleContentRect => super.visibleContentRect.inflate(48);

  @override
  Rect get contentClipRect => super.contentClipRect.inflate(48);
}

/// 分别布局扇区内的数值和外侧带引导线的类别标签
class _DarkPieLabelTransform extends LabelTransform {
  const _DarkPieLabelTransform();

  @override
  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport) {
    for (final element in elements) {
      final boundary = element.boundary;
      if (boundary is! PolarBoundary || element.labels.length != 2) continue;
      final angle = (boundary.startAngle + boundary.endAngle) / 2;
      final value = element.labels.first;
      value.update(
        style: value.labelStyle.copyWith(
          textStyle: value.labelStyle.textStyle.copyWith(color: const Color(0xff111827)),
        ),
        position: CoordUtil.circlePoint(
          (boundary.ir + boundary.or) / 2 + 14,
          angle,
          center: boundary.center,
        ),
        align: Alignment.center,
      );

      final name = element.labels.last;
      final right = angle.cos >= 0;
      final coord = element.coord!;
      final radialLength = (coord.height / 2 - boundary.or - 24).clamp(0.0, 16.0);
      final outsideLength = (coord.width / 2 - boundary.or - 40).clamp(0.0, coord.width / 2);
      final start = CoordUtil.circlePoint(boundary.or, angle, center: boundary.center);
      final turn = CoordUtil.circlePoint(
        boundary.or + radialLength,
        angle,
        center: boundary.center,
      );
      final end = Offset(
        boundary.center.dx + (right ? 1 : -1) * (boundary.or + outsideLength),
        turn.dy,
      );
      name.update(
        position: end + const Offset(0, -4),
        align: right ? Alignment.bottomRight : Alignment.bottomLeft,
      );
      name.updateLabelLine(
        style: const PaintStyle.stroke(strokeColor: Color(0xff7b7c7d)),
        path: Path()
          ..moveTo(start.dx, start.dy)
          ..lineTo(turn.dx, turn.dy)
          ..lineTo(end.dx, end.dy),
      );
    }
  }
}
