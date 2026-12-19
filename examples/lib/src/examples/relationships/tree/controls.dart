import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const _ink = Color(0xFF203A59);
const _accent = Color(0xFF2366B4);
const _border = Color(0xFFDCE5F0);

/// 宽屏靠右，窄屏靠下。收起面板时保留画布和滚动位置。
class TreePanel extends StatefulWidget {
  final Widget child;
  final List<Widget> controls;
  final VoidCallback onReset;

  const TreePanel({super.key, required this.child, required this.controls, required this.onReset});

  @override
  State<TreePanel> createState() => _TreePanelState();
}

class _TreePanelState extends State<TreePanel> {
  final _scroll = ScrollController();
  bool _open = true;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.maxWidth >= 720;
      final vertical = !side || !_open;
      final panelHeight = (constraints.maxHeight * .46).clamp(48.0, 360.0);
      final showControls = _open && constraints.maxHeight > 100;
      return Flex(
        direction: vertical ? Axis.vertical : Axis.horizontal,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: ClipRect(child: widget.child)),
          SizedBox(
            width: vertical ? null : 276,
            height: vertical ? (showControls ? panelHeight : 46) : null,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFFF7F9FC),
                border: Border.all(color: _border),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Theme(
                data: Theme.of(context).copyWith(
                  colorScheme: ColorScheme.fromSeed(seedColor: _accent, primary: _accent),
                  visualDensity: VisualDensity.compact,
                  sliderTheme: const SliderThemeData(
                    trackHeight: 3,
                    thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7, elevation: 0),
                  ),
                ),
                child: Column(
                  children: [
                    SizedBox(
                      height: 46,
                      child: Row(
                        children: [
                          const SizedBox(width: 14),
                          const Icon(Icons.tune, color: _accent, size: 18),
                          const SizedBox(width: 7),
                          const Expanded(
                            child: Text(
                              '参数调节',
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: _ink,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              if (_scroll.hasClients) _scroll.jumpTo(0);
                              widget.onReset();
                            },
                            icon: const Icon(Icons.restart_alt, size: 17),
                            label: const Text('重置'),
                          ),
                          IconButton(
                            tooltip: _open ? '收起参数' : '展开参数',
                            onPressed: () => setState(() => _open = !_open),
                            icon: Icon(_open ? Icons.expand_more : Icons.expand_less, size: 20),
                          ),
                          const SizedBox(width: 4),
                        ],
                      ),
                    ),
                    if (showControls) ...[
                      const Divider(height: 1, color: _border),
                      Expanded(
                        child: Scrollbar(
                          controller: _scroll,
                          child: SingleChildScrollView(
                            controller: _scroll,
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                            child: DefaultTextStyle(
                              style: const TextStyle(
                                fontFamily: 'NotoSansSC',
                                fontSize: 13,
                                color: _ink,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: widget.controls,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

Widget section(String title) => Padding(
  padding: const EdgeInsets.only(top: 7, bottom: 3),
  child: Text(
    title,
    style: const TextStyle(color: _accent, fontWeight: FontWeight.w600),
  ),
);

Widget choice<T extends Object>(
  String label,
  T value,
  Map<T, String> items,
  ValueChanged<T> update,
) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    children: [
      Expanded(child: Text(label)),
      SizedBox(
        width: 138,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: _border),
            borderRadius: BorderRadius.circular(7),
          ),
          child: DropdownButton<T>(
            key: ValueKey(label),
            value: value,
            isDense: true,
            isExpanded: true,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            underline: const SizedBox.shrink(),
            icon: const Icon(Icons.expand_more, size: 18, color: _accent),
            style: const TextStyle(color: _ink, fontFamily: 'NotoSansSC', fontSize: 13),
            items: [
              for (final e in items.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (next) {
              if (next != null && next != value) update(next);
            },
          ),
        ),
      ),
    ],
  ),
);

Widget toggle(String label, bool value, ValueChanged<bool> update) => Row(
  children: [
    Expanded(child: Text(label)),
    Switch(key: ValueKey(label), value: value, onChanged: update),
  ],
);

Widget slider(
  String label,
  double value,
  ValueChanged<double> update, {
  double min = 0,
  required double max,
  String unit = ' px',
  int digits = 0,
}) {
  final text = value.toStringAsFixed(digits) + unit;
  return Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(child: Text(label)),
            Text(
              text,
              style: const TextStyle(color: _accent, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        SizedBox(
          height: 28,
          child: Slider(
            key: ValueKey(label),
            padding: const EdgeInsets.symmetric(horizontal: 9),
            min: min,
            max: max,
            value: value,
            semanticFormatterCallback: (v) => '$label ${v.toStringAsFixed(digits)}$unit',
            onChanged: (v) {
              final scale = math.pow(10, digits);
              final rounded = ((v * scale).round() / scale).clamp(min, max);
              if (rounded != value) update(rounded);
            },
          ),
        ),
      ],
    ),
  );
}
