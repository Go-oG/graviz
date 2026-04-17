import '../../model/base.dart';
import 'connector/catalog.dart';
import 'line/catalog.dart';
import 'range/catalog.dart';
import 'shape/catalog.dart';
import 'text/catalog.dart';

final annotationCatalog = ExampleCatalog('数据标注', [
  textAnnotationGroup,
  lineAnnotationGroup,
  connectorGroup,
  rangeAnnotationGroup,
  shapeAnnotationGroup,
]);
