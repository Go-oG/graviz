import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

typedef _Stock = Map<String, Object?>;

const _symbols = ['AAPL', 'AMZN', 'IBM', 'MSFT'];
const _frames = [
  'facetLine',
  'facetArea',
  'stackArea',
  'layerArea',
  'streamgraph',
  'normalizeArea',
  'normalizeBar',
  'groupBar',
  'stackBar',
  'bar',
  'pie',
  'rose',
];
const _background = Color(0xff141414);
const _labelStyle = LabelStyle(
  textStyle: TextStyle(
    fontFamily: 'NotoSansSC',
    fontSize: 11,
    color: Color(0xffd1d5db),
  ),
);
final _data = AssetDataProvider(
  asset: 'assets/data/antv/stocks2.json',
  useJson: true,
);
final _option = _buildStocks();

final stocksKeyframeExample = ExampleItem(
  "混合帧动画",
  'assets/previews/animation/keyframe/stocks_keyframe.gif',
  sourceCode: exampleSources['animation/keyframe/stocks_keyframe.dart']!,
  option: _option,
  builder: (_) => ColoredBox(color: _background, child: Chart(_option)),
);

ChartOption _buildStocks() {
  final coords = <Coord>[];
  final marks = <Mark>[];
  final frames = <TimingKeyframeItem>[];

  for (final frame in _frames) {
    if (frame == 'facetLine' || frame == 'facetArea') {
      final facets = <FlexItem>[];
      for (final symbol in _symbols) {
        final id = '$frame-$symbol';
        coords.add(
          _cartesian(id, facet: symbol, sharedFacetScale: frame == 'facetLine'),
        );
        final filter = FilterMarkTransform((row) => row[Dim.style] == symbol);
        if (frame == 'facetArea') {
          marks.add(_area(id, filters: [filter]));
        }
        marks.add(
          LineMark<_Stock>(
            id: 'line-$id',
            coordId: id,
            dataProvider: _data,
            encoders: _timeEncoders(sharedFacetScale: frame == 'facetLine'),
            transforms: [filter],
            lineStyle: MonotoneXCurve(smooth: 0.4),
            animation: frame == 'facetLine'
                ? const AnimationSpec(
                    enter: AnimData(animation: PathInAnimation()),
                    update: null,
                    exit: null,
                  )
                : AnimationSpec.none,
          ),
        );
        facets.add(FlexItem(composition: CoordComposition(id)));
      }
      frames.add(
        TimingKeyframeItem(
          key: frame,
          composition: SpaceFlex(
            children: facets,
            direction: Direction.v,
            gap: 8,
          ),
        ),
      );
      continue;
    }

    if (frame == 'pie') {
      coords.add(
        Theta(
          id: frame,
          outerRadius: const Num.percent(0.9),
          axisStyles: const [
            AxisSpec.ofX(enable: false),
            AxisSpec.ofY(enable: false),
          ],
        ),
      );
    } else if (frame == 'rose') {
      coords.add(
        Polar(
          id: frame,
          outerRadius: const Num.percent(0.9),
          axisStyles: const [
            AxisSpec.ofX(label: AxisLabel(style: _labelStyle), tick: null),
            AxisSpec.ofY(enable: false),
          ],
        ),
      );
    } else {
      coords.add(
        _cartesian(
          frame,
          hideX: frame == 'groupBar' || frame == 'stackBar',
          percent: frame == 'normalizeArea' || frame == 'normalizeBar',
          compactNumbers: frame == 'bar',
        ),
      );
    }
    frames.add(
      TimingKeyframeItem(key: frame, composition: CoordComposition(frame)),
    );
    if ([
      'stackArea',
      'layerArea',
      'streamgraph',
      'normalizeArea',
    ].contains(frame)) {
      marks.add(
        _area(
          frame,
          opacity: frame == 'layerArea' ? 0.5 : 1,
          filters: [
            if (frame != 'layerArea') const StackMarkTransform(reversed: true),
            if (frame == 'streamgraph')
              const SymmetryTransform(groupBy: [Dim.x]),
            if (frame == 'normalizeArea') const NormalizeMarkTransform(),
          ],
        ),
      );
    } else {
      marks.add(_bars(frame));
    }
  }

  return ChartOption(
    theme: ChartTheme.dark.copyWith(
      background: _background,
      plotBackground: _background,
    ),
    padding: const EdgeInsets.fromLTRB(40, 12, 50, 50),
    toolTip: const Tooltip(decoration: BoxDecoration(color: Color(0xff333333))),
    legend: Legend(
      position: Position.bottom,
      valueTextStyle: (_, _) => _labelStyle,
    ),
    coord: coords,
    marks: marks,
    composition: TimingKeyframe(
      children: frames,
      // 折线保留单独图层，其余图形按股票代码跨类型匹配
      layerKeyOf: (frame, view, index) =>
          view.mark.id.startsWith('line-') ? 'line' : 'stocks',
      elementKeyOf: (frame, view, element) =>
          _isRecordFrame(frame.key) && element is LeafElement
          ? element.datum.animationKey!
          : _symbolOf(element),
      // 汇总柱拆成逐月记录，逐月记录在汇总阶段重新合并
      groupKeyOf: (frame, view, element) =>
          _isRecordFrame(frame.key) ? _symbolOf(element) : null,
    ),
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  );
}

