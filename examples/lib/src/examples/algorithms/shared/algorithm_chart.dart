import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart' hide Stack;

typedef AlgoRow = Map<String, Object?>;
typedef AlgoProviders = Map<String, DataProvider<AlgoRow>>;

/// 持有稳定的数据源，让算法切换步骤时由 Graviz 更新图元并执行补间动画
class AlgoChart extends StatefulWidget {
  final Map<String, List<AlgoRow>> data;
  final ChartOption Function(AlgoProviders providers) optionBuilder;
  final Object? layoutKey;

  const AlgoChart({
    super.key,
    required this.data,
    required this.optionBuilder,
    this.layoutKey,
  });

  @override
  State<AlgoChart> createState() => _AlgoChartState();
}

class _AlgoChartState extends State<AlgoChart> {
  late final AlgoProviders _providers = {
    for (final entry in widget.data.entries)
      entry.key: DataProvider.of<AlgoRow>(
        entry.value,
        idGetter: (row) => row['id'] as String,
      ),
  };
  late ChartOption _option = widget.optionBuilder(_providers);

  @override
  void didUpdateWidget(covariant AlgoChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    for (final entry in widget.data.entries) {
      if (!identical(entry.value, oldWidget.data[entry.key])) {
        _providers[entry.key]!.setData(entry.value);
      }
    }
    if (widget.layoutKey != oldWidget.layoutKey) {
      _option = widget.optionBuilder(_providers);
    }
  }

  @override
  void dispose() {
    for (final provider in _providers.values) {
      provider.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Chart(_option);
}

/// 固定值域避免算法步骤的数据变化导致画面自动缩放
List<Encoder<AlgoRow>> algoXY({
  List<double> xDomain = const [0, 1],
  List<double> yDomain = const [0, 1],
}) => [
  keyOf((row) => row['id']),
  xOf((row) => row['x'], scale: ScaleSpec(domains: xDomain, nice: false, start0: false)),
  yOf((row) => row['y'], scale: ScaleSpec(domains: yDomain, nice: false, start0: false)),
];

const algoUpdateAnimation = AnimationSpec(
  enter: null,
  update: AnimData(
    animation: MorphAnimation(),
    duration: Duration(milliseconds: 380),
    curve: Curves.easeInOutCubic,
    threshold: 0,
  ),
  exit: null,
);

/// 尺寸通道默认映射到主题范围，显式指定相同值域和值范围以保留像素尺寸
const algoPixelScale = ScaleSpec(
  type: ScaleType.linear,
  domains: [0, 1000],
  ranges: [0, 1000],
  nice: false,
  start0: false,
);

ChartOption algoChartOption(
  List<Mark> marks, {
  EdgeInsets padding = EdgeInsets.zero,
}) => ChartOption(
  padding: padding,
  coord: [
    Cartesian(
      axisStyles: noneAxes,
      padding: EdgeInsets.zero,
    ),
  ],
  marks: marks,
  animation: AnimationSpec.none,
  interactions: Interactions.none,
  toolTip: null,
);

/// 背景点阵也使用散点图元，保持同一套坐标和裁剪规则
List<AlgoRow> algoDotGrid(Size size) => [
  if (size.width > 0 && size.height > 0)
    for (var x = 26.0; x < size.width; x += 26)
      for (var y = 26.0; y < size.height; y += 26)
        {'id': 'dot-$x-$y', 'x': x / size.width, 'y': y / size.height},
];

PointMark<AlgoRow> algoGridMark(DataProvider<AlgoRow> provider) =>
    PointMark<AlgoRow>(
      id: 'grid',
      dataProvider: provider,
      animation: AnimationSpec.none,
      encoders: [
        ...algoXY(),
        ...sizeValue(2.4),
        colorValue(Color(0xffeef3f9)),
      ],
    );
