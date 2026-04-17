import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

IntervalMark<Map<String, Object?>> waterfallIntervals(
  DataProvider<Map<String, Object?>> dataProvider,
) {
  return IntervalMark<Map<String, Object?>>(
    encoders: [
      Encoder.of(dim: Dim.x, accessor: (e, _) => e['x']),
      Encoder.of(
        dim: Dim.y,
        accessor: (e, _) => [e['start'], e['end']],
        scale: const ScaleSpec(start0: true, nice: false),
      ),
      Encoder.of(dim: Dim.style, accessor: (e, _) => _styleFor(e['kind'])),
      Encoder.valueOf(dim: Dim.width, value: 24),
      Encoder.of(dim: Dim.label, accessor: (e, _) => e['value']),
    ],
    dataProvider: dataProvider,
    clip: false,
    tileCache: false,
    label: DataLabel(
      text: labelText,
      position: (e) => _isPositive(e) ? LabelPosition.top : LabelPosition.bottom,
      offset: (e) => Offset(0, _isPositive(e) ? -4 : 4),
      style: (_) => labelStyle,
    ),
  );
}

const labelStyle = LabelStyle(textStyle: TextStyle(color: Color(0xa6000000), fontSize: 10));

bool _isPositive(MarkElement element) =>
    ((element as LeafElement).datum.rowDimData(Dim.label) as num) > 0;

LabelData labelText(MarkElement element) =>
    LabelData([LabelItem(_formatSi((element as LeafElement).datum.rowDimData(Dim.label)))]);

String _formatSi(Object? value) => const NumberFormatter(
  fractionDigits: 5,
  grouping: false,
).format(value as num).replaceAll('K', 'k').replaceAll('-', '−');

Cartesian waterfallCoord({bool rotateLabels = false}) {
  return Cartesian(
    axisStyles: [
      AxisSpec.ofX(label: AxisLabel(interval: 0, rotate: Angle.degrees(rotateLabels ? -90 : 0))),
      AxisSpec.ofY(
        title: const AxisTitle.ofY(
          'value',
          labelStyle: LabelStyle(textStyle: TextStyle(fontSize: 12)),
        ),
        label: AxisLabel(formatter: _formatSi),
        splitLine: const SplitLine(dash: [3, 4]),
      ),
    ],
  );
}

Tooltip waterfallTooltip() {
  return Tooltip(
    item: CallbackTooltipItemSpec((context, view, element, tooltip) {
      if (element is! LeafElement || element.mark is! IntervalMark) {
        return null;
      }
      final row = element.datum.origin as Map<String, Object?>;
      return TooltipItem(
        title: 'start / end',
        desc: '${_formatSi(row['start'])} / ${_formatSi(row['end'])}',
        value: [row['start'], row['end']],
        element: element,
        markIndex: element.datum.markIndex,
        shape: element.generateShapeType(),
        style: element.style,
        titleStyle: tooltip.getTitleStyle(context),
        descStyle: tooltip.getItemDescStyle(context),
      );
    }),
  );
}

List<Map<String, Object?>> buildLinks(List<Map<String, Object?>> data) {
  return [
    for (var i = 1; i < data.length; i++)
      {
        'from': data[i - 1]['x'],
        'to': data[i]['x'],
        'value': data[i]['kind'] == 'total' ? data[i]['end'] : data[i]['start'],
      },
  ];
}

PaintStyle _styleFor(Object? kind) {
  final color = switch (kind) {
    'positive' => const Color(0xff64b5f6),
    'negative' => const Color(0xffef6c00),
    _ => const Color(0xff96a6a6),
  };
  return PaintStyle(fillColor: color, strokeColor: const Color(0xff697474));
}