AreaMark<_Stock> _area(
  String id, {
  List<MarkTransform> filters = const [],
  double opacity = 1,
}) => AreaMark<_Stock>(
  id: 'area-$id',
  coordId: id,
  dataProvider: _data,
  encoders: [
    ..._timeEncoders(),
    // 显式零基线使叠加面积图各自从零填充，堆叠变换会覆写这个基线
    Encoder.valueOf(dim: Dim.y0, value: 0),
    Encoder.valueOf(dim: Dim.opacity, value: opacity),
  ],
  transforms: filters,
  lineStyle: MonotoneXCurve(smooth: 0.4),
  animation: AnimationSpec.none,
);

IntervalMark<_Stock> _bars(String frame) {
  final record = _isRecordFrame(frame);
  final singleBand = frame == 'normalizeBar' || frame == 'pie';
  return IntervalMark<_Stock>(
    id: 'bar-$frame',
    coordId: frame,
    dataProvider: _data,
    animation: AnimationSpec.none,
    corner: frame == 'pie' || frame == 'rose'
        ? const Corner.all(10)
        : Corner.zero,
    encoders: [
      if (singleBand)
        Encoder.valueOf(
          dim: Dim.x,
          value: 'all',
          scale: const ScaleSpec(type: ScaleType.band, innerPadding: 0),
        )
      else
        xField(
          record ? 'date' : 'symbol',
          scale: ScaleSpec(
            type: ScaleType.band,
            innerPadding: frame == 'rose' ? 0 : 0.1,
            domains: record ? const [] : _symbols,
          ),
        ),
      yField(
        'price',
        scale: frame == 'normalizeBar'
            ? const ScaleSpec(domains: [0, 1], nice: false)
            : null,
      ),
      _colorEncoder(),
      Encoder.of(
        dim: Dim.animationKey,
        accessor: (row, _) => '${row['symbol']}-${row['date']}',
      ),
    ],
    transforms: [
      if (!record)
        GroupColorTransform(
          reducers: [ReducerItem.of(dim: Dim.y, reducer: Reducers.sum)],
        ),
      if (frame == 'normalizeBar') ...[
        const StackMarkTransform(reversed: true),
        const NormalizeMarkTransform(),
      ],
      if (frame == 'groupBar') const DodgeTransform(),
      if (frame == 'stackBar' || frame == 'pie') const StackMarkTransform(),
    ],
  );
}

List<Encoder<_Stock>> _timeEncoders({bool sharedFacetScale = false}) => [
  Encoder.of(
    dim: Dim.x,
    fieldName: 'date',
    accessor: (row, _) => _dateOf(row['date'] as String),
    scaleId: 'stock-date',
    scale: const ScaleSpec(
      type: ScaleType.time,
      start0: false,
      nice: false,
      splitCount: 5,
    ),
  ),
  yField(
    'price',
    scaleId: sharedFacetScale ? 'facet-line-price' : null,
    scale: const ScaleSpec(splitCount: 3),
  ),
  _colorEncoder(),
  Encoder.of(
    dim: Dim.animationKey,
    accessor: (row, _) => '${row['symbol']}-${row['date']}',
  ),
];

Encoder<_Stock> _colorEncoder() => Encoder.of(
  dim: Dim.style,
  fieldName: 'symbol',
  accessor: (row, _) => row['symbol'],
  scaleId: 'stock-color',
  scale: const ScaleSpec(domains: _symbols),
);

Cartesian _cartesian(
  String id, {
  String? facet,
  bool sharedFacetScale = false,
  bool hideX = false,
  bool percent = false,
  bool compactNumbers = false,
}) => Cartesian(
  id: id,
  containLabel: true,
  padding: EdgeInsets.zero,
  axisStyles: [
    AxisSpec.ofX(
      enable: !hideX,
      scaleId: id == 'bar' || id == 'normalizeBar' || _isRecordFrame(id)
          ? null
          : 'stock-date',
      label: AxisLabel(
        style: _labelStyle,
        hideOverLap: true,
        formatter: (value) => value is DateTime ? '${value.year}' : '$value',
      ),
    ),
    AxisSpec.ofY(
      scaleId: sharedFacetScale ? 'facet-line-price' : null,
      label: AxisLabel(
        style: _labelStyle,
        formatter: (value) {
          if (value is! num) return '$value';
          if (percent) return '${(value * 100).round()}%';
          if (compactNumbers && value.abs() >= 1000)
            return '${(value / 1000).toStringAsFixed(0)}k';
          return value == value.roundToDouble()
              ? value.toStringAsFixed(0)
              : value.toStringAsFixed(1);
        },
      ),
      title: facet == null
          ? null
          : AxisTitle.ofY(facet, labelStyle: _labelStyle),
      splitLine: const SplitLine(),
    ),
  ],
);

bool _isRecordFrame(Object key) => key == 'groupBar' || key == 'stackBar';

Object _symbolOf(MarkElement element) {
  final leaf = element is LeafElement
      ? element
      : (element as ElementGroup).elementList.first;
  return leaf.datum.rowDimData(Dim.style)!;
}

/// 原始月份为英文缩写，按月解析成真实时间，避免把日期当作无序类别
DateTime _dateOf(String text) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final parts = text.split(' ');
  return DateTime.utc(int.parse(parts[1]), months.indexOf(parts[0]) + 1);
}
