import '../../../model/base.dart';
import 'sunburst.dart' as e0;
import 'sunburst_custom_style.dart' as e3;
import 'sunburst_interaction.dart' as e5;
import 'sunburst_with_color.dart' as e2;
import 'sunburst_with_label.dart' as e1;
import 'sunburst_with_pattern.dart' as e4;
import 'visit_sequence_sunburst.dart';

final sunburstGroup = ExampleGroup('旭日图', [
  e0.sunburstExample,
  e1.sunburstWithLabelExample,
  e2.sunburstWithColorExample,
  e3.sunburstCustomStyleExample,
  e4.sunburstWithPatternExample,
  e5.sunburstInteractionExample,
  visitSequenceSunburstExample,
]);
