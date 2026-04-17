import '../../../model/base.dart';
import 'chord.dart';
import 'chord_dependency_diagram.dart';
import 'chord_diagram.dart';
import 'chord_diagram_2.dart';
import 'directed_chord_diagram.dart';
import 'sankey.dart';

final flowGroup = ExampleGroup('弦图与流向', [
  chordExample,
  chordDiagramExample,
  chordDiagram2Example,
  directedChordDiagramExample,
  chordDependencyDiagramExample,
  sankeyOptionsExample,
]);
