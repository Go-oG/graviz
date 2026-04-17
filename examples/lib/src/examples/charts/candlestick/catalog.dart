import '../../../model/base.dart';
import 'stock.dart' as e0;
import 'stock_area.dart' as e2;
import 'stock_basic.dart' as e1;

final candlestickGroup = ExampleGroup('股票图', [
  e0.stockExample,
  e1.stockBasicExample,
  e2.stockAreaExample,
]);
