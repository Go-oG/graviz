import 'package:flutter/rendering.dart';
import 'package:graviz/graviz.dart';

class LayerBuilder {
  static final _typeList = [
    LayerType.offset,
    LayerType.transform,
    LayerType.clipPath,
    LayerType.clipRRect,
    LayerType.clipRect,
    LayerType.clipRS,
    LayerType.colorFilter,
    LayerType.opacity,
    LayerType.container,
  ];

  final Map<LayerType, LayerOp> _layerMap = {};
  final List<LayerOp> _opList = [];
  bool _opListDirty = true;

  void setOffset(Offset? offset) {
    if (offset == null || offset == Offset.zero) {
      _removeLayer(LayerType.offset);
      return;
    }
    final layer = _layerOf(LayerType.offset, () => OffsetOp(offset: offset));
    layer.offset = offset;
  }

  void setTransform(Matrix4? matrix4, [Offset offset = Offset.zero]) {
    if (matrix4 == null || matrix4.isIdentity()) {
      _removeLayer(LayerType.transform);
      return;
    }
    final layer = _layerOf(LayerType.transform, () => TransformOp(matrix4));
    layer.offset = offset;
    layer.transform = matrix4;
  }

  void setOpacity(double opacity, [Offset offset = Offset.zero]) {
    if (opacity.isNaN) {
      return setAlpha(0, offset);
    }
    return setAlpha((opacity.clamp(0.0, 1.0) * 255).round(), offset);
  }

  void setAlpha(int alpha, [Offset offset = Offset.zero]) {
    alpha = alpha.clamp(0, 255);
    if (alpha >= 255) {
      _removeLayer(LayerType.opacity);
      return;
    }
    final layer = _layerOf(LayerType.opacity, () => OpacityOp(alpha));
    layer.offset = offset;
    layer.alpha = alpha;
  }

  void setClip({Clipper? clip, Offset offset = Offset.zero}) {
    if (clip == null) {
      _removeLayer(LayerType.clipRRect);
      _removeLayer(LayerType.clipRect);
      _removeLayer(LayerType.clipPath);
      _removeLayer(LayerType.clipRS);
      return;
    }

    if (clip is PathClipper) {
      final layer = _layerOf(LayerType.clipPath, () => ClipPathOp(clip.path));
      layer.offset = offset;
      layer.clipPath = clip.path;
      _removeLayer(LayerType.clipRRect);
      _removeLayer(LayerType.clipRect);
      _removeLayer(LayerType.clipRS);
      return;
    }
    _removeLayer(LayerType.clipPath);

    if (clip is RRectClipper) {
      final layer = _layerOf(LayerType.clipRRect, () => ClipRRectOp(clip.rect));
      layer.offset = offset;
      layer.clipRRect = clip.rect;
      _removeLayer(LayerType.clipRect);
      _removeLayer(LayerType.clipRS);
      return;
    }
    _removeLayer(LayerType.clipRRect);

    if (clip is RectClipper) {
      final layer = _layerOf(LayerType.clipRect, () => ClipRectOp(clip.rect));
      layer.offset = offset;
      layer.clipRect = clip.rect;
      _removeLayer(LayerType.clipRS);
      return;
    }
    _removeLayer(LayerType.clipRect);

    if (clip is RSuperellipseClipper) {
      final layer = _layerOf(LayerType.clipRS, () => ClipRSOp(clip.rSuperellipse));
      layer.offset = offset;
      layer.rs = clip.rSuperellipse;
      return;
    }
    _removeLayer(LayerType.clipRS);
  }

  void setColorFilter(ColorFilter? filter, [Offset offset = Offset.zero]) {
    if (filter == null) {
      _removeLayer(LayerType.colorFilter);
      return;
    }
    final layer = _layerOf(LayerType.colorFilter, () => ColorFilterOp(filter));
    layer.offset = offset;
    layer.filter = filter;
    return;
  }

  void applyLayer(PaintingContext context, Offset offset, PaintingCall painter) {
    _applyRecursive(_orderedOps(), 0, context, offset, painter);
  }

  void clear() {
    if (_layerMap.isEmpty) {
      return;
    }
    for (final op in _layerMap.values) {
      op.dispose();
    }
    _layerMap.clear();
    _opList.clear();
    _opListDirty = true;
  }

