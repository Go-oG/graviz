import '../../../model/base.dart';
import 'custom_pattern_with_canvas.dart' as e4;
import 'custom_pattern_with_g_api.dart' as e3;
import 'dots_pattern.dart' as e1;
import 'lines_pattern.dart' as e0;
import 'squares_pattern.dart' as e2;

final patternGroup = ExampleGroup("纹理", [
  e0.linesPatternExample,
  e1.dotsPatternExample,
  e2.squaresPatternExample,
  e3.customPatternWithGApiExample,
  e4.customPatternWithCanvasExample,
]);
