import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'd3_chord.dart';

// 迁移自 D3 的手机品牌迁移弦图
// https://observablehq.com/@d3/chord-diagram
final chordDiagramExample = ExampleItem.of(
  '弦图 · 手机品牌迁移',
  'assets/previews/relationships/flow/chord_diagram.png',
  sourceCode: exampleSources['relationships/flow/chord_diagram.dart']!,
  builder: (_) => D3ChordAssetDiagram(
    variant: D3ChordVariant.brands,
    loadData: () => D3ChordData.loadMatrix('assets/data/networks/chord_brands.json'),
  ),
);
