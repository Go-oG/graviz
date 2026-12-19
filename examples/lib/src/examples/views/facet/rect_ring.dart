import 'dart:math' as math;

import 'package:graviz/graviz.dart' hide Stack;
import 'package:material_ui/material_ui.dart' hide Align, Animation, Tooltip;

import '../../../model/base.dart';
import '../../source_code.g.dart';

final rectRingExample = ExampleItem.of(
  '系统监控',
  'assets/previews/views/facet/rect_ring.png',
  sourceCode: exampleSources['views/facet/rect_ring.dart']!,
  builder: (context) => const _Monitor(),
);

typedef _Metric = ({String name, int percent, Color color});

const _initial = <_Metric>[
  (name: 'CPU', percent: 27, color: Color(0xff5a84e2)),
  (name: '内存', percent: 81, color: Color(0xfffa3939)),
  (name: '硬盘', percent: 68, color: Color(0xfffdc02d)),
];
const _updated = <_Metric>[
  (name: 'CPU', percent: 50, color: Color(0xff5a84e2)),
  (name: '内存', percent: 70, color: Color(0xfffa3939)),
  (name: '硬盘', percent: 30, color: Color(0xfffdc02d)),
];

class _Monitor extends StatefulWidget {
  const _Monitor();

  @override
  State<_Monitor> createState() => _MonitorState();
}

class _MonitorState extends State<_Monitor> {
  final _data = ConstDataProvider(_initial);
  var _showUpdated = false;

  void _update() {
    _showUpdated = !_showUpdated;
    _data.setData(_showUpdated ? _updated : _initial);
  }

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: 2.65,
            child: LayoutBuilder(
              builder: (context, bounds) => Chart(_options(_data, bounds.maxWidth)),
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: TextButton(onPressed: _update, child: const Text('更新数据')),
        ),
      ],
    );
  }
}

ChartOption _options(ConstDataProvider<_Metric> data, double width) {
  final track = Theta(
    id: 'track',
    padding: EdgeInsets.zero,
    innerRadius: const Num.percent(.71),
    outerRadius: const Num.percent(.77),
  );
  final gauge = Theta(
    id: 'gauge',
    padding: EdgeInsets.zero,
    innerRadius: const Num.percent(.69),
    outerRadius: const Num.percent(.79),
  );
  const measure = ScaleSpec(domains: [0, 100], nice: false);
  return ChartOption(
    animation: AnimationSpec.none,
    padding: EdgeInsets.symmetric(horizontal: width * .016),
    legend: Legend.none,
    coord: [track, gauge],
    composition: FacetRect(
      fieldX: CompositionField('name', accessor: (data, _) => (data as _Metric).name),
      coord: [track.id, gauge.id],
    ),
    marks: [
      IntervalMark<_Metric>(
        coordId: track.id,
        dataProvider: data,
        encoders: [
          Encoder.valueOf(dim: Dim.y, value: 100, scale: measure),
          styleValue(const Color(0xffe8e8e8)),
        ],
      ),
      IntervalMark<_Metric>(
        id: 'usage',
        coordId: gauge.id,
        dataProvider: data,
        corner: const Corner.all(13),
        encoders: [
          yOf((row) => row.percent, fieldName: '已使用', scale: measure),
          styleOf((row) => PaintStyle.fill(
              fillColor: row.color,
              shadow: [
                BoxShadow(
                  color: row.color.withValues(alpha: .65),
                  blurRadius: math.max(4, width * .012),
                  spreadRadius: width * .0025,
                  offset: const Offset(-1, -1),
                ),
              ],
            )),
        ],
        tooltip: const Tooltip(
          item: FieldTooltipItemSpec(titleDim: Dim.y, valueDim: Dim.y),
        ),
      ),
      TextMark<_Metric>(
        coordId: gauge.id,
        dataProvider: data,
        encoders: [labelOf((row) => '${row.name} ${row.percent}%')],
        xFun: (_, _) => const Num.percent(.5),
        yFun: (_, _) => const Num.percent(.5),
        align: (_, _) => Alignment.center,
        style: (_, _) => LabelStyle(
          textStyle: TextStyle(
            color: const Color(0xff1d2129),
            fontFamily: 'NotoSansSC',
            fontSize: math.max(11, width * .022),
          ),
        ),
      ),
    ],
    interactions: [
      TooltipInteraction(
        shared: false,
        clickLock: true,
        filter: (item) => item.mark.id.startsWith('usage:'),
      ),
    ],
  );
}
