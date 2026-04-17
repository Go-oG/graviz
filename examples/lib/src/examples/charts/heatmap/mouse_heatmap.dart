import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'heatmap_layer.dart';

final mouseHeatmapExample = ExampleItem.of(
  '鼠标热力图',
  'assets/previews/charts/heatmap/mouse_heatmap.jpg',
  sourceCode: exampleSources['charts/heatmap/mouse_heatmap.dart']!,
  builder: (_) => const _MouseHeatmap(),
);

class _MouseHeatmap extends StatefulWidget {
  const _MouseHeatmap();

  @override
  State<_MouseHeatmap> createState() => _MouseHeatmapState();
}

class _MouseHeatmapState extends State<_MouseHeatmap> {
  // 初始轨迹展示热力效果，随后逐步被新的指针采样替换。
  final _samples = ConstDataProvider<Map<String, Object?>>([
    for (final (x, y, weight) in _initialTrace) {'x': x * 1.5, 'y': y, 'weight': weight},
  ], mergeDuration: const Duration(milliseconds: 40));

  late final _option = ChartOption(
    coord: [CustomCoord(id: 'mouse-heatmap')],
    legend: const Legend(show: false),
    toolTip: null,
    marks: [
      heatmapLayer(
        source: _samples,
        coordId: 'mouse-heatmap',
        density: const KdeDensityTransform(
          fields: ['x', 'y'],
          weightField: 'weight',
          extent: [
            [0, 1.5],
            [0, 1],
          ],
          steps: heatmapResolution,
          bandwidth: 0.041,
        ),
        peakFraction: 0.70,
      ),
    ],
    interactions: [_CollectPointerSamples(_samples)],
  );

  @override
  Widget build(BuildContext context) => Chart(_option);

  @override
  void dispose() {
    _samples.dispose();
    super.dispose();
  }
}

class _CollectPointerSamples extends Interaction {
  final ConstDataProvider<Map<String, Object?>> samples;
  Offset? _last;

  _CollectPointerSamples(this.samples) : super(events: [TriggerEvent.hover, TriggerEvent.point]);

  @override
  void onHoverStart(Context c, GestureEvent event) => _collect(c, event.position);

  @override
  void onHoverUpdate(Context c, GestureEvent event) => _collect(c, event.position);

  @override
  void onPoint(Context c, PointerEvent event) {
    if (event is PointerDownEvent || event is PointerMoveEvent) {
      _collect(c, event.localPosition);
    }
  }

  void _collect(Context context, Offset position) {
    final coord = searchCoords(context, position).firstOrNull;
    if (coord == null || coord.windowBox.isEmpty) return;
    final plot = coord.windowBox;
    final local = coord.globalToLocal(position, includeScroll: false) - plot.topLeft;
    final sample = Offset(local.dx / plot.width * 1.5, 1 - local.dy / plot.height);
    if (_last case final previous? when (sample - previous).distanceSquared < 0.0001) return;
    _last = sample;

    if (samples.length >= 180) samples.removeAt(0);
    samples.add({'x': sample.dx, 'y': sample.dy, 'weight': 1});
  }
}

// 归一化位置与停留权重。
const _initialTrace = [
  (0.24, 0.77, 7),
  (0.25, 0.80, 4),
  (0.23, 0.72, 3),
  (0.20, 0.65, 2),
  (0.22, 0.54, 4),
  (0.32, 0.42, 2),
  (0.35, 0.65, 1),
  (0.43, 0.51, 7),
  (0.47, 0.50, 9),
  (0.53, 0.47, 10),
  (0.58, 0.43, 8),
  (0.46, 0.37, 2),
  (0.45, 0.31, 2),
  (0.47, 0.24, 4),
  (0.42, 0.19, 3),
  (0.39, 0.18, 3),
  (0.36, 0.24, 1),
  (0.55, 0.70, 5),
  (0.47, 0.71, 1),
  (0.66, 0.51, 5),
  (0.77, 0.54, 3),
  (0.74, 0.74, 3),
  (0.74, 0.79, 5),
  (0.83, 0.80, 6),
  (0.65, 0.85, 1),
  (0.86, 0.53, 1),
  (0.95, 0.54, 1),
];
