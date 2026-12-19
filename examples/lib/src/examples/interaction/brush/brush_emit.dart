import 'package:material_ui/material_ui.dart' hide Align, Tooltip;
import 'package:graviz/graviz.dart' hide Stack;

import '../../../model/base.dart';
import '../../source_code.g.dart';

final brushEmitExample = ExampleItem.of(
  '刷选事件',
  'assets/previews/interaction/brush/brush_emit.gif',
  sourceCode: exampleSources['interaction/brush/brush_emit.dart']!,
  builder: (_) => const _Example(),
);

const _brush = Brush(
  supportMulti: false,
  mode: BrushMode.x,
  strategy: BrushHitStrategy.center,
  selectedHandles: {BrushHitPart.left, BrushHitPart.right},
  style: PaintStyle.fill(fillColor: Color(0x3C555555)),
);

class _Example extends StatefulWidget {
  const _Example();
  @override
  State<_Example> createState() => _ExampleState();
}

class _ExampleState extends State<_Example> {
  final _report = ValueNotifier<({Rect rect, List<String> rows})?>(null);
  late final _option = _build();

  ChartOption _build() {
    final mark = LineMark<Map<String, Object?>>(
      animation: AnimationSpec.none,

      dataProvider: ConstDataProvider([
        for (final (i, day) in const [
          '04-23',
          '04-24',
          '04-25',
          '04-26',
          '04-29',
          '05-01',
          '05-02',
          '05-03',
          '05-04',
          '05-07',
        ].indexed)
          {
            'date': '2007-$day',
            'close': const [
              93.24,
              95.35,
              98.84,
              99.92,
              99.8,
              99.47,
              100.39,
              100.4,
              100.81,
              103.92,
            ][i],
          },
      ]),
      encoders: [
        xOf((row) => DateTime.parse(row['date'] as String), fieldName: 'date'),
        yField('close', scale: const ScaleSpec(domains: [92, 104], nice: false, splitCount: 6)),
        styleValue(const Color(0xFF398AF2)),
      ],
    );
    return ChartOption(
      padding: const EdgeInsets.fromLTRB(16, 14, 26, 16),

      marks: [mark],
      coord: [
        Cartesian(
          axisStyles: const [
            AxisSpec.ofX(splitLine: SplitLine(dash: [2, 5])),
            AxisSpec.ofY(
              title: AxisTitle.ofY('close'),
              splitLine: SplitLine(dash: [2, 5]),
            ),
          ],
        ),
      ],
      interactions: [
        BrushInteraction(
          brush: _brush,
          onBrushStart: (_) => _report.value = null,
          onBrushRemove: () => _report.value = null,
          onBrushEnd: (selection) {
            final rows = selection.datums.map((datum) {
              final row = datum.origin as Map<String, Object?>;
              return row['date'] as String;
            }).toList();
            _report.value = (rect: selection.globalRect, rows: rows);
          },
        ),
      ],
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
