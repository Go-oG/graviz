import '../../model/base.dart';
import 'axis/catalog.dart' as g1;
import 'label/catalog.dart';
import 'legend/catalog.dart';
import 'scrollbar/catalog.dart';
import 'slider/catalog.dart';
import 'title/catalog.dart';
import 'tooltip/catalog.dart';

final componentCatalog = ExampleCatalog("组件", [
  titleGroup,
  g1.axisGroup,
  legendGroup,
  tooltipGroup,
  labelGroup,
  scrollbarGroup,
  sliderGroup,
]);
