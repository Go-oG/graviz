import 'dart:io';
import 'package:examples/src/examples/algorithms/classic/dynamic_programming.dart';
import 'package:examples/src/examples/algorithms/classic/hanoi.dart';
import 'package:examples/src/examples/algorithms/classic/kmp.dart';
import 'package:examples/src/examples/algorithms/classic/n_queens.dart';
import 'package:examples/src/examples/algorithms/graph/a_star.dart';
import 'package:examples/src/examples/algorithms/graph/bfs_search.dart';
import 'package:examples/src/examples/algorithms/graph/dfs_search.dart';
import 'package:examples/src/examples/algorithms/graph/dijkstra.dart';
import 'package:examples/src/examples/algorithms/numerical/monte_carlo.dart';
import 'package:examples/src/examples/algorithms/numerical/newton_method.dart';
import 'package:examples/src/examples/algorithms/structure/avl_tree.dart';
import 'package:examples/src/examples/algorithms/structure/kmeans.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// 运行方式：flutter test --update-goldens tool/generate_algorithm_previews.dart
// 为算法示例生成侧边栏预览图，输出到 assets/previews/algorithms/
final cases = [
  (name: 'a_star', example: aStarExample, millis: 6000),
  (name: 'bfs', example: bfsSearchExample, millis: 5200),
  (name: 'dfs', example: dfsSearchExample, millis: 5200),
  (name: 'dijkstra', example: dijkstraExample, millis: 6000),
  (name: 'n_queens', example: nQueensExample, millis: 9000),
  (name: 'hanoi', example: hanoiExample, millis: 5600),
  (name: 'kmp', example: kmpExample, millis: 9800),
  (name: 'dp', example: dynamicProgrammingExample, millis: 5200),
  (name: 'avl', example: avlTreeExample, millis: 7600),
  (name: 'kmeans', example: kMeansExample, millis: 5600),
  (name: 'monte_carlo', example: monteCarloExample, millis: 13000),
  (name: 'newton', example: newtonMethodExample, millis: 6500),
];

Future<void> loadFonts() async {
  Future<void> load(String family, String path) async {
    final file = File(path);
    if (!file.existsSync()) return;
    final bytes = await file.readAsBytes();
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
    await loader.load();
  }

  await load('NotoSansSC', 'assets/fonts/NotoSansSC-VariableFont_wght.ttf');
  final exec = File(Platform.resolvedExecutable);
  await load(
    'MaterialIcons',
    '${exec.parent.parent.parent.path}${Platform.pathSeparator}material_fonts'
        '${Platform.pathSeparator}MaterialIcons-Regular.otf',
  );
}

Future<void> pumpFor(WidgetTester tester, int milliseconds) async {
  const slice = 33;
  for (var elapsed = 0; elapsed < milliseconds; elapsed += slice) {
    await tester.pump(const Duration(milliseconds: slice));
  }
}

void main() {
  setUpAll(loadFonts);

  for (final item in cases) {
    testWidgets('preview ${item.name}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(960, 760);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'NotoSansSC'),
          home: Scaffold(body: Builder(builder: (context) => item.example.builder!(context))),
        ),
      );
      await pumpFor(tester, item.millis);
      await tester.tap(find.byTooltip('暂停'));
      await pumpFor(tester, 700);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('../${item.example.imgPath}'));
      await tester.pumpWidget(const SizedBox());
    });
  }
}
