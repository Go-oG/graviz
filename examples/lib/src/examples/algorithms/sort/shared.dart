import 'dart:async';

import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart' hide Stack;

import '../../../model/base.dart';

const _initialValues = [42, 18, 73, 31, 56, 12, 67, 25];
const _stepDuration = Duration(milliseconds: 560);

final class SortStep {
  final List<int> values;
  final Set<int> active;
  final Set<int> comparing;
  final Set<int> sorted;

  SortStep(
    List<int> values, {
    Iterable<int> active = const [],
    Iterable<int> comparing = const [],
    Iterable<int> sorted = const [],
  }) : values = List.unmodifiable(values),
       active = Set.unmodifiable(active),
       comparing = Set.unmodifiable(comparing),
       sorted = Set.unmodifiable(sorted);
}

ExampleItem buildSortExample({
  required String title,
  required String sourceCode,
  required String imagePath,
  required List<SortStep> Function(List<int>) buildSteps,
}) {
  final steps = List<SortStep>.unmodifiable(buildSteps(List.of(_initialValues)));
  return ExampleItem(
    title,
    imagePath,
    sourceCode: sourceCode,
    option: _buildSortOption(
      DataProvider.of<Map<String, Object?>>(_rowsForStep(steps.last), idGetter: _idOf),
    ),
    builder: (_) => _SortChartExample(key: ValueKey(title), steps: steps),
  );
}

class _SortChartExample extends StatefulWidget {
  final List<SortStep> steps;

  const _SortChartExample({super.key, required this.steps});

  @override
  State<_SortChartExample> createState() => _SortChartExampleState();
}

class _SortChartExampleState extends State<_SortChartExample> {
  late final DataProvider<Map<String, Object?>> _provider;
  late final ChartOption _option;
  Timer? _timer;
  int _stepIndex = 0;
  bool _playing = true;

  @override
  void initState() {
    super.initState();
    _provider = DataProvider.of<Map<String, Object?>>(
      _rowsForStep(widget.steps.first),
      idGetter: _idOf,
    );
    _option = _buildSortOption(_provider);
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: Chart(_option)),
        _SortControls(
          step: _stepIndex,
          total: widget.steps.length,
          playing: _playing,
          onPrevious: () => _jumpTo(_stepIndex - 1),
          onNext: () => _jumpTo(_stepIndex + 1),
          onToggle: _togglePlaying,
          onStepChanged: _jumpTo,
        ),
      ],
    );
  }

  void _startTimer() {
    _timer?.cancel();
    if (!_playing) {
      return;
    }
    _timer = Timer.periodic(_stepDuration, (_) {
      _jumpTo(_stepIndex + 1);
    });
  }

  void _togglePlaying() {
    setState(() {
      _playing = !_playing;
    });
    _startTimer();
  }

  void _jumpTo(int stepIndex) {
    final next = stepIndex >= widget.steps.length
        ? 0
        : (stepIndex < 0 ? widget.steps.length - 1 : stepIndex);
    _provider.setData(_rowsForStep(widget.steps[next]), label: '$next');
    if (mounted) {
      setState(() {
        _stepIndex = next;
      });
    }
  }
}

class _SortControls extends StatelessWidget {
  final int step;
  final int total;
  final bool playing;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToggle;
  final ValueChanged<int> onStepChanged;

  const _SortControls({
    required this.step,
    required this.total,
    required this.playing,
    required this.onPrevious,
    required this.onNext,
    required this.onToggle,
    required this.onStepChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: const BoxDecoration(
        color: Color(0xfff8fafc),
        border: Border(top: BorderSide(color: Color(0xffe5e8ef))),
      ),
      child: Row(
        children: [
          IconButton(tooltip: '上一步', onPressed: onPrevious, icon: const Icon(Icons.skip_previous)),
          IconButton(
            tooltip: playing ? '暂停' : '播放',
            onPressed: onToggle,
            icon: Icon(playing ? Icons.pause_circle_filled : Icons.play_circle_fill),
          ),
          IconButton(tooltip: '下一步', onPressed: onNext, icon: const Icon(Icons.skip_next)),
          const SizedBox(width: 12),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(trackHeight: 3),
              child: Slider(
                value: step.toDouble(),
                min: 0,
                max: (total - 1).toDouble(),
                divisions: total - 1,
                label: '${step + 1}',
                onChanged: (value) => onStepChanged(value.round()),
              ),
            ),
          ),
          SizedBox(
            width: 64,
            child: Text(
              '${step + 1} / $total',
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Color(0xff111827),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

ChartOption _buildSortOption(DataProvider<Map<String, Object?>> provider) {
  return ChartOption(
    animation: null,
    padding: const EdgeInsets.fromLTRB(32, 26, 20, 34),
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            label: AxisLabel(style: LabelStyle(textStyle: TextStyle(fontSize: 11))),
          ),
          AxisSpec.ofY(
            line: null,
            label: AxisLabel(style: LabelStyle(textStyle: TextStyle(fontSize: 11))),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: provider,
        corner: const Corner.only(topLeft: 4, topRight: 4),
        encoders: [
          Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['id']),
          xField<Map<String, Object?>>(
            'index',
            fieldName: '位置',
            scale: const ScaleSpec(type: ScaleType.band, innerPadding: 0.24),
          ),
          yField<Map<String, Object?>>(
            'value',
            fieldName: '数值',
            scale: const ScaleSpec(domains: [0, 80], nice: false),
          ),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) => _styleOf(row['state'] as _SortItemState),
          ),
        ],
        animation: const AnimationSpec(
          enter: null,
          update: AnimData(animation: MorphAnimation(), duration: Duration(milliseconds: 360)),
          exit: null,
        ),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  );
}

List<Map<String, Object?>> _rowsForStep(SortStep step) {
  return [
    for (var index = 0; index < step.values.length; index++)
      {
        'id': '${step.values[index]}',
        'index': '${index + 1}',
        'value': step.values[index],
        'state': _stateOf(step, index),
      },
  ];
}

_SortItemState _stateOf(SortStep step, int index) {
  if (step.sorted.contains(index)) {
    return _SortItemState.sorted;
  }
  if (step.active.contains(index)) {
    return _SortItemState.active;
  }
  if (step.comparing.contains(index)) {
    return _SortItemState.comparing;
  }
  return _SortItemState.normal;
}

PaintStyle _styleOf(_SortItemState state) {
  return switch (state) {
    _SortItemState.normal => const PaintStyle.fill(fillColor: Color(0xff2f80ed)),
    _SortItemState.comparing => const PaintStyle.fill(fillColor: Color(0xffeb5757)),
    _SortItemState.active => const PaintStyle.fill(fillColor: Color(0xfff2994a)),
    _SortItemState.sorted => const PaintStyle.fill(fillColor: Color(0xff27ae60)),
  };
}

String _idOf(Map<String, Object?> row) => row['id'] as String;

enum _SortItemState { normal, comparing, active, sorted }
