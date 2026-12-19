import 'dart:math' show pow;

import 'package:material_ui/material_ui.dart';

/// 力导向示例共用的图表和参数面板。窄屏时，滑块放到图表下方。
class ForceLayoutDemo extends StatelessWidget {
  const ForceLayoutDemo({
    super.key,
    required this.chart,
    required this.legend,
    required this.controls,
    required this.onReplay,
    required this.onReset,
  });

  final Widget chart;
  final List<Widget> legend;
  final List<Widget> Function(bool compact) controls;
  final VoidCallback? onReplay;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 720;
      return Flex(
        direction: wide ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _preview()),
          SizedBox(
            width: wide ? 304 : null,
            height: wide ? null : (constraints.maxHeight * .46).clamp(0.0, 238.0),
            child: _panel(context, compact: !wide),
          ),
        ],
      );
    },
  );

  Widget _preview() => Column(
    children: [
      Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          ...legend,
          if (onReplay != null)
            IconButton(
              tooltip: '重新演示',
              onPressed: onReplay,
              icon: const Icon(Icons.replay_rounded, size: 21, color: Color(0xFF475569)),
            ),
        ],
      ),
      Expanded(
        child: ClipRect(
          child: FittedBox(child: SizedBox(width: 640, height: 580, child: chart)),
        ),
      ),
    ],
  );

  Widget _panel(BuildContext context, {required bool compact}) => Theme(
    data: Theme.of(context).copyWith(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1677FF), primary: const Color(0xFF1265DC)),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFD),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE4EAF2)),
      ),
      child: ListView(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: compact ? 2 : 10),
        children: [
          Row(
            children: [
              const Text('布局参数', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const Spacer(),
              TextButton.icon(
                onPressed: onReset,
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text('重置'),
              ),
            ],
          ),
          if (!compact) ...[const Divider(height: 1, color: Color(0xFFE4EAF2)), const SizedBox(height: 16)],
          ...controls(compact),
        ],
      ),
    ),
  );
}

const forceHintStyle = TextStyle(fontSize: 12, height: 1.6, color: Color(0xFF63738A));

final forceModeStyle = SegmentedButton.styleFrom(
  selectedBackgroundColor: const Color(0xFFDFEBFF),
  selectedForegroundColor: const Color(0xFF1858C8),
  side: const BorderSide(color: Color(0xFFD3DDEB)),
  foregroundColor: const Color(0xFF475569),
);

Widget forceSlider(
  String label,
  double value,
  ValueChanged<double> update, {
  required double max,
  required bool compact,
  double min = 0,
  String? hint,
  bool enabled = true,
  int digits = 1,
}) {
  final scale = pow(10, digits);
  final title = Text(
    label,
    style: TextStyle(fontWeight: FontWeight.w500, color: enabled ? const Color(0xFF24364B) : Colors.black38),
  );
  final reading = Text(
    enabled ? value.toStringAsFixed(digits) : '—',
    style: TextStyle(color: enabled ? const Color(0xFF1265DC) : Colors.black38, fontWeight: FontWeight.w600),
  );
  final slider = Slider(
    key: ValueKey(label),
    padding: const EdgeInsets.symmetric(horizontal: 10),
    min: min,
    max: max,
    value: value,
    semanticFormatterCallback: (v) => '$label ${v.toStringAsFixed(digits)}',
    onChanged: enabled
        ? (v) {
            final next = (v * scale).round() / scale;
            if (next != value) update(next);
          }
        : null,
  );
  if (compact) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          SizedBox(width: label.length > 4 ? 78 : 64, child: title),
          Expanded(child: slider),
          SizedBox(
            width: 38,
            child: Align(alignment: Alignment.centerRight, child: reading),
          ),
        ],
      ),
    );
  }
  return Padding(
    padding: EdgeInsets.only(top: hint == null ? 10 : 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [title, const Spacer(), reading]),
        SizedBox(height: 40, child: slider),
        if (hint != null) Text(hint, style: forceHintStyle),
      ],
    ),
  );
}