  void addLayer(LayerOp op) {
    final old = _layerMap[op.layerType];
    if (old == op) {
      return;
    }
    old?.dispose();
    _layerMap[op.layerType] = op;
    _opListDirty = true;
  }

  T _layerOf<T extends LayerOp>(LayerType type, T Function() create) {
    final old = _layerMap[type];
    if (old != null) {
      return old as T;
    }
    final layer = create();
    _layerMap[type] = layer;
    _opListDirty = true;
    return layer;
  }

  void _removeLayer(LayerType type) {
    final old = _layerMap.remove(type);
    if (old == null) {
      return;
    }
    old.dispose();
    _opListDirty = true;
  }

  List<LayerOp> _orderedOps() {
    if (!_opListDirty) {
      return _opList;
    }
    _opList.clear();
    for (final type in _typeList) {
      final layer = _layerMap[type];
      if (layer != null) {
        _opList.add(layer);
      }
    }
    _opListDirty = false;
    return _opList;
  }

  void _applyRecursive(List<LayerOp> opList, int index, PaintingContext context, Offset offset, PaintingCall painter) {
    if (index >= opList.length) {
      final canvas = context.canvas;
      final saved = offset != Offset.zero;
      if (saved) {
        canvas.save();
        canvas.translate(offset.dx, offset.dy);
      }
      try {
        painter(context, Offset.zero);
      } finally {
        if (saved) {
          canvas.restore();
        }
      }
      return;
    }
    final LayerOp op = opList[index];
    op.apply(context, offset, (childCtx, off) {
      _applyRecursive(opList, index + 1, childCtx, off, painter);
    });
  }

  void dispose() {
    clear();
  }
}

enum LayerType { offset, clipPath, clipRRect, clipRect, clipRS, transform, opacity, colorFilter, container }

typedef PaintingCall = PaintingContextCallback;

abstract class LayerOp<T extends Layer> {
  Offset offset;
  PaintingCall? painter;
  final LayerHandle<T> _handle = LayerHandle();

  set _cacheLayer(T? value) {
    _handle.layer = value;
  }

  T? get _cacheLayer => _handle.layer;

  LayerOp({this.offset = Offset.zero, this.painter});

  void apply(PaintingContext context, Offset offset, PaintingCall painter);

  LayerType get layerType;

  void dispose() {
    _handle.layer = null;
    painter = null;
  }
}

final class OffsetOp extends LayerOp<OffsetLayer> {
  OffsetOp({required super.offset, super.painter});

  @override
  void apply(PaintingContext context, Offset offset, PaintingCall painter) {
    final combinedOffset = offset + this.offset;
    final cached = _cacheLayer;
    final layer = (cached != null && !cached.attached) ? (cached..removeAllChildren()) : OffsetLayer();
    layer.offset = combinedOffset;
    _cacheLayer = layer;
    context.pushLayer(layer, (ctx, off) {
      this.painter?.call(ctx, off);
      painter(ctx, off);
    }, Offset.zero);
  }

  @override
  LayerType get layerType => LayerType.offset;
}

final class TransformOp extends LayerOp<TransformLayer> {
  Matrix4? transform;

  TransformOp(this.transform, {super.offset, super.painter});

  @override
  void apply(PaintingContext context, Offset offset, PaintingCall painter) {
    final combinedOffset = offset + this.offset;
    if (transform == null || transform!.isIdentity()) {
      this.painter?.call(context, combinedOffset);
      painter(context, combinedOffset);
      return;
    }
    _cacheLayer = context.pushTransform(true, combinedOffset, transform!, (ctx, off) {
      this.painter?.call(ctx, off);
      painter(ctx, off);
    }, oldLayer: _cacheLayer);
  }

  @override
  LayerType get layerType => LayerType.transform;

  @override
  void dispose() {
    transform = null;
    super.dispose();
  }
}

final class OpacityOp extends LayerOp<OpacityLayer> {
  int alpha;

  OpacityOp(this.alpha, {super.offset, super.painter});

