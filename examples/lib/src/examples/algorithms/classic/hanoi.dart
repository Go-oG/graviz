import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart' hide Stack;

import '../../source_code.g.dart';
import '../shared/algorithm_chart.dart';
import '../shared/algorithm_scene.dart';

const _diskCount = 4;

const _pegCount = 3;

const _pegNames = ['A', 'B', 'C'];

const _diskColors = [
  Color(0xff60a5fa),
  Color(0xff818cf8),
  Color(0xffa78bfa),
  Color(0xffc084fc),
  Color(0xffe879f9),
];

final _steps = _buildHanoiSteps();

final hanoiExample = ExampleItem.of(
  '汉诺塔',
  'assets/previews/algorithms/classic/hanoi.png',
  sourceCode: exampleSources['algorithms/classic/hanoi.dart']!,
  builder: (_) => AlgorithmScene(
    stepCount: _steps.length,
    stepBuilder: (context, step) => _HanoiView(step: _steps[step]),
  ),
);

class HanoiStep {
  final List<List<int>> pegs;
  final int? disk;
  final int? from;
  final int? to;
  final int moveIndex;
  final String note;

  HanoiStep({
    required List<List<int>> pegs,
    required this.moveIndex,
    this.disk,
    this.from,
    this.to,
    required this.note,
  }) : pegs = List.unmodifiable(pegs.map(List<int>.unmodifiable));
}

class _HanoiView extends StatelessWidget {
  final HanoiStep step;

  const _HanoiView({required this.step});

  @override
  Widget build(BuildContext context) {
    final total = (1 << _diskCount) - 1;
    return AlgoStage(
      header: AlgoHeader(
        note: step.note,
        detail:
            '$_diskCount 个圆盘 · 最少 $total 步 · 当前第 ${step.moveIndex} / $total 步',
        legend: const [
          AlgoLegendChip(AlgoColors.blue, '小圆盘'),
          AlgoLegendChip(AlgoColors.purple, '大圆盘'),
        ],
      ),
      child: AlgoCanvasFrame(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
        child: LayoutBuilder(
          builder: (context, constraints) =>
              _HanoiBoard(step: step, size: constraints.biggest),
        ),
      ),
    );
  }
}

class _HanoiBoard extends StatelessWidget {
  final HanoiStep step;
  final Size size;

  const _HanoiBoard({required this.step, required this.size});

  @override
  Widget build(BuildContext context) {
    final baseY = size.height - 30;
    final pegCenters = [
      for (var i = 0; i < _pegCount; i++)
        size.width * (i * 2 + 1) / (_pegCount * 2),
    ];
    final diskHeight = (size.height * 0.09).clamp(12.0, 22.0);
    final maxDiskWidth = size.width / _pegCount * 0.84;
    final minDiskWidth = maxDiskWidth * 0.44;
    final rodTop = (size.height * 0.18).clamp(
      0.0,
      (baseY - diskHeight * _diskCount).clamp(0.0, double.infinity),
    );
    final diskGap = 2.0;
    final pieces = <AlgoRow>[
      {
        'id': 'base',
        'x': 0.5,
        'y': 1 - (baseY + 5) / size.height,
        'width': size.width * 0.92,
        'height': 10.0,
        'shape': const RectShapeSpec.radius(Corner.all(5)),
        'style': const PaintStyle.fill(fillColor: Color(0xffcbd5e1)),
      },
      for (var peg = 0; peg < _pegCount; peg++)
        {
          'id': 'peg-$peg',
          'x': pegCenters[peg] / size.width,
          'y': 1 - (rodTop + baseY + 5) / 2 / size.height,
          'width': 8.0,
          'height': baseY - rodTop + 5,
          'shape': const RectShapeSpec.radius(Corner.all(4)),
          'style': const PaintStyle.fill(fillColor: Color(0xffdbe3ee)),
        },
    ];
    final labels = <AlgoRow>[
      for (var peg = 0; peg < _pegCount; peg++)
        {
          'id': 'peg-label-$peg',
          'x': pegCenters[peg] / size.width,
          'y': 1 - (baseY + 20) / size.height,
          'text': _pegNames[peg],
          'color': AlgoColors.muted,
          'fontSize': 13.0,
        },
    ];
    for (var peg = 0; peg < step.pegs.length; peg++) {
      for (final (index, disk) in step.pegs[peg].indexed) {
        final width =
            minDiskWidth +
            (disk - 1) * (maxDiskWidth - minDiskWidth) / (_diskCount - 1);
        final x = pegCenters[peg] / size.width;
        final y =
            1 -
            (baseY -
                    (index + 1) * (diskHeight + diskGap) -
                    8 +
                    diskHeight / 2) /
                size.height;
        final color = _diskColors[(disk - 1) % _diskColors.length];
        pieces.add({
          'id': 'disk-$disk',
          'x': x,
          'y': y,
          'width': width,
          'height': diskHeight,
          'shape': RectShapeSpec.radius(Corner.all(diskHeight / 2)),
          'style': PaintStyle.fill(
            fillGradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color.withValues(alpha: 0.92), color],
            ),
            shadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.28),
                blurRadius: 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
        });
        labels.add({
          'id': 'disk-label-$disk',
          'x': x,
          'y': y,
          'text': '$disk',
          'color': Colors.white,
          'fontSize': 10.0,
        });
      }
    }
    const animation = AnimationSpec(
      enter: null,
      update: AnimData(
        animation: MorphAnimation(),
        duration: Duration(milliseconds: 480),
        curve: Curves.easeInOutCubic,
        threshold: 0,
      ),
      exit: null,
    );
    return AlgoChart(
      data: {'pieces': pieces, 'labels': labels},
      optionBuilder: (providers) => algoChartOption([
        PointMark<AlgoRow>(
          id: 'pieces',
          dataProvider: providers['pieces']!,
          animation: animation,
          encoders: [
            ...algoXY(),
            Encoder.of(dim: Dim.shape, accessor: (row, _) => row['shape']),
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
          animation: animation,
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
            ),
          ),
        ),
      ]),
    );
  }
}

List<HanoiStep> _buildHanoiSteps() {
  final moves = <({int disk, int from, int to})>[];
  void solve(int count, int from, int to, int via) {
    if (count == 0) {
      return;
    }
    solve(count - 1, from, via, to);
    moves.add((disk: count, from: from, to: to));
    solve(count - 1, via, to, from);
  }

  solve(_diskCount, 0, _pegCount - 1, 1);

  final pegs = <List<int>>[
    [for (var disk = _diskCount; disk >= 1; disk--) disk],
    [],
    [],
  ];
  final steps = <HanoiStep>[
    HanoiStep(pegs: pegs, moveIndex: 0, note: '初始状态：所有圆盘按大小叠放在 A 柱'),
  ];

  for (var index = 0; index < moves.length; index++) {
    final move = moves[index];
    pegs[move.from].removeLast();
    pegs[move.to].add(move.disk);
    steps.add(
      HanoiStep(
        pegs: pegs,
        moveIndex: index + 1,
        disk: move.disk,
        from: move.from,
        to: move.to,
        note:
            '将圆盘 ${move.disk} 从 ${_pegNames[move.from]} 柱移到 ${_pegNames[move.to]} 柱',
      ),
    );
  }
  return steps;
}
