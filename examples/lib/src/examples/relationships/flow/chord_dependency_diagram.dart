import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'd3_chord.dart';
import 'flare_dependencies.dart';

// 迁移自 D3 的软件包依赖弦图，箭头从依赖方指向被依赖的软件包
// https://observablehq.com/@d3/chord-dependency-diagram/2
final chordDependencyDiagramExample = ExampleItem.of(
  '依赖弦图 · Flare 软件包',
  'assets/previews/relationships/flow/chord_dependency_diagram.png',
  sourceCode: exampleSources['relationships/flow/chord_dependency_diagram.dart']!,
  builder: (_) =>
      D3ChordAssetDiagram(variant: D3ChordVariant.dependencies, loadData: loadFlareDependencies),
);