  @override
  void apply(PaintingContext context, Offset offset, PaintingCall painter) {
    _cacheLayer = context.pushOpacity(offset + this.offset, alpha, (ctx, off) {
      this.painter?.call(ctx, off);
      painter(ctx, off);
    }, oldLayer: _cacheLayer);
  }

  @override
  LayerType get layerType => LayerType.opacity;
}

final class ClipRectOp extends LayerOp<ClipRectLayer> {
  Rect clipRect;

  ClipRectOp(this.clipRect, {super.offset, super.painter});

  @override
  void apply(PaintingContext context, Offset offset, PaintingCall painter) {
    _cacheLayer = context.pushClipRect(
      true,
      offset + this.offset,
      clipRect,
      (ctx, off) {
        this.painter?.call(ctx, off);
        painter(ctx, off);
      },
      clipBehavior: Clip.antiAlias,
      oldLayer: _cacheLayer,
    );
  }

  @override
  LayerType get layerType => LayerType.clipRect;
}

final class ClipRRectOp extends LayerOp<ClipRRectLayer> {
  RRect clipRRect;

  ClipRRectOp(this.clipRRect, {super.offset, super.painter});

  @override
  void apply(PaintingContext context, Offset offset, PaintingCall painter) {
    _cacheLayer = context.pushClipRRect(
      true,
      offset + this.offset,
      clipRRect.outerRect,
      clipRRect,
      (ctx, off) {
        this.painter?.call(ctx, off);
        painter(ctx, off);
      },
      oldLayer: _cacheLayer,
      clipBehavior: Clip.antiAlias,
    );
  }

  @override
  LayerType get layerType => LayerType.clipRRect;
}

final class ClipRSOp extends LayerOp<ClipRSuperellipseLayer> {
  RSuperellipse rs;

  ClipRSOp(this.rs, {super.offset, super.painter});

  @override
  void apply(PaintingContext context, Offset offset, PaintingCall painter) {
    _cacheLayer = context.pushClipRSuperellipse(
      true,
      offset + this.offset,
      rs.outerRect,
      rs,
      (ctx, off) {
        this.painter?.call(ctx, off);
        painter(ctx, off);
      },
      oldLayer: _cacheLayer,
      clipBehavior: Clip.antiAlias,
    );
  }

  @override
  LayerType get layerType => LayerType.clipRS;
}

final class ClipPathOp extends LayerOp<ClipPathLayer> {
  Path clipPath;

  ClipPathOp(this.clipPath, {super.offset, super.painter});

  @override
  void apply(PaintingContext context, Offset offset, PaintingCall painter) {
    _cacheLayer = context.pushClipPath(
      true,
      offset + this.offset,
      clipPath.getBounds(),
      clipPath,
      (ctx, off) {
        this.painter?.call(ctx, off);
        painter(ctx, off);
      },
      clipBehavior: Clip.antiAlias,
      oldLayer: _cacheLayer,
    );
  }

  @override
  LayerType get layerType => LayerType.clipPath;
}

final class ColorFilterOp extends LayerOp<ColorFilterLayer> {
  ColorFilter filter;

  ColorFilterOp(this.filter, {super.offset, super.painter});

  @override
  void apply(PaintingContext context, Offset offset, PaintingCall painter) {
    _cacheLayer = context.pushColorFilter(offset + this.offset, filter, (ctx, off) {
      this.painter?.call(ctx, off);
      painter(ctx, off);
    }, oldLayer: _cacheLayer);
  }

  @override
  LayerType get layerType => LayerType.colorFilter;
}

final class AddLayerOp extends LayerOp<ContainerLayer> {
  ContainerLayer get layer => _cacheLayer!;

  set layer(ContainerLayer value) {
    _cacheLayer = value;
  }

  AddLayerOp(ContainerLayer layer, {super.offset, super.painter}) {
    _cacheLayer = layer;
  }

  @override
  void apply(PaintingContext context, Offset offset, PaintingCall painter) {
    final target = _cacheLayer;
    if (target == null) {
      return;
    }
    if (!target.attached) {
      target.removeAllChildren();
    }
    context.pushLayer(target, (ctx, off) {
      this.painter?.call(ctx, off);
      painter(ctx, off);
    }, offset + this.offset);
  }

  @override
  LayerType get layerType => LayerType.container;
}
