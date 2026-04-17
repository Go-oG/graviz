import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:graviz/graviz.dart' hide Align, Stack, Tooltip;
import 'package:material_ui/material_ui.dart' hide Animation;

import '../../../model/base.dart';
import '../../source_code.g.dart';

final chartCaptureExample = ExampleItem.of(
  '图表截图',
  'assets/previews/interaction/other/chart_capture.png',
  sourceCode: exampleSources['interaction/other/chart_capture.dart']!,
  builder: (_) => const _ChartCaptureDemo(),
);

enum _CaptureMode {
  chart('整图'),
  region('指定矩形'),
  coord('指定 Coord'),
  mark('单个 Mark');

  const _CaptureMode(this.label);

  final String label;
}

const _coords = {'sales': '销售额', 'visits': '访问量'};
const _marks = {'sales-bars': '销售额 · 柱形', 'sales-target': '销售目标 · 折线', 'visits-line': '访问量 · 折线'};

typedef _Preview = ({Uint8List bytes, int width, int height, String label});

class _ChartCaptureDemo extends StatefulWidget {
  const _ChartCaptureDemo();

  @override
  State<_ChartCaptureDemo> createState() => _ChartCaptureDemoState();
}

class _ChartCaptureDemoState extends State<_ChartCaptureDemo> {
  final _controller = ChartController();
  final _chartKey = GlobalKey();
  late final _option = _buildChart();

  _CaptureMode _mode = _CaptureMode.chart;
  String _coordId = _coords.keys.first;
  String _markId = _marks.keys.first;
  bool _plotOnly = false;
  bool _capturing = false;
  Rect _selection = const Rect.fromLTRB(0.1, 0.12, 0.9, 0.48);
  Offset _dragStart = Offset.zero;
  _Preview? _preview;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Rect _region(Size size) => Rect.fromLTRB(
    _selection.left * size.width,
    _selection.top * size.height,
    _selection.right * size.width,
    _selection.bottom * size.height,
  );

  Offset _fraction(Offset point, Size size) =>
      Offset((point.dx / size.width).clamp(0.0, 1.0), (point.dy / size.height).clamp(0.0, 1.0));

  Future<void> _capturePng() async {
    if (_capturing) return;
    setState(() {
      _capturing = true;
      _error = null;
    });

    try {
      final label = switch (_mode) {
        _CaptureMode.chart || _CaptureMode.region => _mode.label,
        _CaptureMode.coord => '${_coords[_coordId]} · ${_plotOnly ? '仅绘图区' : 'Coord'}',
        _CaptureMode.mark => _marks[_markId]!,
      };
      const pixelRatio = 2.0;
      final bytes = await switch (_mode) {
        _CaptureMode.chart => _controller.capturePng(pixelRatio: pixelRatio),
        _CaptureMode.region => _controller.capturePng(
          region: _region(_chartKey.currentContext!.size!),
          pixelRatio: pixelRatio,
        ),
        _CaptureMode.coord => _controller.captureCoordPng(_coordId, plotOnly: _plotOnly, pixelRatio: pixelRatio),
        _CaptureMode.mark => _controller.captureMarkPng(_markId, pixelRatio: pixelRatio),
      };
      if (!mounted) return;

      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      try {
        final descriptor = await ui.ImageDescriptor.encoded(buffer);
        try {
          if (mounted) {
            setState(() {
              _preview = (bytes: bytes, width: descriptor.width, height: descriptor.height, label: label);
            });
          }
        } finally {
          descriptor.dispose();
        }
      } finally {
        buffer.dispose();
      }
    } catch (error) {
      if (mounted) setState(() => _error = '截图失败。$error');
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = _error;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('截图范围', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final mode in _CaptureMode.values)
                    ChoiceChip(
                      label: Text(mode.label),
                      selected: _mode == mode,
                      onSelected: _capturing
                          ? null
                          : (_) => setState(() {
                              _mode = mode;
                              _error = null;
                            }),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (_mode == _CaptureMode.coord) ...[
                    _targetDropdown('选择 Coord', _coords, _coordId, (id) => _coordId = id),
                    FilterChip(
                      label: const Text('仅绘图区'),
                      selected: _plotOnly,
                      onSelected: _capturing ? null : (value) => setState(() => _plotOnly = value),
                    ),
                  ],
                  if (_mode == _CaptureMode.mark) _targetDropdown('选择 Mark', _marks, _markId, (id) => _markId = id),
                  FilledButton.icon(
                    onPressed: _capturing ? null : _capturePng,
                    icon: _capturing
                        ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.photo_camera_outlined, size: 18),
                    label: const Text('生成 PNG'),
                  ),
                ],
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(error, style: TextStyle(color: theme.colorScheme.error)),
                ),
              const SizedBox(height: 16),
              Flex(
                direction: wide ? Axis.horizontal : Axis.vertical,
                crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.stretch,
                children: [
                  if (wide) Expanded(flex: 3, child: _chartPanel(theme)) else _chartPanel(theme),
                  const SizedBox(width: 16, height: 16),
                  if (wide) Expanded(flex: 2, child: _previewPanel(theme)) else _previewPanel(theme),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _targetDropdown(String label, Map<String, String> targets, String selected, ValueChanged<String> onChanged) {
    return DropdownButton<String>(
      value: selected,
      items: [for (final entry in targets.entries) DropdownMenuItem(value: entry.key, child: Text(entry.value))],
      onChanged: _capturing ? null : (id) => setState(() => onChanged(id!)),
      hint: Text(label),
    );
  }

  Widget _chartPanel(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('原始图表', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        _panel(
          theme,
          child: SizedBox(
            height: 360,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = constraints.biggest;
                final chart = Chart(_option, key: _chartKey, controller: _controller);
                if (_mode != _CaptureMode.region) return Stack(fit: StackFit.expand, children: [chart]);
                final color = theme.colorScheme.primary;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    chart,
                    Positioned.fromRect(
                      rect: _region(size),
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            border: Border.all(color: color, width: 2),
                          ),
                        ),
                      ),
                    ),
                    if (!_capturing)
                      MouseRegion(
                        cursor: SystemMouseCursors.precise,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          dragStartBehavior: DragStartBehavior.down,
                          onPanStart: (details) => _dragStart = _fraction(details.localPosition, size),
                          onPanUpdate: (details) {
                            final rect = Rect.fromPoints(_dragStart, _fraction(details.localPosition, size));
                            if (rect.width * size.width >= 1 && rect.height * size.height >= 1) {
                              setState(() => _selection = rect);
                            }
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
        if (_mode == _CaptureMode.region)
          const Padding(padding: EdgeInsets.only(top: 6), child: Text('在图表上拖拽以指定截图矩形。')),
      ],
    );
  }

  Widget _previewPanel(ThemeData theme) {
    final preview = _preview;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('PNG 预览', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        _panel(
          theme,
          child: SizedBox(
            height: 360,
            child: preview == null
                ? Center(
                    child: Text('生成 PNG 后在这里预览', style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                  )
                : CustomPaint(
                    painter: const _TransparencyGrid(),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Image.memory(preview.bytes, fit: BoxFit.contain, semanticLabel: '${preview.label} PNG'),
                    ),
                  ),
          ),
        ),
        if (preview != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('${preview.label} · ${preview.width} × ${preview.height} px'),
          ),
      ],
    );
  }

  Widget _panel(ThemeData theme, {required Widget child}) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );
  }
}

