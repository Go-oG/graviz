import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart' hide Align, Stack;

import '../../source_code.g.dart';
import '../shared/algorithm_chart.dart';
import '../shared/algorithm_scene.dart';

const _text = 'ABABDABACDABABCABAB';
const _pattern = 'ABABCABAB';

final _steps = _buildKmpSteps();

final kmpExample = ExampleItem.of(
  'KMP 字符串匹配',
  'assets/previews/algorithms/classic/kmp.png',
  sourceCode: exampleSources['algorithms/classic/kmp.dart']!,
  builder: (_) => AlgorithmScene(
    stepCount: _steps.length,
    stepDuration: const Duration(milliseconds: 520),
    stepBuilder: (context, step) => _KmpView(step: _steps[step]),
  ),
);

class KmpStep {
  final bool building;
  final List<int> lps;
  final int? buildIndex;
  final int? buildMatch;
  final int? textIndex;
  final int? patternIndex;
  final int shift;
  final bool matched;
  final bool found;
  final String note;

  KmpStep({
    required this.building,
    required List<int> lps,
    this.buildIndex,
    this.buildMatch,
    this.textIndex,
    this.patternIndex,
    this.shift = 0,
    this.matched = false,
    this.found = false,
    required this.note,
  }) : lps = List.unmodifiable(lps);
}

class _KmpView extends StatelessWidget {
  final KmpStep step;

  const _KmpView({required this.step});

  @override
  Widget build(BuildContext context) {
    return AlgoStage(
      header: AlgoHeader(
        note: step.note,
        detail: 'KMP · 前缀表记录模式串自身的最长相等前后缀，失配时不必从头比较',
        legend: const [
          AlgoLegendChip(AlgoColors.green, '已匹配'),
          AlgoLegendChip(AlgoColors.amber, '当前比较'),
          AlgoLegendChip(AlgoColors.faint, '已扫描'),
        ],
      ),
      child: AlgoCanvasFrame(child: LayoutBuilder(builder: _buildBoard)),
    );
  }

