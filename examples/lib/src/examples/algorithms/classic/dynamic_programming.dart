import 'dart:math' as math;

import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart' hide Align, Stack;

import '../../source_code.g.dart';
import '../shared/algorithm_chart.dart';
import '../shared/algorithm_scene.dart';

const _left = 'ABCBDAB';
const _right = 'BDCABA';

final _steps = _buildDpSteps();

final dynamicProgrammingExample = ExampleItem.of(
  '动态规划：最长公共子序列',
  'assets/previews/algorithms/classic/dynamic_programming.png',
  sourceCode: exampleSources['algorithms/classic/dynamic_programming.dart']!,
  builder: (_) => AlgorithmScene(
    stepCount: _steps.length,
    accentColor: AlgoColors.teal,
    stepBuilder: (context, step) => _DpView(step: _steps[step]),
  ),
);

class DpStep {
  final List<List<int>> table;
  final int? row;
  final int? col;
  final List<(int, int)> deps;
  final List<(int, int)> path;
  final bool traceback;
  final bool done;
  final String lcs;
  final String note;

  DpStep({
    required List<List<int>> table,
    this.row,
    this.col,
    Iterable<(int, int)> deps = const [],
    Iterable<(int, int)> path = const [],
    this.traceback = false,
    this.done = false,
    this.lcs = '',
    required this.note,
  }) : table = List.unmodifiable(table.map(List<int>.unmodifiable)),
       deps = List.unmodifiable(deps),
       path = List.unmodifiable(path);
}

class _DpView extends StatelessWidget {
  final DpStep step;

  const _DpView({required this.step});

  @override
  Widget build(BuildContext context) {
    return AlgoStage(
      header: AlgoHeader(
        note: step.note,
        detail: '动态规划 · 用表格记录前缀的最优解，避免重复计算',
        legend: const [
          AlgoLegendChip(AlgoColors.amber, '当前单元格'),
          AlgoLegendChip(AlgoColors.blue, '依赖单元格'),
          AlgoLegendChip(AlgoColors.green, '回溯路径'),
        ],
      ),
      child: AlgoCanvasFrame(child: LayoutBuilder(builder: _buildBoard)),
    );
  }

  Widget _buildBoard(BuildContext context, BoxConstraints constraints) {
    final cols = _right.length + 1;
    final rows = _left.length + 1;
    const gap = 3.0;
    final cellWidth = ((constraints.maxWidth - (cols - 1) * gap) / cols).clamp(
      24.0,
      56.0,
    );
    final cellHeight = cellWidth;
    final boardWidth = cols * cellWidth + (cols - 1) * gap;
    final boardHeight = rows * cellHeight + (rows - 1) * gap;

    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PhaseTab(
                '① 填表',
                active: !step.traceback,
                color: AlgoColors.blue,
              ),
              const SizedBox(width: 8),
              _PhaseTab(
                '② 回溯',
                active: step.traceback,
                color: AlgoColors.green,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: SizedBox(
                width: boardWidth,
                height: boardHeight,
                child: _buildChart(cellWidth, boardWidth, boardHeight),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _DpFooter(step: step),
      ],
    );
  }

  Widget _buildChart(double cellSize, double width, double height) {
    final cells = <AlgoRow>[
      for (var row = 0; row <= _left.length; row++)
        for (var col = 0; col <= _right.length; col++)
          _cell(row, col, cellSize, width, height),
    ];
    return AlgoChart(
      data: {'cells': cells},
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
              accessor: (row, _) => row['size'],
              scale: algoPixelScale,
            ),
            Encoder.of(
              dim: Dim.height,
              accessor: (row, _) => row['size'],
              scale: algoPixelScale,
            ),
            Encoder.of(dim: Dim.style, accessor: (row, _) => row['style']),
          ],
        ),
        TextMark<AlgoRow>(
          id: 'values',
          dataProvider: providers['cells']!,
          animation: algoUpdateAnimation,
          encoders: [
            ...algoXY(),
            Encoder.of(dim: Dim.label, accessor: (row, _) => row['text']),
          ],
          align: (_, _) => Alignment.center,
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

  AlgoRow _cell(int row, int col, double size, double width, double height) {
    final header = row == 0 || col == 0;
    final highlight =
        step.traceback &&
        (row == 0 && col > 0 && _lcsRight.contains(col - 1) ||
            col == 0 && row > 0 && _lcsLeft.contains(row - 1));
    final value = step.table[row][col];
    final current = step.row == row && step.col == col;
    final dependency = step.deps.contains((row, col));
    final onPath = step.path.contains((row, col));
    final base = Color.lerp(
      const Color(0xfff1f7ff),
      const Color(0xff7fb2f5),
      value / 4,
    )!;
    final background = header
        ? highlight
              ? AlgoColors.greenSoft
              : Colors.transparent
        : current
        ? AlgoColors.amberSoft
        : onPath
        ? AlgoColors.greenSoft
        : dependency
        ? AlgoColors.blueSoft
        : base;
    final border = header
        ? Colors.transparent
        : current
        ? AlgoColors.amber
        : onPath
        ? AlgoColors.green
        : dependency
        ? AlgoColors.blue
        : Colors.transparent;
    final color = header
        ? highlight
              ? const Color(0xff047857)
              : AlgoColors.muted
        : current
        ? const Color(0xffb45309)
        : onPath
        ? const Color(0xff047857)
        : dependency
        ? const Color(0xff1d4ed8)
        : value >= 3
        ? Colors.white
        : const Color(0xff1e3a8a);
    return {
      'id': 'cell-$row-$col',
      'x': (col * (size + 3) + size / 2) / width,
      'y': 1 - (row * (size + 3) + size / 2) / height,
      'size': size,
      'text': row == 0 && col == 0
          ? 'DP'
          : row == 0
          ? _right[col - 1]
          : col == 0
          ? _left[row - 1]
          : value == 0
          ? ''
          : '$value',
      'fontSize': header ? 12.0 : 13.0,
      'color': color,
      'style': PaintStyle(
        fillColor: background,
        strokeColor: border,
        strokeWidth: border == Colors.transparent ? 0 : 1.8,
      ),
    };
  }

  Set<int> get _lcsLeft {
    final result = <int>{};
    for (final (row, _) in step.path) {
      if (row > 0) result.add(row - 1);
    }
    return result;
  }

  Set<int> get _lcsRight {
    final result = <int>{};
    for (final (_, col) in step.path) {
      if (col > 0) result.add(col - 1);
    }
    return result;
  }
}

