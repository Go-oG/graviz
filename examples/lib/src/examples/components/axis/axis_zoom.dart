import 'dart:math' as math;

import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart' hide Align, Animation;

import '../../../model/base.dart';
import '../../source_code.g.dart';

final axisZoomExample = ExampleItem.of(
  '坐标轴缩放与平移',
  'assets/previews/components/axis/axis_zoom.png',
  sourceCode: exampleSources['components/axis/axis_zoom.dart']!,
  builder: (_) => LayoutBuilder(
    builder: (context, constraints) {
      const content = Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.pinch_outlined, size: 18, color: Color(0xff52637a)),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '双指缩放横轴，放大后单指左右拖动平移',
                    style: TextStyle(color: Color(0xff52637a), fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _ScalePanel(time: false)),
          Divider(height: 1, color: Color(0xffe2e8f0)),
          Expanded(child: _ScalePanel(time: true)),
        ],
      );
      if (constraints.maxHeight >= 460) return content;
      return const SingleChildScrollView(child: SizedBox(height: 460, child: content));
    },
  ),
);

class _ScalePanel extends StatefulWidget {
  const _ScalePanel({required this.time});

  final bool time;

  @override
  State<_ScalePanel> createState() => _ScalePanelState();
}

class _ScalePanelState extends State<_ScalePanel> {
  static const _presets = [1.0, 10.0, 100.0];
  late final _color = widget.time ? const Color(0xff008579) : const Color(0xff2563eb);
  late final _zoom = CoordZoomInteraction(maxZoom: 100, onZoomChange: _updateReadout);
  late final _chart = Chart(_buildOption());
  double _factor = 1;
  String _interval = '';

  void _updateReadout(CoordZoomChange change) {
    final interval = switch (change.interval) {
      num step => const NumberFormatter().format(step),
      Duration step when step.inDays > 0 => '${step.inDays} 天',
      Duration step when step.inHours > 0 => '${step.inHours} 小时',
      Duration step => '${step.inMinutes} 分钟',
      _ => null,
    };
    if (!mounted || interval == null || (_factor == change.factor && _interval == interval)) return;
    setState(() {
      _factor = change.factor;
      _interval = interval;
    });
  }

  @override
  Widget build(BuildContext context) {
    final zoomText = const NumberFormatter().format(_factor);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.time ? 'TimeScale' : 'LinearScale',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _color),
                    ),
                    Text(
                      _interval.isEmpty ? '' : '$zoomText×  ·  刻度间隔 $_interval',
                      style: const TextStyle(fontSize: 12, color: Color(0xff52637a)),
                    ),
                  ],
                ),
              ),
              ToggleButtons(
                constraints: const BoxConstraints(minWidth: 46, minHeight: 36),
                borderRadius: BorderRadius.circular(8),
                borderColor: const Color(0xffdce3ed),
                selectedBorderColor: _color,
                selectedColor: _color,
                fillColor: _color.withValues(alpha: .08),
                color: const Color(0xff52637a),
                textStyle: const TextStyle(
                  fontFamily: 'NotoSansSC',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                isSelected: [for (final factor in _presets) (_factor - factor).abs() < .001],
                onPressed: (index) {
                  final factor = _presets[index];
                  if (factor == 1) {
                    _zoom.resetZoom();
                  } else {
                    _zoom.zoomTo(factor);
                  }
                },
                children: [for (final factor in _presets) Text('${factor.toInt()}×')],
              ),
            ],
          ),
        ),
        Expanded(child: _chart),
      ],
    );
  }

  ChartOption _buildOption() {
    // 取样足够密，放大 100 倍后仍能看到曲线细节。
    final start = DateTime(2026, 5, 1);
    const linear = ScaleSpec(type: ScaleType.linear, domains: [0, 100], splitCount: 5, nice: false);
    const time = ScaleSpec(type: ScaleType.time, timeUnit: TimeUnit.day, splitCount: 5);
    const grid = PaintStyle.stroke(strokeColor: Color(0xffe2e8f0));
    const baseline = PaintStyle.stroke(strokeColor: Color(0xff8796ab));
    const label = LabelStyle(
      textStyle: TextStyle(fontSize: 12, fontFamily: 'NotoSansSC', color: Color(0xff43536a)),
    );
    return ChartOption(
      padding: const EdgeInsets.fromLTRB(16, 14, 40, 14),
      animation: AnimationSpec.none,
      legend: Legend.none,
      coord: [
        Cartesian(
          padding: EdgeInsets.zero,
          axisStyles: const [
            AxisSpec.ofX(
              line: AxisLine(style: baseline),
              tick: AxisTick(inside: false, tick: MainTick(length: 6, style: baseline)),
              label: AxisLabel(style: label, padding: 5),
              splitLine: SplitLine(s1: grid, s2: grid),
            ),
            AxisSpec.ofY(
              tick: null,
              label: AxisLabel(style: label),
              splitLine: SplitLine(dash: [3, 4], s1: grid, s2: grid),
            ),
          ],
        ),
      ],
      marks: [
        LineMark<int>(
          dataProvider: ConstDataProvider(List.generate(1201, (i) => i)),
          encoders: [
            xOf((i) => widget.time ? start.add(Duration(minutes: 6 * i)) : i / 12, scale: widget.time ? time : linear),
            yOf((i) {
                final t = i / 1200 * 2 * math.pi;
                return widget.time
                    ? 50 - 25 * math.cos(5 * t) + 10 * math.sin(2 * t) + 4 * math.sin(37 * t)
                    : 50 + 23 * math.sin(3 * t) + 13 * math.cos(7 * t) + 5 * math.sin(41 * t);
              }, scale: const ScaleSpec(domains: [0, 100], nice: false, splitCount: 4)),
            styleValue(PaintStyle.stroke(strokeColor: _color, strokeWidth: 2)),
          ],
        ),
      ],
      interactions: [_zoom, CoordPanInteraction()],
    );
  }
}