  Widget _buildBoard(BuildContext context, BoxConstraints constraints) {
    const gap = 3.0;
    final cellWidth =
        ((constraints.maxWidth - (_text.length - 1) * gap) / _text.length)
            .clamp(16.0, 38.0);
    final cellHeight = (cellWidth * 1.18).clamp(22.0, 44.0);
    final rowWidth = _text.length * cellWidth + (_text.length - 1) * gap;
    final patternTop = 18 + cellHeight + 30;
    final lpsTop = patternTop + cellHeight + 26;
    final boardHeight = lpsTop + 22;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PhaseTabs(building: step.building),
        const SizedBox(height: 14),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: rowWidth,
                  height: boardHeight,
                  child: _buildChart(
                    cellWidth,
                    cellHeight,
                    rowWidth,
                    boardHeight,
                    patternTop,
                    lpsTop,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (step.found) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AlgoColors.greenSoft,
              border: Border.all(
                color: AlgoColors.green.withValues(alpha: 0.4),
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '在位置 ${step.shift} 处匹配成功',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xff047857),
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        _FootNote(step: step),
      ],
    );
  }

  Widget _buildChart(
    double cellWidth,
    double cellHeight,
    double width,
    double height,
    double patternTop,
    double lpsTop,
  ) {
    final cells = <AlgoRow>[];
    void addCell(
      String id,
      int index,
      double top,
      double cellHeight,
      String text,
      _CellState state, {
      bool lps = false,
    }) {
      final (background, border, color) = switch (state) {
        _CellState.current => (
          AlgoColors.amberSoft,
          AlgoColors.amber,
          const Color(0xffb45309),
        ),
        _CellState.matched => (
          AlgoColors.greenSoft,
          AlgoColors.green,
          const Color(0xff047857),
        ),
        _CellState.visited => (
          const Color(0xfff1f5f9),
          Colors.transparent,
          AlgoColors.faint,
        ),
        _CellState.visitedBlue => (
          AlgoColors.blueSoft,
          AlgoColors.blue,
          const Color(0xff1d4ed8),
        ),
        _CellState.idle => (
          lps ? const Color(0xfff8fafc) : Colors.white,
          lps ? Colors.transparent : AlgoColors.line,
          lps ? AlgoColors.faint : const Color(0xff334155),
        ),
      };
      cells.add({
        'id': id,
        'x': (index * (cellWidth + 3) + cellWidth / 2) / width,
        'y': 1 - (top + cellHeight / 2) / height,
        'width': cellWidth,
        'height': cellHeight,
        'text': text,
        'color': color,
        'fontSize': lps ? 11.0 : 13.0,
        'align': Alignment.center,
        'style': PaintStyle(
          fillColor: background,
          strokeColor: border,
          strokeWidth: lps
              ? 0
              : state == _CellState.idle
              ? 1
              : 1.6,
        ),
      });
    }

    for (var index = 0; index < _text.length; index++) {
      addCell(
        'text-$index',
        index,
        18,
        cellHeight,
        _text[index],
        _textState(index),
      );
    }
    for (var index = 0; index < _pattern.length; index++) {
      addCell(
        'pattern-$index',
        step.shift + index,
        patternTop,
        cellHeight,
        _pattern[index],
        _patternState(index),
      );
      addCell(
        'lps-$index',
        step.shift + index,
        lpsTop,
        22,
        step.lps[index] < 0 ? '' : '${step.lps[index]}',
        step.building && step.buildIndex == index
            ? _CellState.current
            : step.building && step.buildMatch == index
            ? _CellState.visitedBlue
            : _CellState.idle,
        lps: true,
      );
    }
    return AlgoChart(
      data: {
        'cells': cells,
        'labels': [
          ...cells,
          for (final (id, text, top) in [
            ('text-label', '文本 T', 8.0),
            ('pattern-label', '模式 P', patternTop - 10),
            ('lps-label', '前缀表 lps', lpsTop - 10),
          ])
            {
              'id': id,
              'x': 0.0,
              'y': 1 - top / height,
              'text': text,
              'color': AlgoColors.faint,
              'fontSize': 10.5,
              'align': Alignment.centerLeft,
            },
        ],
      },
      optionBuilder: (providers) => algoChartOption([
        PointMark<AlgoRow>(
          id: 'cells',
          dataProvider: providers['cells']!,
          animation: algoUpdateAnimation,
          expectedStyleType: StyleType.both,
          defaultShape: const RectShapeSpec.radius(Corner.all(7)),
          encoders: [
            ...algoXY(),
            Encoder.valueOf(
              dim: Dim.shape,
              value: const RectShapeSpec.radius(Corner.all(7)),
            ),
            Encoder.of(
              dim: Dim.width,
              accessor: (row, _) => row['width'],
              scale: algoPixelScale,
            ),
            Encoder.of(
              dim: Dim.height,
              accessor: (row, _) => row['height'],
              scale: algoPixelScale,
            ),
            Encoder.of(dim: Dim.style, accessor: (row, _) => row['style']),
          ],
        ),
        TextMark<AlgoRow>(
          id: 'labels',
          dataProvider: providers['labels']!,
          animation: algoUpdateAnimation,
          encoders: [
            ...algoXY(),
            Encoder.of(dim: Dim.label, accessor: (row, _) => row['text']),
          ],
          align: (row, _) => row['align'] as Alignment,
          style: (row, _) => LabelStyle(
            textStyle: TextStyle(
              fontFamily: 'NotoSansSC',
              fontSize: row['fontSize'] as double,
              fontWeight: FontWeight.w800,
              color: row['color'] as Color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ]),
    );
  }

  _CellState _textState(int index) {
    if (step.found) {
      final start = step.shift;
      if (index >= start && index < start + _pattern.length) {
        return _CellState.matched;
      }
    }
    if (!step.building && step.textIndex == index) {
      return _CellState.current;
    }
    if (!step.building && step.textIndex != null && index < step.textIndex!) {
      return _CellState.visited;
    }
    return _CellState.idle;
  }

  _CellState _patternState(int index) {
    if (step.found) {
      return _CellState.matched;
    }
    if (step.building) {
      if (step.buildIndex == index) {
        return _CellState.current;
      }
      if (step.buildMatch == index) {
        return _CellState.visitedBlue;
      }
      return _CellState.idle;
    }
    if (step.patternIndex == index) {
      return _CellState.current;
    }
    if (step.patternIndex != null && index < step.patternIndex!) {
      return _CellState.matched;
    }
    return _CellState.idle;
  }
}

class _FootNote extends StatelessWidget {
  final KmpStep step;

  const _FootNote({required this.step});

  @override
  Widget build(BuildContext context) {
    final text = step.building
        ? '比较模式串自身：利用已求得的前缀回退，快速填表'
        : '模式串起点：${step.shift} · 已匹配 ${step.patternIndex ?? 0} / ${_pattern.length}';
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: const TextStyle(fontSize: 11.5, color: AlgoColors.muted),
      ),
    );
  }
}

