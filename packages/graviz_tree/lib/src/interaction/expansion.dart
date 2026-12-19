import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

/// 保存展开状态，不修改原始树的父子关系
class TreeExpansionController<D> extends ChangeNotifier {
  final String Function(TreeNode<D>) nodeIdGetter;
  final int? initialDepth;
  final Map<String, bool> _overrides = {};
  final Map<String, WeakReference<TreeNode<D>>> _sources = {};

  bool _defaultFor(TreeNode<D> node) =>
      _allExpanded ?? (initialDepth == null || node.depth < initialDepth!);

  void _override(TreeNode<D> node, bool value) {
    final id = nodeIdGetter(node);
    _overrides[id] = value;
    _sources[id] = WeakReference(node);
  }

  /// Resolve stable IDs once per revision. Subclasses may implement arbitrary predicates.
  bool Function(TreeNode<D>) resolveFor(
    Tree<D> tree,
    TreeNode<D>? Function(String) lookup,
  ) {
    if (runtimeType != _typeOf<TreeExpansionController<D>>()) return isExpanded;
    if (_overrides.isEmpty) return _defaultFor;
    final resolved = Map<TreeNode<D>, bool>.identity();
    for (final entry in _overrides.entries) {
      final source = _sources[entry.key]?.target;
      final node = identical(source?.tree, tree) ? source : lookup(entry.key);
      if (node != null) resolved[node] = entry.value;
    }
    return (node) => resolved[node] ?? _defaultFor(node);
  }

  bool? _allExpanded;
  int _version = 0;
  int get version => _version;

  @override
  void notifyListeners() {
    _version++;
    super.notifyListeners();
  }

  TreeExpansionController({required this.nodeIdGetter, this.initialDepth}) {
    if (initialDepth != null && initialDepth! < 0) {
      throw ArgumentError.value(initialDepth, 'initialDepth');
    }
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
    return _defaultFor(node);
  }

  bool setExpanded(TreeNode<D> node, bool expanded) {
    if (!node.hasChildren || isExpanded(node) == expanded) return false;
    _override(node, expanded);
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
        _override(ancestor, true);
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
    _sources.clear();
    notifyListeners();
  }

  void reset() {
    if (_allExpanded == null && _overrides.isEmpty) return;
    _allExpanded = null;
    _overrides.clear();
    _sources.clear();
    notifyListeners();
  }
}
