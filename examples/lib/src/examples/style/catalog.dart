import '../../model/base.dart';
import 'graphic/catalog.dart' as g3;
import 'pattern/catalog.dart' as g2;
import 'rough/catalog.dart' as g1;
import 'themes/catalog.dart' as g0;

final styleCatalog = ExampleCatalog("风格", [
  g0.themeGroup,
  g1.roughGroup,
  g2.patternGroup,
  g3.graphicGroup,
]);