class _PhaseTabs extends StatelessWidget {
  final bool building;

  const _PhaseTabs({required this.building});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _tab('① 构建前缀表', active: building, color: AlgoColors.blue),
        const SizedBox(width: 8),
        _tab('② 匹配文本', active: !building, color: AlgoColors.green),
      ],
    );
  }

  Widget _tab(String text, {required bool active, required Color color}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active ? color.withValues(alpha: 0.12) : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: active ? color.withValues(alpha: 0.5) : AlgoColors.line,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: active ? color : AlgoColors.faint,
        ),
      ),
    );
  }
}

enum _CellState { idle, current, visited, visitedBlue, matched }

List<KmpStep> _buildKmpSteps() {
  final pattern = _pattern;
  final text = _text;
  final m = pattern.length;
  final n = text.length;
  final lps = List<int>.filled(m, -1);
  final steps = <KmpStep>[];

  lps[0] = 0;
  steps.add(
    KmpStep(
      building: true,
      lps: lps,
      buildIndex: 0,
      buildMatch: 0,
      note: '前缀表首项固定为 0：单个字符没有相等的前后缀',
    ),
  );

  var match = 0;
  for (var index = 1; index < m; index++) {
    var compared = pattern[index] == pattern[match];
    while (match > 0 && !compared) {
      final next = lps[match - 1];
      steps.add(
        KmpStep(
          building: true,
          lps: lps,
          buildIndex: index,
          buildMatch: match,
          matched: false,
          note: 'P[$index] ≠ P[$match]，回退到前缀表 lps[${match - 1}] = $next',
        ),
      );
      match = next;
      compared = pattern[index] == pattern[match];
    }
    if (compared) {
      match++;
    }
    lps[index] = match;
    steps.add(
      KmpStep(
        building: true,
        lps: lps,
        buildIndex: index,
        buildMatch: match,
        matched: compared,
        note: compared
            ? 'P[$index] = P[${match - 1}] 延伸了相等前后缀，lps[$index] = $match'
            : 'P[$index] 没有可延伸的前缀，lps[$index] = 0',
      ),
    );
  }

  steps.add(KmpStep(building: false, lps: lps, note: '前缀表构建完成，开始匹配文本'));

  var matched = 0;
  for (var index = 0; index < n; index++) {
    var compared = text[index] == pattern[matched];
    steps.add(
      KmpStep(
        building: false,
        lps: lps,
        textIndex: index,
        patternIndex: matched,
        shift: index - matched,
        matched: compared,
        note: compared
            ? 'T[$index] = P[$matched]：继续匹配'
            : 'T[$index] ≠ P[$matched]：失配',
      ),
    );
    while (matched > 0 && !compared) {
      final next = lps[matched - 1];
      steps.add(
        KmpStep(
          building: false,
          lps: lps,
          textIndex: index,
          patternIndex: matched,
          shift: index - matched,
          matched: false,
          note: '利用前缀表，模式串右移，j 回退到 $next',
        ),
      );
      matched = next;
      compared = text[index] == pattern[matched];
    }
    if (compared) {
      matched++;
      if (matched == m) {
        final shift = index - m + 1;
        steps.add(
          KmpStep(
            building: false,
            lps: lps,
            textIndex: index,
            patternIndex: m - 1,
            shift: shift,
            matched: true,
            found: true,
            note: '模式串完整匹配，起始位置为 $shift',
          ),
        );
        return steps;
      }
    }
  }

  steps.add(KmpStep(building: false, lps: lps, note: '文本扫描完毕，未找到模式串'));
  return steps;
}
