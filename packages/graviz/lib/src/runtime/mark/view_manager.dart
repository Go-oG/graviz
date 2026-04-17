import 'package:graviz/graviz.dart';
import 'package:quiver/collection.dart';

class ViewManager implements Disposable {
  final BiMap<Mark, MarkView> _markViewMap = BiMap();
  final Map<Mark, CoordView> _markCoordViewMap = Map.identity();
  final Map<Coord, CoordView> _coordViewMap = Map.identity();
  final List<CoordView> _coordViews = [];
  ViewNode? rootView;

  ViewManager();

  BiMap<Mark, MarkView> get markViewMap => _markViewMap;

  void buildViewTree(Context context, ChartOption option) {
    final oldRoot = rootView;
    final oldParent = oldRoot?.parent;
    final oldCoordViewMap = Map<Coord, CoordView>.identity()..addAll(_coordViewMap);
    final oldMarkViewMap = Map<Mark, MarkView>.identity()..addAll(_markViewMap);

    final runtime = context.compositionRuntime;
    context.encodeManager.syncMarks(runtime.marks);
    final reusedCoordViews = _buildRuntimeCoordViews(
      context,
      runtime.coords,
      runtime.markCoordMap,
      oldCoordViewMap,
    );
    _buildMarkViews(context, runtime.marks, oldMarkViewMap);

    for (final view in reusedCoordViews) {
      _detachFromParent(view);
    }
    final newRoot = runtime.composition.buildCompositionTree(
      context,
      _coordViewMapById(),
    );

    _disposeUnusedMarkViews(oldMarkViewMap.values);

    if (oldParent is RenderAdapter) {
      oldParent.setNewRootView(newRoot);
      newRoot.parent = oldParent;
    } else {
      oldRoot?.dispose();
    }
    rootView = newRoot;

    if (newRoot.parent is RenderAdapter) {
      newRoot.created((newRoot.parent as RenderAdapter).attachInfo);
      newRoot.requestLayout(LayoutReason.dataChange);
    }
  }

  Map<String, ViewNode> _coordViewMapById() {
    return {for (final view in _coordViews) view.coord.id: view};
  }

  Set<CoordView> _buildRuntimeCoordViews(
    Context context,
    List<Coord> coords,
    Map<Mark, Coord> markCoordMap,
    Map<Coord, CoordView> oldCoordViewMap,
  ) {
    final coordViews = <CoordView>[];
    final reusedCoordViews = <CoordView>{};
    _coordViewMap.clear();
    _markCoordViewMap.clear();

    for (final coord in coords) {
      final oldCoordView = oldCoordViewMap.remove(coord);
      final coordView = oldCoordView ?? chartFactory.createCoordView(context, coord);
      if (oldCoordView != null) {
        reusedCoordViews.add(coordView);
      }
      coordViews.add(coordView);
      _coordViewMap[coord] = coordView;
    }

    for (final entry in markCoordMap.entries) {
      final coordView = _coordViewMap[entry.value];
      if (coordView == null) {
        throw StateError(
          'CoordView not found for runtime mark(${entry.key.id}) coord(${entry.value.id}).',
        );
      }
      _markCoordViewMap[entry.key] = coordView;
    }

    _coordViews
      ..clear()
      ..addAll(coordViews);

    for (final coordView in reusedCoordViews) {
      coordView.syncAxisViews();
    }

    return reusedCoordViews;
  }

  CoordView? get coordView => _coordViews.firstOrNull;

  List<CoordView> get coordViews => List.unmodifiable(_coordViews);

  CoordView? coordViewOf(Coord coord) =>
      _coordViewMap[coord] ??
      _findFirstCoordView(
        _coordViews,
        (e) => identical(e.coord, coord) || e.coord == coord,
      );

  CoordView? coordViewById(String id) => _findFirstCoordView(_coordViews, (e) => e.coord.id == id);

  CoordView? coordViewOfMark(Mark mark) => _markCoordViewMap[mark];

  ///创建渲染视图
  void _buildMarkViews(
    Context context,
    List<Mark> marks,
    Map<Mark, MarkView> oldMarkViewMap,
  ) {
    Map<Mark, MarkView> markViewMap = {};

    ///转换Mark到View 并将对应的MarkView添加到CoordLayout
    marks.each((mark, i) {
      final coordView = coordViewOfMark(mark);
      if (coordView == null) {
        throw StateError('CoordView not found for mark(${mark.id}).');
      }
      final oldMarkView = oldMarkViewMap[mark];
      final MarkView markView;
      if (oldMarkView != null && identical(oldMarkView.parent, coordView)) {
        markView = oldMarkView;
        oldMarkViewMap.remove(mark);
      } else {
        markView = chartFactory.createMarkView(context, mark);
      }
      markView.zIndex = i + 1;
      markViewMap[mark] = markView;
      _detachFromParent(markView);
      coordView.addViewInner(markView, relayout: false);
    });
    _markViewMap.clear();
    _markViewMap.addAll(markViewMap);
  }

  void _detachFromParent(ViewNode view) {
    final parent = view.parent;
    if (parent is ViewGroupNode) {
      parent.removeView(view, relayout: false);
    }
  }

  void _disposeUnusedMarkViews(Iterable<MarkView> views) {
    for (final view in views) {
      _detachFromParent(view);
      view.dispose();
    }
  }

  @override
  void dispose() {
    _markViewMap.clear();
    _markCoordViewMap.clear();
    _coordViewMap.clear();
    _coordViews.clear();
    rootView?.dispose();
    rootView = null;
  }
}

CoordView? _findFirstCoordView(
  Iterable<CoordView> views,
  bool Function(CoordView view) test,
) {
  for (final view in views) {
    if (test(view)) {
      return view;
    }
  }
  return null;
}
