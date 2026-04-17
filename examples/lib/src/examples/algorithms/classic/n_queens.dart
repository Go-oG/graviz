import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart' hide Stack;

import '../../source_code.g.dart';
import '../shared/algorithm_chart.dart';
import '../shared/algorithm_scene.dart';

const _queenCount = 8;

final _steps = _buildQueensSteps();

final nQueensExample = ExampleItem.of(
  'N 皇后',
  'assets/previews/algorithms/classic/n_queens.png',
  sourceCode: exampleSources['algorithms/classic/n_queens.dart']!,
  builder: (_) => AlgorithmScene(
    stepCount: _steps.length,
    stepDuration: const Duration(milliseconds: 260),
    initialSpeed: 2,
    accentColor: AlgoColors.purple,
    stepBuilder: (context, step) => _QueensView(step: _steps[step]),
  ),
);

class QueensStep {
  final List<int> queens;
  final int row;
  final int col;
  final List<int> rejected;
  final bool backtrack;
  final bool solved;
  final String note;

  QueensStep({
    required List<int> queens,
    required this.row,
    required this.col,
    Iterable<int> rejected = const [],
    this.backtrack = false,
    this.solved = false,
    required this.note,
  }) : queens = List.unmodifiable(queens),
       rejected = List.unmodifiable(rejected);
}

class _QueensView extends StatelessWidget {
  final QueensStep step;

  const _QueensView({required this.step});

  @override
  Widget build(BuildContext context) {
    final placed = step.queens.where((col) => col >= 0).length;
    return AlgoStage(
      header: AlgoHeader(
        note: step.note,
        detail:
            '8 皇后 · 回溯法 · 已放置 $placed / $_queenCount'
            '${step.rejected.isEmpty ? '' : ' · 本行跳过 ${step.rejected.length} 列'}',
        legend: const [
          AlgoLegendChip(AlgoColors.purple, '皇后'),
          AlgoLegendChip(AlgoColors.amber, '当前尝试'),
          AlgoLegendChip(AlgoColors.red, '不可放置'),
        ],
      ),
      child: Center(
        child: AspectRatio(aspectRatio: 1, child: _QueensBoard(step: step)),
      ),
    );
  }
}

class _QueensBoard extends StatelessWidget {
  final QueensStep step;

  const _QueensBoard({required this.step});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: step.solved ? AlgoColors.green : AlgoColors.line,
        width: step.solved ? 2 : 1,
      ),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: LayoutBuilder(builder: _buildChart),
    ),
  );

  Widget _buildChart(BuildContext context, BoxConstraints constraints) {
    final count = step.queens.length;
    final cellSize = constraints.biggest.shortestSide / count;
    final cells = <AlgoRow>[];
    final queens = <AlgoRow>[];
    final rejected = <AlgoRow>[];
    for (var row = 0; row < count; row++) {
      for (var col = 0; col < count; col++) {
        final current = step.row == row && step.col == col;
        cells.add({
          'id': 'cell-$row-$col',
          'x': (col + 0.5) / count,
          'y': 1 - (row + 0.5) / count,
          'size': (cellSize - 4).clamp(0.0, double.infinity),
          'style': PaintStyle(
            fillColor: current
                ? AlgoColors.amberSoft
                : (row + col).isOdd
                ? const Color(0xffd3dfef)
                : Colors.white,
            strokeColor: current ? AlgoColors.amber : Colors.transparent,
            strokeWidth: 2,
          ),
        });
        if (step.row == row && !step.backtrack && step.rejected.contains(col)) {
          for (var diagonal = 0; diagonal < 2; diagonal++) {
            rejected.add({
              'id': 'rejected-$row-$col-$diagonal',
              'x': [(col + 0.34) / count, (col + 0.66) / count],
              'y': diagonal == 0
                  ? [1 - (row + 0.34) / count, 1 - (row + 0.66) / count]
                  : [1 - (row + 0.66) / count, 1 - (row + 0.34) / count],
            });
          }
        }
      }
      final col = step.queens[row];
      if (col < 0) continue;
      queens.add({
        'id': 'queen-$row',
        'x': (col + 0.5) / count,
        'y': 1 - (row + 0.5) / count,
        'size': cellSize * 0.62,
        'crownWidth': cellSize * 0.62 * 0.52,
        'crownHeight': cellSize * 0.62 * 0.4,
        'style': PaintStyle.fill(
          fillGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: step.solved
                ? const [Color(0xff34d399), Color(0xff059669)]
                : const [Color(0xffa78bfa), Color(0xff7c3aed)],
          ),
        ),
      });
    }
    const tokenAnimation = AnimationSpec(
      enter: AnimData(
        animation: FadeInAnimation(),
        duration: Duration(milliseconds: 180),
      ),
      update: AnimData(
        animation: MorphAnimation(),
        duration: Duration(milliseconds: 180),
        threshold: 0,
      ),
      exit: AnimData(
        animation: FadeOutAnimation(),
        duration: Duration(milliseconds: 180),
      ),
    );
    return AlgoChart(
      data: {'cells': cells, 'queens': queens, 'rejected': rejected},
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
        LinkMark<AlgoRow>(
          id: 'rejected',
          dataProvider: providers['rejected']!,
          animation: AnimationSpec.none,
          encoders: [
            ...algoXY(),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.stroke(
                strokeColor: Color(0x80eb5757),
                strokeWidth: 2.5,
              ),
            ),
          ],
        ),
        PointMark<AlgoRow>(
          id: 'queens',
          dataProvider: providers['queens']!,
          animation: tokenAnimation,
          encoders: [
            ...algoXY(),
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
        PointMark<AlgoRow>(
          id: 'crowns',
          dataProvider: providers['queens']!,
          animation: tokenAnimation,
          shapeBuilder: _crownShape,
          encoders: [
            ...algoXY(),
            Encoder.of(
              dim: Dim.width,
              accessor: (row, _) => row['crownWidth'],
              scale: algoPixelScale,
            ),
            Encoder.of(
              dim: Dim.height,
              accessor: (row, _) => row['crownHeight'],
              scale: algoPixelScale,
            ),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.fill(fillColor: Colors.white),
            ),
          ],
        ),
      ]),
    );
  }
}

