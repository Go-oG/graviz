import '../../model/base.dart';
import 'facet/facet.dart';
import 'repeat/repeat.dart';
import 'single/catalog.dart';
import 'space/catalog.dart';

final viewCatalog = ExampleCatalog('视图与布局', [
  singleViewGroup,
  spaceGroup,
  facetGroup,
  repeatGroup,
]);
