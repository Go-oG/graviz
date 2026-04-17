import 'package:graviz/graviz.dart';

///一次布局执行所需的运行时数据
///WD表示布局输入数据类型
///V和E分别表示顶点与边的数据类型
///VL和EL分别表示顶点与边的布局属性类型
abstract class LayoutRuntime<WD, V, E, VL extends LayoutAttr, EL extends LayoutAttr> {
  ///当前运行时所属的Mark
  final Mark mark;

  ///当前图表上下文
  final Context context;

  ///布局算法使用的输入数据
  final WD data;

  const LayoutRuntime({required this.mark, required this.data, required this.context});

  ///获取顶点对应的布局属性
  VL operator [](V v);

  ///更新顶点对应的布局属性
  void operator []=(V key, VL v);

  ///获取顶点数据对应的渲染元素
  LeafElement? element(V value);

  ///参与顶点绘制和命中检测的元素
  Iterable<MarkElement> get vertexElementList;

  ///参与边绘制和命中检测的元素
  Iterable<MarkElement> get edgeElementList;

  ///由当前布局运行时创建并负责管理的派生元素
  ///数据源提供的LeafElement不应包含在内
  Iterable<MarkElement> get ownedElementList => edgeElementList;

  ///获取边对应的布局属性
  EL edgeAttr(E e);
}

///普通Mark使用的布局运行时
///顶点可以是数据节点也可以是布局算法生成的组合节点
class MarkLayoutRuntime<D> extends LayoutRuntime<List<D>, D, Object?, LayoutAttr, LayoutAttr> {
  ///数据管理器创建的原始节点
  final List<LeafElement> sourceElementList;

  ///布局完成后作为顶点绘制的元素
  final List<MarkElement> _vertexElementList;

  ///布局完成后作为边绘制的元素
  final List<MarkElement> _edgeElementList;

  ///由本运行时负责释放的派生元素
  final List<MarkElement> _ownedElementList;

  MarkLayoutRuntime({
    required super.mark,
    required super.context,
    required super.data,
    required this.sourceElementList,
    required List<MarkElement> vertexElementList,
    List<MarkElement> edgeElementList = const [],
    List<MarkElement> ownedElementList = const [],
  }) : _vertexElementList = vertexElementList,
       _edgeElementList = edgeElementList,
       _ownedElementList = ownedElementList;

  ///按原始数据获取对应节点的布局属性
  @override
  LayoutAttr operator [](D? value) {
    final attr = element(value)?.attr;
    if (attr == null) {
      throw StateError('Can not find layout attr for value: $value');
    }
    return attr;
  }

  ///按原始数据更新对应节点的布局属性
  @override
  void operator []=(D? key, LayoutAttr value) {
    final target = element(key);
    if (target == null) {
      throw StateError('Can not find layout element for value: $key');
    }
    target.attr = value;
  }

  ///按对象标识或相等性查找原始节点
  @override
  LeafElement? element(D? value) {
    for (final element in sourceElementList) {
      final origin = element.datum.origin;
      if (identical(origin, value) || origin == value) {
        return element;
      }
    }
    return null;
  }

  ///获取边元素当前持有的布局属性
  @override
  LayoutAttr edgeAttr(Object? edge) {
    if (edge is MarkElement && edge.attr != null) {
      return edge.attr!;
    }
    throw StateError('Can not find layout attr for edge: $edge');
  }

  @override
  Iterable<MarkElement> get vertexElementList => _vertexElementList;

  @override
  Iterable<MarkElement> get edgeElementList => _edgeElementList;

  @override
  Iterable<MarkElement> get ownedElementList => _ownedElementList;
}
