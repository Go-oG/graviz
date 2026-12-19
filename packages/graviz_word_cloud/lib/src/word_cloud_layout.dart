import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import 'engine/font_scalar.dart';
import 'engine/image/angle_generator.dart';
import 'engine/model.dart';
import 'engine/word_cloud.dart';

class WordCloudLayout
    extends
        StaticGraphLayout<
          WeightedWord,
          Object,
          WordLayoutAttr,
          NoneLayoutAttr
        > {
  final CollisionMode collisionMode;
  int _layoutVersion = 0;
  Future<void>? _pendingLayout;

  @override
  void stopLayout() {
    _layoutVersion++;
  }

  final FontScalar fontScalar;
  final AngleGenerator? angleGenerator;
  final Fun2<WeightedWord, LabelStyle> style;

  WordCloudLayout({
    this.collisionMode = CollisionMode.pixelPerfect,
    this.fontScalar = const LinearFontScalar(15, 65),
    this.angleGenerator,
    required this.style,
  });

  @override
  NoneLayoutAttr buildEdgeAttr(Edge<Object> edge) => NoneLayoutAttr.none;

  @override
  WordLayoutAttr buildVertexAttr(
    LeafElement ele,
    Vertex<WeightedWord> vertex,
  ) => WordLayoutAttr(vertex.data!)..style = style(vertex.data!);

  @override
  bool get isDynamicLayout => false;

  @override
  Future<void> onLayout(CoreMarkView view, dr, LayoutCallback ref) async {
    // 等待前一轮结束，每个请求保留自己的视图、运行时和完成时机
    final version = _layoutVersion;
    final previous = _pendingLayout;
    final completion = Completer<void>();
    _pendingLayout = completion.future;
    try {
      if (previous != null) await previous;
      if (version != _layoutVersion || view.isDisposed) return;
      final cloud = WordCloud(
        CanvasSize(view.width.toInt(), view.height.toInt()),
        collisionMode: collisionMode,
        fontScalar: fontScalar,
        angleGenerator: angleGenerator,
      );
      final vertices = dr.vertexList
          .where((vertex) => vertex.data != null)
          .toList();
      for (final vertex in vertices) {
        dr.attrOf(vertex.id).placed = false;
      }
      final list = vertices.map((vertex) => vertex.data!).toList();
      final result = await cloud.layoutAsync(
        list,
        textStyle: (index) => dr.attrOf(vertices[index].id).style.textStyle,
      );
      if (version != _layoutVersion || view.isDisposed) return;
      for (var item in result.success) {
        final vertex = vertices[item.sourceIndex];
        dr.attrOf(vertex.id).place(item);
      }
    } finally {
      if (identical(_pendingLayout, completion.future)) {
        _pendingLayout = null;
      }
      completion.complete();
    }
  }
}

final class WordLayoutAttr extends LayoutAttr {
  final WeightedWord word;
  LabelStyle style = LabelStyle();
  bool placed = false;

  double left = 0;
  double top = 0;
  double right = 0;
  double bottom = 0;

  WordLayoutAttr(this.word);

  void place(WordLayoutItem item) {
    placed = true;
    style = style.copyWith(
      textStyle: style.textStyle.copyWith(fontSize: item.fontSize),
      rotate: Angle.radians(item.angle),
      textScale: 1,
    );
    left = item.x.toDouble();
    top = item.y.toDouble();
    right = item.right.toDouble();
    bottom = item.bottom.toDouble();
  }

  @override
  FutureOr<Shape> toShape(
    view,
    element,
    shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) {
    if (!placed) return EmptyShape();
    return TextShape(
      text: word.word,
      labelStyle: style,
      alignPoint: Offset((left + right) / 2, (top + bottom) / 2),
      align: Alignment.center,
    );
  }
}
