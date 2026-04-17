import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

/// 保存展开状态，不修改原始树的父子关系
class TreeExpansionController<D> extends ChangeNotifier {
  final String Function(TreeNode<D>) nodeIdGetter;
  final int? initialDepth;
  final Map<String, bool> _overrides = {};
  bool? _allExpanded;
  int _version = 0;
  int get version => _version;

  @override
  void notifyListeners() {
    _version++;
    super.notifyListeners();
  }

  TreeExpansionController({required this.nodeIdGetter, this.initialDepth}) {
    if (initialDepth != null && initialDepth! < 0) throw ArgumentError.value(initialDepth, 'initialDepth');
  }

  static Type _typeOf<T>() => T;

  /// 无任何局部覆盖且全局未折叠时可跳过逐节点展开检查
  bool get isAllExpanded =>
      runtimeType == _typeOf<TreeExpansionController<D>>() &&
      _overrides.isEmpty &&
      (_allExpanded == true || (_allExpanded == null && initialDepth == null));

  bool isExpanded(TreeNode<D> node) {
    if (_overrides.isNotEmpty) {
      final override = _overrides[nodeIdGetter(node)];
      if (override != null) return override;
    }
    return _allExpanded ?? (initialDepth == null || node.depth < initialDepth!);
  }

  bool setExpanded(TreeNode<D> node, bool expanded) {
    if (!node.hasChildren || isExpanded(node) == expanded) return false;
    _overrides[nodeIdGetter(node)] = expanded;
    notifyListeners();
    return true;
  }

  bool expand(TreeNode<D> node) => setExpanded(node, true);

  bool collapse(TreeNode<D> node) => setExpanded(node, false);

  bool toggle(TreeNode<D> node) => setExpanded(node, !isExpanded(node));

  bool reveal(TreeNode<D> node) {
    var changed = false;
    for (final ancestor in node.ancestors) {
      if (!isExpanded(ancestor)) {
        _overrides[nodeIdGetter(ancestor)] = true;
        changed = true;
      }
    }
    if (changed) notifyListeners();
    return changed;
  }

  void expandAll() => _setAll(true);

  void collapseAll() => _setAll(false);

  void _setAll(bool expanded) {
    if (_allExpanded == expanded && _overrides.isEmpty) return;
    _allExpanded = expanded;
    _overrides.clear();
    notifyListeners();
  }

  void reset() {
    if (_allExpanded == null && _overrides.isEmpty) return;
    _allExpanded = null;
    _overrides.clear();
    notifyListeners();
  }
}
