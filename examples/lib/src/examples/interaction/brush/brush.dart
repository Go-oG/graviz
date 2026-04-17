import 'package:material_ui/material_ui.dart' hide Align, Tooltip;
import 'package:graviz/graviz.dart' hide Stack;

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final brushExample = ExampleItem.of(
  '刷选',
  'assets/previews/interaction/brush/brush.gif',
  sourceCode: exampleSources['interaction/brush/brush.dart']!,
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
  PaintStyle.fill(fillColor: Color(0xC9368AFF)),
  PaintStyle.fill(fillColor: Color(0xC944CCCD)),
];

class _Example extends StatefulWidget {
  const _Example();
  @override
  State<_Example> createState() => _ExampleState();
}

class _ExampleState extends State<_Example> {
  final _report = ValueNotifier<({Rect rect, List<String> rows})?>(null);
  late final _option = _build();

  ChartOption _build() {
    final mark = PointMark<Map<String, Object?>>(
      animation: AnimationSpec.none,
      stateResolver: (states) =>
          states?.contains(NodeState.inactive) == true ? const TintFilter(Color(0xFF999999)) : null,
      dataProvider: AssetDataProvider(asset: 'assets/data/alipay/scatter.json'),
      encoders: [
        xField('weight', scale: const ScaleSpec(start0: false, nice: false)),
        yField('height', scale: const ScaleSpec(start0: false, nice: false, splitCount: 7)),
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
              title: AxisTitle('weight', align: Align.center),
              splitLine: SplitLine(dash: [2, 5]),
            ),
            AxisSpec.ofY(
              title: AxisTitle.ofY('height'),
              splitLine: SplitLine(dash: [2, 5]),
            ),
          ],
        ),
      ],
      interactions: [_BrushReport(_report, mark)],
    );
  }

  @override
  void dispose() {
    _report.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFFFFFFFF),
    child: LayoutBuilder(
      builder: (context, constraints) => Stack(
        fit: StackFit.expand,
        children: [
          Chart(_option),
          ValueListenableBuilder(
            valueListenable: _report,
            builder: (context, result, _) {
              if (result == null) return const SizedBox.shrink();
              return Positioned(
                left: (result.rect.right + 26).clamp(
                  0.0,
                  (constraints.maxWidth - 170).clamp(0.0, double.infinity),
                ),
                top: (result.rect.center.dy + 20).clamp(
                  0.0,
                  (constraints.maxHeight - 112).clamp(0.0, double.infinity),
                ),
                child: IgnorePointer(
                  child: Container(
                    width: 164,
                    constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.45),
                    padding: const EdgeInsets.all(8),
                    color: const Color(0xEBECECEC),
                    child: SingleChildScrollView(
                      child: Text(
                        ['Select a node:', for (final row in result.rows) '  • $row'].join('\n'),
                        style: const TextStyle(color: Color(0xFF282828), fontSize: 13),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
}

class _BrushReport extends BrushHighlightInteraction {
  _BrushReport(this.report, this.mark) : super(brush: _brush);

  final ValueNotifier<({Rect rect, List<String> rows})?> report;
  final Mark mark;

  @override
  void didEndBrush(Context context, CoordView coord, Rect rect) {
    super.didEndBrush(context, coord, rect);
    final view = context.viewManager.markViewMap[mark];
    final rows = <String>[];
    for (final point in (view?.getAllElements() ?? const []).whereType<LeafElement>()) {
      if (!point.containsState(NodeState.active)) continue;
      final row = point.datum.origin as Map<String, Object?>;
      rows.add("x:${row['weight']},y:${row['height']}");
    }
    report.value = (rect: rect, rows: rows);
  }

  @override
  void didStartBrush(Context context, CoordView coord, Rect? rect) {
    super.didStartBrush(context, coord, rect);
    report.value = null;
  }

  @override
  void didRemoveBrush(Context? context, CoordView? coord, bool emit) {
    super.didRemoveBrush(context, coord, emit);
    if (context?.isDisposed == false) report.value = null;
  }
}
