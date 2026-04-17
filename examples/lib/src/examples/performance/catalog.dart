import '../../model/base.dart';
import 'performance_lab_page.dart';

final performanceGroup = ExampleGroup('性能实验室', [
  performanceLabExample,
]);

final performanceCatalog = ExampleCatalog('性能压测', [performanceGroup]);
