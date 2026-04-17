import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'd3_chord.dart';

// 迁移自 D3 的 Chord diagram II，数据与配色来自 Circos
// https://observablehq.com/@d3/chord-diagram/2
final chordDiagram2Example = ExampleItem.of(
  '弦图 II · 发色关系',
  'assets/previews/relationships/flow/chord_diagram_2.png',
  sourceCode: exampleSources['relationships/flow/chord_diagram_2.dart']!,
  builder: (_) => D3ChordAssetDiagram(
    variant: D3ChordVariant.hair,
    loadData: () => D3ChordData.loadMatrix('assets/data/networks/chord_hair.json'),
  ),
);
