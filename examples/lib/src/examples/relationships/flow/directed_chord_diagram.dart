import 'package:graviz/graviz.dart' show Palette;

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'd3_chord.dart';

// 迁移自 D3 的国家债务有向弦图，单位为十亿美元
// https://observablehq.com/@d3/directed-chord-diagram/2
final directedChordDiagramExample = ExampleItem.of(
  '有向弦图 · 国家债务',
  'assets/previews/relationships/flow/directed_chord_diagram.png',
  sourceCode: exampleSources['relationships/flow/directed_chord_diagram.dart']!,
  builder: (_) => D3ChordAssetDiagram(
    variant: D3ChordVariant.debt,
    loadData: () => D3ChordData.loadLinks(
      'assets/data/networks/chord_debt.csv',
      colors: (_) => Palette.schemeCategory10,
    ),
  ),
);
