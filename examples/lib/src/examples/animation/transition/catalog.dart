import '../../../model/base.dart';
import 'fade_in.dart' as e1;
import 'path_in.dart' as e0;
import 'scale_in_x.dart' as e2;
import 'scale_in_y.dart' as e3;
import 'wave_in.dart' as e4;
import 'zoom_in.dart' as e5;

final transformGroup = ExampleGroup('入场过渡', [
  e0.pathInExample,
  e1.fadeInExample,
  e2.scaleInXExample,
  e3.scaleInYExample,
  e4.waveInExample,
  e5.zoomInExample,
]);
