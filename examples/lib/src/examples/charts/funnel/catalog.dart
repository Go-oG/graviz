import '../../../model/base.dart';
import 'funnel.dart' as e0;
import 'funnel_annotation.dart' as e5;
import 'funnel_corner.dart' as e1;
import 'mirror_funnel.dart' as e4;
import 'pyramid.dart' as e2;
import 'pyramid_forward.dart' as e3;

final funnelGroup = ExampleGroup('漏斗图', [
  e0.funnelExample,
  e1.funnelCornerExample,
  e2.pyramidExample,
  e3.pyramidForwardExample,
  e4.mirrorFunnelExample,
  e5.funnelAnnotationExample,
]);
