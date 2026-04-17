import 'package:material_ui/material_ui.dart' hide Align, Tooltip;
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final resetBrushFilterExample = ExampleItem.of(
  '重置刷选',
  'assets/previews/interaction/event/reset_brush_filter.webp',
  sourceCode: exampleSources['interaction/event/reset_brush_filter.dart']!,
  builder: (_) => const _Example(),
);

const _brush = Brush(
  supportMulti: false,
  mode: BrushMode.xy,
  strategy: BrushHitStrategy.center,
  selectedHandles: {},
  style: PaintStyle.fill(fillColor: Color(0x3C555555)),
);
const _styles = [
  PaintStyle.stroke(strokeColor: Color(0xFF368AFF), strokeWidth: 1),
  PaintStyle.stroke(strokeColor: Color(0xFF44CCCD), strokeWidth: 1),
];

class _Example extends StatefulWidget {
  const _Example();
  @override
  State<_Example> createState() => _ExampleState();
}

class _ExampleState extends State<_Example> {
  late final _option = _build();
  late final _brushInteraction = _ScatterFilter();

  ChartOption _build() {
    final mark = PointMark<Map<String, Object?>>(
      animation: AnimationSpec.none,

      dataProvider: AssetDataProvider(asset: 'assets/data/alipay/scatter.json'),
      encoders: [
        xField('height', scale: const ScaleSpec(domains: [140, 200], nice: false)),
        yField('weight', scale: const ScaleSpec(domains: [0, 150], nice: false, splitCount: 7)),
        styleField('gender', scale: const ScaleSpec(ranges: _styles)),
        Encoder.valueOf(dim: Dim.width, value: 6),
        Encoder.valueOf(dim: Dim.height, value: 6),
      ],
    );
    return ChartOption(
      padding: const EdgeInsets.fromLTRB(16, 14, 26, 16),
      legend: const Legend(icon: ShapeSpec.circle, margin: EdgeInsets.only(bottom: 12)),
      marks: [mark],
      coord: [
        Cartesian(
          axisStyles: const [
            AxisSpec.ofX(
              title: AxisTitle('height', align: Align.center),
              splitLine: SplitLine(dash: [2, 5]),
            ),
            AxisSpec.ofY(
              title: AxisTitle.ofY('weight'),
              splitLine: SplitLine(dash: [2, 5]),
            ),
          ],
        ),
      ],
      interactions: [_brushInteraction],
    );
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFFFFFFFF),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 12, top: 4),
          child: OutlinedButton(
            onPressed: () {
              _brushInteraction.removeBrush(c: _option.context);
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(52, 25),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(2)),
              ),
              foregroundColor: const Color(0xFF252525),
              backgroundColor: const Color(0xFFF2F2F2),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(fontSize: 12, fontFamily: 'NotoSansSC'),
            ),
            child: const Text('reset'),
          ),
        ),
        Expanded(child: Chart(_option)),
      ],
    ),
  );
}

class _ScatterFilter extends BrushFilterInteraction {
  _ScatterFilter() : super(brush: _brush);

  @override
  void didEndBrush(Context c, CoordView coord, Rect rect) {
    super.didEndBrush(c, coord, _dataRect(coord, rect));
  }

  @override
  void didSyncBrush(Context c, CoordView coord, Rect rect) {
    super.didSyncBrush(c, coord, _dataRect(coord, rect));
  }

  // 筛选使用从低到高的数值比例，选框则使用从上到下的屏幕位置。
  Rect _dataRect(CoordView coord, Rect rect) {
    final centerY = coord.globalOffset.dy + coord.windowBox.center.dy;
    return Rect.fromLTRB(rect.left, 2 * centerY - rect.bottom, rect.right, 2 * centerY - rect.top);
  }
}
