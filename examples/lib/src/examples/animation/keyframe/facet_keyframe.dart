import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Align, Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

typedef _Row = Map<String, Object?>;

const _industries = ['Manufacturing', 'Construction', 'Finance', 'Agriculture'];
const _dateScaleId = 'facet-date';
const _colorScaleId = 'facet-color';
const _labelStyle = LabelStyle(
  textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 11, color: Color(0xff667085)),
);

final _data = AssetDataProvider(
  asset: 'assets/data/alipay/7fbb7084-cf34-4e7c-91b3-09e4748dc5e9.json',
  useJson: true,
);

final _option = _buildFacetKeyframe();

final facetKeyframeExample = ExampleItem(
  "分面帧动画",
  'assets/previews/animation/keyframe/facet_keyframe.gif',
  sourceCode: exampleSources['animation/keyframe/facet_keyframe.dart']!,
  option: _option,
  builder: (_) => Chart(_option),
);

ChartOption _buildFacetKeyframe() {
  final coords = <Coord>[];
  final marks = <Mark>[];
  final frames = <TimingKeyframeItem>[];

  // 帧一：按行业分面的小多图，共享时间轴、各自独立计算 y 值域
  final facets = <FlexItem>[];
  for (var index = 0; index < _industries.length; index++) {
    final industry = _industries[index];
    final id = 'facet-$industry';
    coords.add(
      _facetCoord(id, industry, showXAxis: index == _industries.length - 1),
    );
    marks.add(
      _area(
        id: 'area-facet-$industry',
        coordId: id,
        transforms: [FilterMarkTransform((row) => row[Dim.style] == industry)],
      ),
    );
    facets.add(FlexItem(composition: CoordComposition(id)));
  }
  frames.add(
    TimingKeyframeItem(
      key: 'facet',
      composition: SpaceFlex(
        children: facets,
        direction: Direction.v,
        gap: 10,
      ),
    ),
  );

  // 帧二：堆叠面积图
  coords.add(_frameCoord('stack'));
  marks.add(
    _area(
      id: 'area-stack',
      coordId: 'stack',
      transforms: const [StackMarkTransform(reversed: true)],
    ),
  );
  frames.add(
    TimingKeyframeItem(
      key: 'stack',
      composition: CoordComposition('stack'),
    ),
  );

  // 帧三：叠加面积图，半透明填充便于比较各行业
  coords.add(_frameCoord('layer'));
  marks.add(_area(id: 'area-layer', coordId: 'layer', opacity: 0.8));
  frames.add(
    TimingKeyframeItem(
      key: 'layer',
      composition: CoordComposition('layer'),
    ),
  );

  return ChartOption(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
    legend: Legend(
      position: Position.top,
      align: Align.start,
      maxWidth: 720,
      valueTextStyle: (_, _) => _labelStyle,
    ),
    coord: coords,
    marks: marks,
    composition: TimingKeyframe(
      children: frames,
      direction: KeyframeDirection.alternate,
      iterationCount: 2,
      // 分面中的每个行业面积与整图中的同行业面积归入同一图层按行业匹配
      layerKeyOf: (frame, view, index) => 'industry-area',
      elementKeyOf: (frame, view, element) => _industryOf(element),
    ),
    toolTip: const Tooltip(),
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  );
}

AreaMark<_Row> _area({
  required String id,
  required String coordId,
  List<MarkTransform> transforms = const [],
  double opacity = 1,
}) {
  return AreaMark<_Row>(
    id: id,
    coordId: coordId,
    dataProvider: _data,
    transforms: transforms,
    animation: AnimationSpec.none,
    lineStyle: MonotoneXCurve(smooth: 0.4),
    encoders: [
      ..._areaEncoders(),
      // 显式零基线让叠加帧从零开始填充，堆叠帧会由 StackMarkTransform 覆写
      Encoder.valueOf(dim: Dim.y0, value: 0),
      Encoder.valueOf(dim: Dim.opacity, value: opacity),
    ],
  );
}

List<Encoder<_Row>> _areaEncoders() {
  return [
    Encoder.of(
      dim: Dim.x,
      fieldName: 'date',
      scaleId: _dateScaleId,
      scale: const ScaleSpec(
        type: ScaleType.time,
        start0: false,
        nice: false,
        splitCount: 5,
      ),
      accessor: (row, _) => DateTime.parse(row['date'] as String),
    ),
    yField('unemployed'),
    Encoder.of(
      dim: Dim.style,
      fieldName: 'industry',
      scaleId: _colorScaleId,
      scale: const ScaleSpec(domains: _industries),
      accessor: (row, _) => row['industry'],
    ),
    Encoder.of(
      dim: Dim.animationKey,
      accessor: (row, _) => '${row['industry']}-${row['date']}',
    ),
  ];
}

Cartesian _facetCoord(
  String id,
  String industry, {
  required bool showXAxis,
}) {
  return Cartesian(
    id: id,
    containLabel: true,
    // 隐藏上三行的 x 轴时补足高度，保证四行绘图区一样高
    padding: EdgeInsets.only(bottom: showXAxis ? 0 : 26),
    axisStyles: [
      if (showXAxis)
        AxisSpec.ofX(
          scaleId: _dateScaleId,
          label: AxisLabel(
            style: _labelStyle,
            hideOverLap: true,
            formatter: _yearFormatter,
          ),
        )
      else
        // 仍声明 scaleId，让上三行匹配到被禁用的 x 轴配置而不是回退到默认轴
        const AxisSpec.ofX(enable: false, scaleId: _dateScaleId),
      AxisSpec.ofY(
        label: AxisLabel(style: _labelStyle, formatter: _numberFormatter),
        title: AxisTitle.ofY(industry, labelStyle: _labelStyle),
        splitLine: const SplitLine(),
      ),
    ],
  );
}

Cartesian _frameCoord(String id) {
  return Cartesian(
    id: id,
    containLabel: true,
    axisStyles: [
      AxisSpec.ofX(
        scaleId: _dateScaleId,
        label: AxisLabel(
          style: _labelStyle,
          hideOverLap: true,
          formatter: _yearFormatter,
        ),
      ),
      AxisSpec.ofY(
        label: AxisLabel(style: _labelStyle, formatter: _numberFormatter),
        title: AxisTitle.ofY('unemployed', labelStyle: _labelStyle),
        splitLine: const SplitLine(),
      ),
    ],
  );
}

String _yearFormatter(Object? value) {
  return value is DateTime ? '${value.year}' : '$value';
}

String _numberFormatter(Object? value) {
  if (value is! num) {
    return '$value';
  }
  return value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);
}

Object _industryOf(MarkElement element) {
  final leaf = element is LeafElement
      ? element
      : (element as ElementGroup).elementList.first;
  return leaf.datum.rowDimData(Dim.style)!;
}
