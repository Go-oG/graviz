import '../../../model/base.dart';
import 'a_star.dart' as e0;
import 'bfs_search.dart' as e1;
import 'dfs_search.dart' as e2;
import 'dijkstra.dart' as e3;

final graphSearchGroup = ExampleGroup("图搜索", [
  e0.aStarExample,
  e1.bfsSearchExample,
  e2.dfsSearchExample,
  e3.dijkstraExample,
]);
