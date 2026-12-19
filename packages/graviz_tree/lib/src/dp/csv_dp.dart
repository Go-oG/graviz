import 'package:graviz/graviz.dart';

import '../../graviz_tree.dart';

class CSVTreeDataProvider<RD> extends TreeDataProvider<RD> {
  final String csvData;
  final TreeNodeBuilder<RD> builder;
  final String delimiter;
  final bool trim;
  final bool skipEmptyLine;
  final String idKey;
  final String parentIdKey;

  CSVTreeDataProvider(
    this.csvData, {
    required super.idGetter,
    required this.builder,
    this.delimiter = ',',
    this.trim = true,
    this.skipEmptyLine = true,
    this.idKey = 'id',
    this.parentIdKey = 'parentId',
    super.isolateThreshold,
    super.isolateManager,
  });

  static CSVTreeDataProvider<TreeDataMap> map(
    String csvData, {
    String delimiter = ',',
    bool trim = true,
    bool skipEmptyLine = true,
    String idKey = 'id',
    String parentIdKey = 'parentId',
    int isolateThreshold = 512 * 1024,
    IsolateManager? isolateManager,
  }) {
    return CSVTreeDataProvider<TreeDataMap>(
      csvData,
      idGetter: mapTreeNodeIdGetter(idKey),
      builder: mapTreeDataBuilder,
      delimiter: delimiter,
      trim: trim,
      skipEmptyLine: skipEmptyLine,
      idKey: idKey,
      parentIdKey: parentIdKey,
      isolateThreshold: isolateThreshold,
      isolateManager: isolateManager,
    );
  }

  @override
  Future<Tree<RD>> buildTree() {
    return treeFromCsv(
      csvData,
      builder: builder,
      delimiter: delimiter,
      trim: trim,
      skipEmptyLine: skipEmptyLine,
      idKey: idKey,
      parentIdKey: parentIdKey,
      isolateThreshold: isolateThreshold,
      isolateManager: isolateManager,
    );
  }
}

Future<Tree<RD>> treeFromCsv<RD>(
  String csvData, {
  required TreeNodeBuilder<RD> builder,
  String delimiter = ',',
  bool trim = true,
  bool skipEmptyLine = true,
  String idKey = 'id',
  String parentIdKey = 'parentId',
  int isolateThreshold = 512 * 1024,
  IsolateManager? isolateManager,
}) async {
  final provider = CSVDataProvider(
    csvData,
    delimiter: delimiter,
    trim: trim,
    skipEmptyLine: skipEmptyLine,
    isolateThreshold: isolateThreshold,
    isolateManager: isolateManager,
  );
  try {
    await provider.init();
    return treeFromRows(
      provider.value,
      builder: builder,
      idKey: idKey,
      parentIdKey: parentIdKey,
    );
  } finally {
    provider.dispose();
  }
}

CSVTreeDataProvider<TreeDataMap> csvTreeData(
  String csvData, {
  String delimiter = ',',
  bool trim = true,
  bool skipEmptyLine = true,
  String idKey = 'id',
  String parentIdKey = 'parentId',
  int isolateThreshold = 512 * 1024,
  IsolateManager? isolateManager,
}) {
  return CSVTreeDataProvider.map(
    csvData,
    delimiter: delimiter,
    trim: trim,
    skipEmptyLine: skipEmptyLine,
    idKey: idKey,
    parentIdKey: parentIdKey,
    isolateThreshold: isolateThreshold,
    isolateManager: isolateManager,
  );
}