class _TransparencyGrid extends CustomPainter {
  const _TransparencyGrid();

  @override
  void paint(Canvas canvas, Size size) {
    const tile = 12.0;
    final paint = Paint()..color = const Color(0xFFE4EAF2);
    canvas.drawColor(const Color(0xFFF8FAFC), BlendMode.srcOver);
    for (var y = 0; y * tile < size.height; y++) {
      for (var x = y % 2; x * tile < size.width; x += 2) {
        canvas.drawRect(Rect.fromLTWH(x * tile, y * tile, tile, tile), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_TransparencyGrid oldDelegate) => false;
}

typedef _Month = (String, int, int, int);

ChartOption _buildChart() {
  final data = ConstDataProvider<_Month>(const [
    ('Jan', 42, 48, 20),
    ('Feb', 59, 55, 27),
    ('Mar', 50, 62, 24),
    ('Apr', 73, 68, 32),
    ('May', 65, 74, 30),
    ('Jun', 85, 80, 37),
  ]);
  final month = Encoder<_Month>.of(dim: Dim.x, accessor: (row, _) => row.$1);
  const axisTitle = LabelStyle(
    textStyle: TextStyle(color: Color(0xFF374151), fontFamily: 'NotoSansSC', fontSize: 12),
  );
  return ChartOption(
    title: const ChartTitle(
      show: true,
      text: '月度经营概览',
      textStyle: LabelStyle(
        textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
    coord: [
      Cartesian(
        id: 'sales',
        background: const Color(0xFFF1F6FF),
        axisStyles: const [AxisSpec.ofY(title: AxisTitle.ofY('销售额', labelStyle: axisTitle))],
      ),
      Cartesian(
        id: 'visits',
        background: const Color(0xFFEEF9F6),
        axisStyles: const [AxisSpec.ofY(title: AxisTitle.ofY('访问量', labelStyle: axisTitle))],
      ),
    ],
    composition: SpaceFlex(
      direction: Direction.v,
      gap: 10,
      children: [
        FlexItem(composition: CoordComposition('sales')),
        FlexItem(composition: CoordComposition('visits')),
      ],
    ),
    marks: [
      IntervalMark<_Month>(
        id: 'sales-bars',
        coordId: 'sales',
        dataProvider: data,
        animation: AnimationSpec.none,
        encoders: [
          month,
          Encoder.of(dim: Dim.y, accessor: (row, _) => row.$2, scale: const ScaleSpec(start0: true)),
          Encoder.valueOf(dim: Dim.style, value: const Color(0xFF3275D9)),
        ],
      ),
      LineMark<_Month>(
        id: 'sales-target',
        coordId: 'sales',
        dataProvider: data,
        animation: AnimationSpec.none,
        encoders: [
          month,
          Encoder.of(dim: Dim.y, accessor: (row, _) => row.$3, scale: const ScaleSpec(start0: true)),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xFFC5571A), strokeWidth: 3),
          ),
        ],
      ),
      LineMark<_Month>(
        id: 'visits-line',
        coordId: 'visits',
        dataProvider: data,
        animation: AnimationSpec.none,
        encoders: [
          month,
          Encoder.of(dim: Dim.y, accessor: (row, _) => row.$4),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xFF168878), strokeWidth: 3),
          ),
        ],
      ),
    ],
  );
}
