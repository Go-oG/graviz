import '../../../model/base.dart';
import 'donut.dart' as e5;
import 'donut_base.dart' as e1;
import 'pie.dart' as e3;
import 'pie_base.dart' as e0;
import 'pie_base_facet.dart' as e2;
import 'pie_donut_text.dart' as e4;
import 'pie_hover_scale.dart' as e9;
import 'spider_label.dart' as e6;
import 'spider_label_overlap.dart' as e7;

final pieGroup = ExampleGroup("饼图", [
  e0.pieBaseExample,
  e1.donutBaseExample,
  e2.pieBaseFacetExample,
  e3.pieExample,
  e4.pieDonutTextExample,
  e5.donutExample,
  e6.spiderLabelExample,
  e7.spiderLabelOverlapExample,
  e9.pieHoverScaleExample,
]);
