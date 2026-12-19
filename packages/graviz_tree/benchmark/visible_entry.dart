import 'dart:io';

import 'package:graviz_tree/graviz_tree.dart';

import 'tree_benchmark.dart' as workload;

Future<void> main() => workload.benchmark(
  Platform.environment['TREE_VISIBLE'] == '1'
      ? (tree, expansion) => VisibleTreeDataProvider(tree, expansionController: expansion)
      : null,
);
