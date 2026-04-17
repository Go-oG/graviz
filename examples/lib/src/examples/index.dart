import '../model/base.dart';
import 'algorithms/catalog.dart' as alg;
import 'analysis/catalog.dart' as analysis;
import 'animation/catalog.dart' as anim;
import 'annotations/catalog.dart' as annotation;
import 'charts/catalog.dart' as basic;
import 'components/catalog.dart' as component;
import 'creative/catalog.dart' as interesting;
import 'interaction/catalog.dart' as interaction;
import 'maps/catalog.dart' as geo;
import 'performance/catalog.dart' as performance;
import 'relationships/catalog.dart' as relationships;
import 'scenes/catalog.dart' as scene;
import 'style/catalog.dart' as style;
import 'views/catalog.dart' as views;

List<ExampleCatalog> buildExamples() => [
  basic.generalCatalog,
  analysis.analysisCatalog,
  relationships.relationshipCatalog,
  geo.geoCatalog,
  annotation.annotationCatalog,
  views.viewCatalog,
  component.componentCatalog,
  anim.animationCatalog,
  interaction.interactionCatalog,
  alg.algorithmCatalog,
  interesting.interestingCatalog,
  scene.sceneCatalog,
  performance.performanceCatalog,
  style.styleCatalog,
];
