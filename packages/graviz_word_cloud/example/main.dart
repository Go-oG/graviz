import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_word_cloud/graviz_word_cloud.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const size = Size(600, 400);
  const colors = [
    Color(0xFFEC4899),
    Color(0xFF14B8A6),
    Color(0xFF8B5CF6),
    Color(0xFF1677FF),
  ];
  const textStyle = TextStyle(fontWeight: FontWeight.w600);

  final cloud = WordCloud(
    CanvasSize(size.width.toInt(), size.height.toInt()),
    fontScalar: const LinearFontScalar(16, 56),
    angleGenerator: AngleGenerator.range(0, 90, 2),
    padding: 2,
  );
  final layout = await cloud.layoutAsync(_words, textStyle: (_) => textStyle);

  // 布局结果为包围盒左上角，绘制时将文本锚点移到中心
  final option = ChartOption(
    coord: [Cartesian(padding: EdgeInsets.zero, axisStyles: noneAxes)],
    toolTip: null,
    interactions: Interactions.none,
    marks: [
      TextMark<WordLayoutItem>(
        dataProvider: ConstDataProvider(layout.success),
        encoders: [
          Encoder.of(dim: Dim.label, accessor: (word, _) => word.word),
        ],
        xFun: (word, _) => Num.fixed(word.x + word.width / 2),
        yFun: (word, _) => Num.fixed(word.y + word.height / 2),
        align: (_, _) => Alignment.center,
        style: (word, _) => LabelStyle(
          rotate: Angle.radians(word.angle),
          textStyle: textStyle.copyWith(
            fontSize: word.fontSize,
            color: colors[word.sourceIndex % colors.length],
          ),
        ),
      ),
    ],
  );

  runApp(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      debugShowCheckedModeBanner: false,
      builder: (_, _) => ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SafeArea(
          child: Center(
            child: FittedBox(
              child: SizedBox(
                width: size.width,
                height: size.height,
                child: Chart(option),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

const _words = [
  WeightedWord('Graviz', 100),
  WeightedWord('Flutter', 92),
  WeightedWord('可视化', 85),
  WeightedWord('图表', 78),
  WeightedWord('Dart', 72),
  WeightedWord('布局', 68),
  WeightedWord('Graph', 62),
  WeightedWord('Tree', 56),
  WeightedWord('Force', 50),
  WeightedWord('Network', 45),
  WeightedWord('Dagre', 40),
  WeightedWord('Chord', 35),
  WeightedWord('Sankey', 32),
  WeightedWord('Circular', 28),
  WeightedWord('MDS', 25),
  WeightedWord('Radial', 22),
  WeightedWord('Hexbin', 20),
  WeightedWord('Venn', 18),
  WeightedWord('Treemap', 16),
  WeightedWord('Sunburst', 14),
  WeightedWord('Pack', 13),
  WeightedWord('Partition', 12),
  WeightedWord('Tidy', 11),
  WeightedWord('Dendrogram', 10),
  WeightedWord('Fishbone', 9),
  WeightedWord('MindMap', 8),
  WeightedWord('Delaunay', 7),
  WeightedWord('Voronoi', 6),
  WeightedWord('Spatial', 5),
  WeightedWord('Geo', 5),
];
