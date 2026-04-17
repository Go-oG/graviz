import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

/// 从本地 JSON 资源构建树，保留示例的节点标识和子节点字段
class AssetTreeDataProvider extends TreeDataProvider<TreeDataMap> {
  final String asset;
  final String idKey;
  final String parentIdKey;
  final String childrenKey;

  AssetTreeDataProvider(
    this.asset, {
    Fun2<TreeNode<TreeDataMap>, String>? idGetter,
    this.idKey = 'name',
    this.parentIdKey = 'parentId',
    this.childrenKey = 'children',
  }) : super(idGetter: idGetter ?? mapTreeNodeIdGetter(idKey));

  @override
  Future<Tree<TreeDataMap>> buildTree() async => treeFromJson<TreeDataMap>(
    await rootBundle.loadString(asset),
    builder: mapTreeDataBuilder,
    idKey: idKey,
    parentIdKey: parentIdKey,
    childrenKey: childrenKey,
  );
}
