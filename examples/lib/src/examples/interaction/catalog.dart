import '../../model/base.dart';
import 'brush/catalog.dart' as g3;
import 'component/catalog.dart' as g2;
import 'data/catalog.dart' as g4;
import 'element/catalog.dart' as g0;
import 'event/catalog.dart' as g1;
import 'other/catalog.dart' as g5;

final interactionCatalog = ExampleCatalog("交互", [
  g0.elementGroup,
  g1.eventGroup,
  g2.componentGroup,
  g3.brushGroup,
  g4.dataGroup,
  g5.otherGroup,
]);