class _PhaseTab extends StatelessWidget {
  final String text;
  final bool active;
  final Color color;

  const _PhaseTab(this.text, {required this.active, required this.color});

  @override
  Widget build(BuildContext context) {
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

class _DpFooter extends StatelessWidget {
  final DpStep step;

  const _DpFooter({required this.step});

  @override
  Widget build(BuildContext context) {
    final length = step.table.last.last;
    return Row(
      children: [
        Text(
          step.done || step.lcs.isNotEmpty ? '已找到的 LCS：' : 'LCS 长度：$length',
          style: const TextStyle(fontSize: 12, color: AlgoColors.muted),
        ),
        const SizedBox(width: 8),
        if (step.lcs.isNotEmpty)
          ...step.lcs
              .split('')
              .map(
                (char) => Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AlgoColors.greenSoft,
                      border: Border.all(color: AlgoColors.green),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      char,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xff047857),
                      ),
                    ),
                  ),
                ),
              ),
      ],
    );
  }
}

List<DpStep> _buildDpSteps() {
  final rows = _left.length + 1;
  final cols = _right.length + 1;
  final table = List.generate(rows, (_) => List<int>.filled(cols, 0));
  final steps = <DpStep>[];

  steps.add(
    DpStep(
      table: table,
      note: '建立 (${_left.length}+1) × (${_right.length}+1) 的表格，首行与首列填 0',
    ),
  );

  for (var row = 1; row < rows; row++) {
    for (var col = 1; col < cols; col++) {
      final equal = _left[row - 1] == _right[col - 1];
      final deps = <(int, int)>[];
      if (equal) {
        table[row][col] = table[row - 1][col - 1] + 1;
        deps.add((row - 1, col - 1));
      } else {
        deps
          ..add((row - 1, col))
          ..add((row, col - 1));
        table[row][col] = math.max(table[row - 1][col], table[row][col - 1]);
      }
      steps.add(
        DpStep(
          table: table,
          row: row,
          col: col,
          deps: deps,
          note: equal
              ? '${_left[row - 1]} = ${_right[col - 1]}：取左上角 ${table[row - 1][col - 1]} 加 1'
              : '${_left[row - 1]} ≠ ${_right[col - 1]}：取上方 ${table[row - 1][col]} 与左侧 ${table[row][col - 1]} 的较大值',
        ),
      );
    }
  }

  var row = rows - 1;
  var col = cols - 1;
  var lcs = '';
  final path = <(int, int)>[(row, col)];
  steps.add(
    DpStep(
      table: table,
      traceback: true,
      path: path,
      note: '从表格右下角开始回溯，重建最长公共子序列',
    ),
  );

  while (row > 0 && col > 0) {
    if (_left[row - 1] == _right[col - 1]) {
      final char = _left[row - 1];
      lcs = char + lcs;
      row--;
      col--;
      path.insert(0, (row, col));
      steps.add(
        DpStep(
          table: table,
          traceback: true,
          row: row,
          col: col,
          path: path,
          lcs: lcs,
          note: '$char 在两个前缀中相同，写入结果并沿对角线移动',
        ),
      );
    } else if (table[row - 1][col] >= table[row][col - 1]) {
      row--;
      path.insert(0, (row, col));
      steps.add(
        DpStep(
          table: table,
          traceback: true,
          row: row,
          col: col,
          path: path,
          lcs: lcs,
          note: '上方值更大，向上移动',
        ),
      );
    } else {
      col--;
      path.insert(0, (row, col));
      steps.add(
        DpStep(
          table: table,
          traceback: true,
          row: row,
          col: col,
          path: path,
          lcs: lcs,
          note: '左侧值更大，向左移动',
        ),
      );
    }
  }

  steps.add(
    DpStep(
      table: table,
      traceback: true,
      path: path,
      lcs: lcs,
      done: true,
      note: '最长公共子序列为「$lcs」，长度为 ${table.last.last}',
    ),
  );
  return steps;
}
