import '../../../model/base.dart';
import 'donut_rose.dart' as e5;
import 'nightingale_rose.dart' as e4;
import 'polar_stack.dart' as e6;
import 'rose.dart' as e0;
import 'rose_label.dart' as e2;
import 'stacked_rose.dart' as e1;
import 'wind_rose.dart' as e3;

final roseGroup = ExampleGroup("玫瑰图", [
  e0.roseExample,
  e1.stackedRoseExample,
  e2.roseLabelExample,
  e3.windRoseExample,
  e4.nightingaleRoseExample,
  e5.donutRoseExample,
  e6.polarStackExample,
]);
