import 'package:graviz/graviz.dart';
import 'package:http/http.dart' as http;

import '../../graviz_tree.dart';

class HttpTreeDataProvider extends TreeDataProvider<TreeDataMap> {
  final String url;
  final bool? useJson;
  final Map<String, String> headers;
  final String delimiter;
  final bool trim;
  final bool skipEmptyLine;
  final String idKey;
  final String parentIdKey;
  final String childrenKey;
  final String valueKey;
  HttpTreeDataProvider(
    this.url, {
    Fun2<TreeNode<TreeDataMap>, String>? idGetter,
    this.useJson,
    this.headers = const {},
    this.delimiter = ',',
    this.trim = true,
    this.skipEmptyLine = true,
    this.idKey = 'id',
    this.parentIdKey = 'parentId',
    this.childrenKey = 'children',
    this.valueKey = 'value',
    super.isolateThreshold,
    super.isolateManager,
  }) : super(idGetter: idGetter ?? mapTreeNodeIdGetter(idKey));

  HttpTreeDataProvider.simple(
    String url, {
    Fun2<TreeNode<TreeDataMap>, String>? idGetter,
    Map<String, String> headers = const {},
    String idKey = 'name',
    String parentIdKey = 'parentId',
    String childrenKey = 'children',
    String valueKey = 'value',
    int isolateThreshold = 512 * 1024,
    IsolateManager? isolateManager,
  }) : this(
         url,
         idGetter: idGetter,
         useJson: true,
         headers: headers,
         idKey: idKey,
         parentIdKey: parentIdKey,
         childrenKey: childrenKey,
         valueKey: valueKey,
         isolateThreshold: isolateThreshold,
         isolateManager: isolateManager,
       );

  HttpTreeDataProvider.rows(
    String url, {
    Fun2<TreeNode<TreeDataMap>, String>? idGetter,
    bool? useJson,
    Map<String, String> headers = const {},
    String delimiter = ',',
    bool trim = true,
    bool skipEmptyLine = true,
    String idKey = 'id',
    String parentIdKey = 'parentId',
    String valueKey = 'value',
    int isolateThreshold = 512 * 1024,
    IsolateManager? isolateManager,
  }) : this(
         url,
         idGetter: idGetter,
         useJson: useJson,
         headers: headers,
         delimiter: delimiter,
         trim: trim,
         skipEmptyLine: skipEmptyLine,
         idKey: idKey,
         parentIdKey: parentIdKey,
         valueKey: valueKey,
         isolateThreshold: isolateThreshold,
         isolateManager: isolateManager,
       );

  Fun2<TreeNode<TreeDataMap>, double> get valueGetter => mapTreeNodeValueGetter(valueKey);

  @override
  Future<Tree<TreeDataMap>> buildTree() {
    return treeFromUrl(
      url,
      useJson: useJson,
      headers: headers,
      delimiter: delimiter,
      trim: trim,
      skipEmptyLine: skipEmptyLine,
      idKey: idKey,
      parentIdKey: parentIdKey,
      childrenKey: childrenKey,
      isolateThreshold: isolateThreshold,
      isolateManager: isolateManager,
    );
  }

  Future<Tree<TreeDataMap>> treeFromUrl(
    String url, {
    bool? useJson,
    Map<String, String> headers = const {},
    String delimiter = ',',
    bool trim = true,
    bool skipEmptyLine = true,
    String idKey = 'id',
    String parentIdKey = 'parentId',
    String childrenKey = 'children',
    int isolateThreshold = 512 * 1024,
    IsolateManager? isolateManager,
  }) async {
    final data = await _fetchText(url, headers: headers);
    if (data.trim().isEmpty) {
      return Tree();
    }

    final shouldUseJson = useJson ?? isJsonString(data);
    if (shouldUseJson) {
      return treeFromJson<TreeDataMap>(
        data,
        builder: mapTreeDataBuilder,
        idKey: idKey,
        parentIdKey: parentIdKey,
        childrenKey: childrenKey,
      );
    }

    return treeFromCsv<TreeDataMap>(
      data,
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

  Future<String> _fetchText(String url, {required Map<String, String> headers}) async {
    try {
      final response = await http.get(Uri.parse(url.trim()), headers: headers);
      if (response.statusCode == 200) {
        return response.body;
      }
    } catch (e, s) {
      logE(e, s);
    }
    return '';
  }
}

HttpTreeDataProvider urlTreeData(
  String url, {
  bool? useJson,
  Map<String, String> headers = const {},
  String delimiter = ',',
  bool trim = true,
  bool skipEmptyLine = true,
  String idKey = 'name',
  String parentIdKey = 'parentId',
  String childrenKey = 'children',
  String valueKey = 'value',
  int isolateThreshold = 512 * 1024,
  IsolateManager? isolateManager,
}) {
  return HttpTreeDataProvider(
    url,
    useJson: useJson,
    headers: headers,
    delimiter: delimiter,
    trim: trim,
    skipEmptyLine: skipEmptyLine,
    idKey: idKey,
    parentIdKey: parentIdKey,
    childrenKey: childrenKey,
    valueKey: valueKey,
    isolateThreshold: isolateThreshold,
    isolateManager: isolateManager,
  );
}
