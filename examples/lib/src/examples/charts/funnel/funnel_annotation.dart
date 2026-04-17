import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final funnelAnnotationExample = ExampleItem(
  '转化漏斗图',
  'assets/previews/charts/funnel/funnel_annotation.png',
  sourceCode: exampleSources['charts/funnel/funnel_annotation.dart']!,
  option: _funnelAnnotation(),
);

const _stages = <shared.FunnelStage>[
  (name: 'A', value: 12000),
  (name: 'B', value: 9800),
  (name: 'C', value: 6789),
  (name: 'D', value: 4569),
];

const _bandLabel = LabelStyle(
  textStyle: TextStyle(color: Color(0xFFFFFFFF), fontFamily: 'NotoSansSC', fontSize: 20),
);
const _caption = LabelStyle(
  textStyle: TextStyle(color: Color(0xFFABADB0), fontFamily: 'NotoSansSC', fontSize: 12),
);

ChartOption _funnelAnnotation() {
  final bands = shared.funnelBands(_stages);
  return shared.funnelChart(
    bands,
    stageCount: _stages.length,
    padding: const EdgeInsets.fromLTRB(39, 29, 26, 32),
    plot: _annotationPlot,
    showLegend: false,
    labels: shared.funnelLabels((band, _) => LabelItem('${band.name} ${band.value}', style: _bandLabel)),
    annotations: [_conversionMarks(bands)],
  );
}

Rect _annotationPlot(Size size) {
  final rightPadding = size.width < 400 ? 55.0 : 43.0;
  return Rect.fromLTRB(12, 0, math.max(12, size.width - rightPadding), size.height);
}

typedef _Conversion = ({int? afterStage, double rate});

double _lostPercent(int from, int to) => (from - to) / from * 100;

ShapeMark<_Conversion> _conversionMarks(List<shared.FunnelBand> bands) {
  final data = <_Conversion>[
    for (var i = 0; i < bands.length - 1; i++) (afterStage: i, rate: _lostPercent(bands[i].value, bands[i + 1].value)),
    (afterStage: null, rate: _lostPercent(bands.first.value, bands.last.value)),
  ];
  return ShapeMark<_Conversion>(
    dataProvider: ConstDataProvider(data),
    xFun: (_, _) => const Num.percent(0.5),
    yFun: (_, _) => const Num.percent(0.5),
    expectedStyleType: StyleType.side,
    animation: AnimationSpec.none,
    encoders: [
      Encoder.valueOf(
        dim: Dim.style,
        value: const PaintStyle.stroke(strokeColor: Color(0xFFC3C5C8), strokeWidth: 0.7),
      ),
    ],
    shapeBuilder: (view, _, desc) {
      final callout = desc.datum?.origin;
      return callout is _Conversion ? _conversionLine(callout, bands, view.size) : null;
    },
    label: DataLabel(
      position: (_) => LabelPosition.centerRight,
      text: (element) {
        final conversion = element is LeafElement ? element.datum.origin : null;
        if (conversion is! _Conversion) return null;
        final box = element.shape.boundary.asRect;
        final offsetX = conversion.afterStage == null ? 10 - box.width : 10.0;
        return LabelData([
          LabelItem('转换率', style: _caption, offset: Offset(offsetX, 0)),
          LabelItem(
            '${conversion.rate.toStringAsFixed(2)} %',
            style: shared.outsideLabelStyle,
            offset: Offset(offsetX, 15),
          ),
        ]);
      },
    ),
  );
}

Shape _conversionLine(_Conversion callout, List<shared.FunnelBand> bands, Size size) {
  final plot = _annotationPlot(size);
  final bandHeight = plot.height / bands.length;
  final index = callout.afterStage;
  if (index != null) {
    final edge = plot.left + plot.width * bands[index].bottomRight;
    final space = math.max(0, size.width - 58 - edge);
    final y = (index + 1) * bandHeight;
    return LineShape(Offset(edge + math.min(20, space * 0.4), y), Offset(edge + math.min(50, space), y));
  }

  final firstCenter = bandHeight / 2;
  final lastCenter = plot.bottom - bandHeight / 2;
  final lastLeft = plot.left + plot.width * bands.last.topLeft;
  return PathShape(
    Path()
      ..moveTo(plot.left, firstCenter)
      ..lineTo(0, firstCenter)
      ..lineTo(0, lastCenter)
      ..lineTo(math.max(plot.left, lastLeft - 20), lastCenter),
    false,
  );
}