/// 皇冠使用 Graviz 形状构建器，位置、样式和动画由图元管理
Shape _crownShape(MarkView view, ShapeSpec type, ShapeDesc desc) {
  final rect = desc.boundary.asRect;
  const outline = [
    Offset(0.06, 0.82),
    Offset(0.16, 0.24),
    Offset(0.36, 0.56),
    Offset(0.5, 0.08),
    Offset(0.64, 0.56),
    Offset(0.84, 0.24),
    Offset(0.94, 0.82),
  ];
  final path = Path();
  for (final (i, p) in outline.indexed) {
    final x = rect.left + p.dx * rect.width;
    final y = rect.top + p.dy * rect.height;
    i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
  }
  path.close();
  path.addRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(
        rect.left + rect.width * 0.08,
        rect.top + rect.height * 0.88,
        rect.width * 0.84,
        rect.height * 0.1,
      ),
      const Radius.circular(1.5),
    ),
  );
  return PathShape(path, true);
}

List<QueensStep> _buildQueensSteps() {
  const count = _queenCount;
  final steps = <QueensStep>[];
  final queens = List<int>.filled(count, -1);

  bool safe(int row, int col) {
    for (var r = 0; r < row; r++) {
      final c = queens[r];
      if (c == col || (c - col).abs() == (row - r)) {
        return false;
      }
    }
    return true;
  }

  bool solve(int row) {
    if (row == count) {
      steps.add(
        QueensStep(
          queens: queens,
          row: count - 1,
          col: queens[count - 1],
          solved: true,
          note: '找到一组解：每行、每列、每条对角线上都只有一位皇后',
        ),
      );
      return true;
    }

    final rejected = <int>[];
    for (var col = 0; col < count; col++) {
      if (!safe(row, col)) {
        rejected.add(col);
        continue;
      }
      queens[row] = col;
      steps.add(
        QueensStep(
          queens: queens,
          row: row,
          col: col,
          rejected: rejected,
          note: '第 ${row + 1} 行第 ${col + 1} 列安全，放置皇后',
        ),
      );
      if (solve(row + 1)) {
        return true;
      }
      queens[row] = -1;
      steps.add(
        QueensStep(
          queens: queens,
          row: row,
          col: col,
          backtrack: true,
          note: '第 ${row + 1} 行第 ${col + 1} 列后续无解，回溯并移除皇后',
        ),
      );
    }
    return false;
  }

  steps.add(
    QueensStep(queens: queens, row: 0, col: -1, note: '从第 1 行开始，逐行寻找安全的列'),
  );
  solve(0);
  return steps;
}
