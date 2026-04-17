import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart' hide Curve;


/// 所有图表渲染形状的基类
///
/// 子类提供几何边界、命中判断、曲线片段和具体绘制逻辑
/// 基类统一处理视口剔除、裁剪与变换、透明度合成、阴影以及形变动画
/// 几何属性改变后应调用 [rebuild]，使依赖几何版本的动画缓存失效
abstract class Shape with ShaderCacheMixin, ShapeBaseAttrMixin {
  /// 透明度图层共用的合成画笔，避免每次绘制都创建新的画笔
  ///
  /// 每次调用 [Canvas.saveLayer] 前会更新颜色的透明度
  static final _alphaPaint = Paint();

  /// 合成画笔使用的白色基色，通过替换透明度控制整个图层的可见程度
  ///
  /// 白色的颜色通道不会改变被合成内容本身的颜色
  static const _alphaColor = Color(0xFFFFFFFF);

  Shape({List<double> dash = const []}) {
    _dash = ShapeHelper.adjustDash(dash);
  }

  /// 已规范化的虚线长度序列，交替表示实线段长度和空白段长度
  ///
  /// 由 [ShapeHelper.adjustDash] 生成不可修改的列表，空列表表示使用实线
  late List<double> _dash;

  /// 当前虚线样式，主要用于线条和图形描边
  ///
  /// 返回的列表不可直接修改，应通过赋值更新样式以触发 [onDashChanged]
  List<double> get dash => _dash;

  /// 设置虚线样式，并通知子类刷新依赖虚线的缓存
  ///
  /// 单个长度会补成相同的实线与空白长度，奇数个长度会复制整组以组成偶数项
  /// 每次赋值都会调用 [onDashChanged]，即使新旧内容相同
  set dash(List<double> v) {
    _dash = ShapeHelper.adjustDash(v);
    onDashChanged();
  }

  /// 虚线样式更新后的通知钩子
  ///
  /// 默认不执行操作，缓存了虚线路径或绘制元数据的子类应在此使缓存失效
  @protected
  void onDashChanged() {}

  /// 图形自身几何在内容坐标系中的边界
  ///
  /// 用于视口剔除、尺寸计算、渐变定位以及默认变换中心的计算
  /// 描边、阴影和画布变换带来的绘制范围扩展由相应绘制流程另行处理
  Boundary get boundary;

  /// 创建填充和描边渐变着色器时使用的参考矩形
  ///
  /// 为 null 时使用 [boundary] 的最小包围矩形，可用于让多个图形共享渐变坐标范围
  /// 该值只影响着色器定位，不改变几何边界和命中区域
  Rect? shaderRect;

  /// [boundary] 的最小包围矩形尺寸
  ///
  /// 表示原始几何大小，不包含画布缩放、描边和阴影扩展
  Size get size => boundary.asRect.size;

  /// 是否允许将整体透明度直接乘入绘制样式的颜色
  ///
  /// 默认关闭，只有严格使用传入样式颜色绘制的子类才能启用
  /// 启用后仍需通过 [canInlineAlphaStyle] 检查，渐变、阴影或填充与描边同时绘制时仍使用图层合成
  bool get supportsInlineAlpha => false;

  /// 判断当前图形在指定 [style] 下是否允许内联透明度以省去 [Canvas.saveLayer]
  ///
  /// 默认委托给 [supportsInlineAlpha] 与 [PaintStyle.canInlineAlpha]；
  /// 仅填充可安全内联透明度、描边存在端点重叠的图形（如 [VertexShape]）可重写此方法。
  @protected
  bool canInlineAlphaStyle(PaintStyle style) => supportsInlineAlpha && style.canInlineAlpha;

  /// 当前几何数据的版本计数，仅由 [rebuild] 递增
  /// 用于检测已准备的动画数据是否失效
  /// 供形变流程识别路径插值、原生插值和几何比较结果是否需要重新准备
  /// 几何变化后应调用 [rebuild] 更新版本，单独改变透明度不会递增该值
  int _geometryVersion = 0;

  int get geometryVersion => _geometryVersion;

  /// 解除形变边界版本绑定，并通过父类回收缓存的渐变着色器资源
  ///
  /// 子类应在释放自身资源后调用父类实现，确保共享资源得到回收
  @override
  @mustCallSuper
  void dispose() {
    _boundsRevision = null;
    super.dispose();
  }


  /// 判断内容坐标系中的 [point] 是否位于图形内部或边界上
  ///
  /// [accuracy] 为边界比较的容差，具体的几何判定由子类实现
  /// 调用方应先将待检测点转换到与图形几何一致的坐标系
  bool contains(Offset point, {double accuracy = 1e-9});

  /// 通知几何及其相关视觉数据已改变，让依赖这些数据的缓存失效
  ///
  /// 基类递增 [geometryVersion] 并通知形变边界版本更新，不主动清理 [pathVar]
  /// 子类应清理自身的路径、边界等缓存，并在重写时调用父类实现
  /// 此方法只更新图形状态，重新绘制仍需由上层渲染流程调度
  @mustCallSuper
  void rebuild() {
    _geometryVersion++;
    onMorphBoundsChanged();
  }


  /// 判断裁剪或几何变换是否需要临时保存画布状态
  ///
  /// 存在裁剪、平移、旋转或非默认缩放时返回 true
  /// 调用方据此使用 [Canvas.save] 和 [Canvas.restore] 隔离状态
  /// 透明度图层由绘制流程单独处理
  bool _ifNeedSaveLayer() {
    return clipBox != null || translateX != 0 || translateY != 0 || !rotation.isZero || scaleX != 1 || scaleY != 1;
  }

  /// 使用当前图形状态和 [style] 绘制到 [canvas]
  ///
  /// [viewport] 不为空且与 [boundary] 不相交时跳过绘制，为 null 时不进行该项剔除
  /// 自动应用 [alpha]、裁剪和几何变换，存在 [morphState] 时改为绘制形变路径
  /// [morphState]中提供的样式优先于传入的 [style]
  void draw(Canvas2 canvas, Boundary? viewport, PaintStyle style) {
    _draw(canvas, viewport, style, morphState, alpha, true);
  }

  /// 在图形自身透明度的基础上叠加一次额外透明度进行绘制
  ///
  /// 最终整体透明度为 [alpha] 与 [opacity] 的乘积，通常用于淡入淡出过渡
  /// [viewport] 和 [style] 的处理与 [draw] 相同，仍应用当前形变状态、裁剪和变换
  /// 不修改图形保存的透明度或形变状态
  void drawWithOpacity(Canvas2 canvas, Boundary? viewport, PaintStyle style, double opacity) {
    _draw(canvas, viewport, style, morphState, alpha * opacity, true);
  }

  /// 使用绝对透明度绘制图形原始几何，适用于几何不变的样式过渡
  ///
  /// [opacity] 直接作为整体透明度，不与 [alpha] 相乘
  /// 本次绘制忽略 [morphState] 且不执行视口边界剔除，仍应用裁剪、变换和 [animationT]
  /// 不修改图形状态，也不为过渡额外生成形变路径
  void drawGeometry(Canvas2 canvas, PaintStyle style, double opacity) {
    _draw(canvas, null, style, null, opacity, true);
  }

  /// 使用统一的样式、阴影和透明度规则绘制已准备的形变状态 [state]
  ///
  /// [opacity] 是绝对整体透明度，不与图形的 [alpha] 相乘
  /// 绘制使用 [state] 携带的样式，未提供样式时使用不可绘制的空样式
  /// [applyTransform] 默认为 true，调用方已处理图形自身裁剪和变换时可设为 false
  /// [cull] 为 false 表示调用方已完成剔除，本次不再计算形变路径与画布裁剪范围的交集
  /// [paintBounds] 为可选的保守绘制边界，用于限定透明度图层范围，应覆盖描边和阴影
  /// 本次绘制不会将 [state] 写入图形自身的 [morphState]
  void drawMorph(Canvas2 canvas,
      MorphState state, {
        double opacity = 1,
        bool applyTransform = true,
        bool cull = true,
        Rect? paintBounds,}) {
    _draw(
      canvas,
      null,
      state.style ?? PaintStyle.empty,
      state,
      opacity,
      applyTransform,
      cull: cull,
      paintBounds: paintBounds,
    );
  }

  /// 普通图形与形变路径共用的绘制流程
  ///
  /// [morphState] 为 null 时调用 [onDrawShadow] 和 [onDraw]，否则绘制给定形变路径
  /// [opacity] 是本次绘制的最终整体透明度，此处不再乘入图形的 [alpha]
  /// [applyTransform] 控制是否应用图形自身的裁剪与变换
  /// [viewport] 按原始边界剔除，[cull] 另行控制形变路径与画布裁剪范围的相交判断
  /// [paintBounds] 可指定透明度图层范围，应用裁剪或变换时改用画布当前裁剪范围
  void _draw(
    Canvas2 canvas,
    Boundary? viewport,
    PaintStyle style,
    MorphState? morphState,
    double opacity,
    bool applyTransform, {
    bool cull = true,
    Rect? paintBounds,
  }) {
    final renderStyle = morphState?.style ?? style;
    if (this is EmptyShape || opacity <= 0 || renderStyle.notCanDraw) {
      return;
    }
    if (viewport != null && !viewport.overlaps(boundary)) {
      return;
    }

    final needsSave = applyTransform && _ifNeedSaveLayer();
    if (needsSave) {
      canvas.save();
      _applyTransform(canvas);
    }
    Rect? morphPathBounds;
    if (morphState != null && cull) {
      morphPathBounds = _expandStyleBounds(morphState.path.getBounds(), renderStyle);
      if (!canvas.getLocalClipBounds().overlaps(morphPathBounds)) {
        if (needsSave) {
          canvas.restore();
        }
        return;
      }
    }
    var drawStyle = renderStyle;
    var needsAlphaLayer = !opacity.equal(1);
    if (needsAlphaLayer &&
        canInlineAlphaStyle(renderStyle) &&
        (morphState == null || morphState.fillOpacity == 1 && morphState.strokeOpacity == 1)) {
      // 单一 fill/stroke 且无渐变/阴影时，可直接把 alpha 乘进颜色，与 saveLayer 结果一致
      drawStyle = renderStyle.scaleStyleAlpha(opacity);
      needsAlphaLayer = false;
    }

    // saveLayer 位于 _applyTransform 之后，仅在需要离屏图层或绘制形变状态时才计算包围盒，避免普通不透明绘制重复触发 boundary 计算
    Rect? layerBounds;
    if (needsAlphaLayer || morphState != null) {
      if (morphState != null) {
        layerBounds = !needsSave && paintBounds != null
            ? paintBounds
            : _finiteRect(morphPathBounds ?? _expandStyleBounds(morphState.path.getBounds(), renderStyle));
      } else if (!needsSave && paintBounds != null) {
        layerBounds = paintBounds;
      } else {
        layerBounds = _finiteStyleBounds(boundary.asRect, renderStyle);
      }
    }

    if (needsAlphaLayer) {
      _alphaPaint.color = _alphaColor.withValues(alpha: opacity);
      canvas.saveLayer(layerBounds, _alphaPaint);
    }

    final animateT = animationT ?? 1.0;

    final shadow = drawStyle.shadow;
    if (morphState == null && shadow.isNotEmpty) {
      onDrawShadow(canvas, shadow, animateT);
    }

    if (morphState != null) {
      _drawMorphState(canvas, drawStyle, morphState, layerBounds);
    } else {
      onDraw(canvas, viewport, drawStyle, animateT);
    }

    if (needsAlphaLayer) {
      canvas.restore();
    }

    if (needsSave) {
      canvas.restore();
    }

  }

  /// 将图形自身的裁剪与几何变换应用到当前画布
  ///
  /// 依次设置裁剪区域、平移，再围绕 [transformOrigin] 执行旋转和缩放
  /// 未指定变换中心时使用 [boundary] 的包围矩形中心
  /// 此方法不保存或恢复画布状态，调用方应负责隔离变换影响
  void _applyTransform(Canvas2 canvas) {
    clipBox?.applyClip(canvas);
    if (translateX != 0 || translateY != 0) {
      canvas.translate(translateX, translateY);
    }
    final center = transformOrigin ?? boundary.boxCenter;
    if (!rotation.isZero || scaleX != 1 || scaleY != 1) {
      canvas.translate(center.dx, center.dy);
      if (!rotation.isZero) canvas.rotate(rotation.radians);
      if (scaleX != 1 || scaleY != 1) {
        canvas.scale(scaleX, scaleY);
      }
      canvas.translate(-center.dx, -center.dy);
    }
  }

  /// 尝试通过原生绘制Api 渲染图形在进度 [t] 处的形状
  ///
  /// [opacity] 为最终整体透明度，不再乘入 [alpha]，进度和透明度由调用方提供有效值
  /// 仅支持无裁剪和变换、无虚线、无样式过滤、无形变状态且使用简单颜色的完整图形
  /// 需要路径宽度覆盖、渐变、阴影或分段绘制动画时返回 false，由调用方选择其他绘制方式
  /// 返回 true 表示已处理本次绘制，透明度不大于零或样式不可绘制时也视为已处理
  /// 填充与描边同时存在且需要透明度时使用整体图层合成，避免重叠区域透明度叠加
  bool drawNativeTween(Canvas2 canvas, NativeShapeTween tween, double t, PaintStyle style, double opacity) {
    if (_ifNeedSaveLayer() ||
        dash.isNotEmpty ||
        fillStyleFilter != null ||
        strokeStyleFilter != null ||
        morphState != null ||
        (animationT ?? 1) != 1 ||
        pathWidth != null ||
        style.shadow.isNotEmpty ||
        style.fillGradient != null ||
        style.strokeGradient != null) {
      return false;
    }
    if (opacity <= 0 || style.notCanDraw) return true;
    tween.update(t);
    final layered = opacity < 1 && style.canDrawArea && style.canDrawStroke;
    if (layered) {
      _alphaPaint.color = _alphaColor.withValues(alpha: opacity);
      final tweenBounds = tween.currentBounds;
      canvas.saveLayer(
        tweenBounds != null ? _finiteBounds(tweenBounds, style.strokeWidth) : null,
        _alphaPaint,
      );
    }
    try {
      if (style.canDrawArea) {
        _drawNativePart(canvas, tween, style, false, layered ? 1 : opacity);
      }
      if (style.canDrawStroke) {
        _drawNativePart(canvas, tween, style, true, layered ? 1 : opacity);
      }
    } finally {
      if (layered) canvas.restore();
    }
    return true;
  }

  /// 使用原生插值器绘制单次填充或描边
  ///
  /// [stroke] 为 true 时构建描边画笔，否则构建填充画笔
  /// [opacity] 小于一时直接乘入画笔颜色，调用方负责保证该方式与整体合成效果一致
  void _drawNativePart(Canvas2 canvas, NativeShapeTween tween, PaintStyle style, bool stroke, double opacity) {
    final paint = style.asPaint(stroke);
    if (opacity < 1) paint.color = paint.color.withValues(alpha: paint.color.a * opacity);
    tween.draw(canvas, paint);
  }

  /// 为透明度图层生成有限且非空的矩形边界
  ///
  /// 将 [rect] 向四周扩展 [strokeWidth] 的绝对值，以预留描边空间
  /// 原始边界非有限或扩展后仍为空时返回 null，由画布使用当前裁剪范围
  static Rect? _finiteBounds(Rect rect, double strokeWidth) {
    if (!rect.isFinite) return null;
    final inflated = rect.inflate(strokeWidth.abs());
    return inflated.isEmpty ? null : inflated;
  }

  static Rect _expandStyleBounds(Rect rect, PaintStyle style) {
    var bounds = rect.inflate(style.strokeWidth.abs());
    for (final shadow in style.shadow) {
      final spread = shadow.spreadRadius > 0 ? shadow.spreadRadius : 0.0;
      bounds = bounds.expandToInclude(
        rect.shift(shadow.offset).inflate(shadow.blurRadius * 3 + spread + style.strokeWidth.abs()),
      );
    }
    return bounds;
  }

  static Rect? _finiteStyleBounds(Rect rect, PaintStyle style) {
    if (!rect.isFinite) return null;
    return _finiteRect(_expandStyleBounds(rect, style));
  }

  static Rect? _finiteRect(Rect rect) => rect.isFinite && !rect.isEmpty ? rect : null;

  /// 按阴影、填充和描边的顺序绘制 [state] 的形变路径
  ///
  /// 填充和描边分别使用形变状态中的局部透明度，并受 [style] 的绘制能力限制
  /// 阴影透明度取有效填充与描边透明度的较大值，虚线只作用于描边路径
  /// [layerBounds] 供各部分的透明度图层使用，整体透明度由外层绘制流程处理
  void _drawMorphState(Canvas2 canvas, PaintStyle style, MorphState state, Rect? layerBounds) {
    final shadow = style.shadow;
    final fillOpacity = style.canDrawArea ? state.fillOpacity : 0.0;
    final strokeOpacity = style.canDrawStroke ? state.strokeOpacity : 0.0;
    final shadowOpacity = fillOpacity > strokeOpacity ? fillOpacity : strokeOpacity;

    if (shadow.isNotEmpty && shadowOpacity > 0) {
      _drawWithOpacity(canvas, shadowOpacity, () => drawShadows(canvas, state.path, shadow), layerBounds);
    }
    if (fillOpacity > 0) {
      _drawWithOpacity(canvas, fillOpacity, () => canvas.drawPath(state.path, getFillPaint(style)), layerBounds);
    }
    if (strokeOpacity > 0) {
      final path = dash.isEmpty ? state.path : state.path.dashPath(dash);
      _drawWithOpacity(canvas, strokeOpacity, () => canvas.drawPath(path, getStrokePaint(style)), layerBounds);
    }
  }

  /// 将回调 [draw] 产生的内容作为整体应用局部透明度
  ///
  /// [opacity] 大于等于一时直接执行回调，否则通过独立图层合成
  /// [layerBounds] 为 null 时使用画布当前裁剪范围，图层在回调执行后恢复
  void _drawWithOpacity(Canvas2 canvas, double opacity, VoidCallback draw, [Rect? layerBounds]) {
    if (opacity >= 1) {
      draw();
      return;
    }
    _alphaPaint.color = _alphaColor.withValues(alpha: opacity);
    canvas.saveLayer(layerBounds, _alphaPaint);
    draw();
    canvas.restore();
  }

  /// 子类实现原始几何绘制的入口
  ///
  /// 调用前已完成视口剔除、裁剪、几何变换以及整体透明度处理，阴影也已单独绘制
  /// 存在形变状态时不会调用此方法，子类无需在这里重复处理形变路径
  /// [style] 是本次实际使用的样式，可能已合入整体透明度
  /// [animateT] 来自 [animationT]，未设置时为一，子类负责将其应用到具体绘制过程
  @protected
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT);

  /// 绘制原始几何的阴影，默认使用 [getPath] 返回的路径
  ///
  /// 路径为空时不绘制，裁剪、变换和整体透明度由外层流程统一处理
  /// 默认实现忽略 [animateT]，阴影需要随绘制进度变化时由子类重写
  @protected
  void onDrawShadow(Canvas2 canvas, List<BoxShadow> shadowList, double animateT) {
    final p = getPath();
    if (p == null) {
      return;
    }
    drawShadows(canvas, p, shadowList);
  }


  /// 描述原始几何的有序曲线片段，用于构建路径和准备形变
  ///
  /// null 用于分隔互不连接的子路径，各子路径内部按曲线顺序连接
  /// 无法直接提供曲线片段的图形可返回空列表，并按需通过 [getPath] 提供路径
  List<Curve?> get segments;

  /// 原始几何路径的延迟缓存，同时区分尚未构建与已构建但结果为空的状态
  ///
  /// 供 [getPath] 复用，几何变化时由子类或相关混入清理，基类 [rebuild] 不会自动清理
  @protected
  late final LateVar<Path?> pathVar = LateVar();

  /// 获取描述原始几何的路径，默认首次访问时根据 [segments] 构建并缓存
  ///
  /// 空片段列表会缓存 null，否则按曲线顺序连接，且不额外强制闭合子路径
  /// 返回的是缓存路径引用，调用方不应直接修改
  /// 原生持有路径的子类可重写此方法，返回其自身路径而无需生成曲线片段
  @protected
  Path? getPath() {
    if (!pathVar.hasValue) {
      final segs = segments;
      if (segs.isEmpty) {
        pathVar.value = null;
      } else {
        pathVar.value = segs.toCurvePath(false);
      }
    }
    return pathVar.value;
  }

  /// 获取填充渐变的着色器，没有填充渐变时返回 null
  ///
  /// 以 [shaderRect] 或图形包围矩形定位渐变，缓存复用与回收由 [ShaderCacheMixin] 处理
  Shader? fillShader(PaintStyle style) => getFillShader(style, shaderRect ?? boundary.asRect);

  /// 获取描边渐变的着色器，没有描边渐变时返回 null
  ///
  /// 与填充使用相同的参考矩形，但由 [ShaderCacheMixin] 独立缓存描边着色器
  Shader? strokeShader(PaintStyle style) => getStrokeShader(style, shaderRect ?? boundary.asRect);

  /// 根据 [stroke] 取得填充或描边画笔
  /// 统一委托给 [getFillPaint] 或 [getStrokePaint]，确保渐变和样式过滤规则一致
  @protected
  @nonVirtual
  Paint getPaint(PaintStyle style, {required bool stroke}) => stroke ? getStrokePaint(style) : getFillPaint(style);

  /// 按 [style] 配置填充画笔，并应用填充渐变与 [fillStyleFilter]
  ///
  /// 画笔可能来自共享缓存，应在取得后立即用于绘制，避免跨绘制调用保存引用
  @nonVirtual
  Paint getFillPaint(PaintStyle style) {
    return style.asPaint(false, shader: fillShader(style), styleFilter: fillStyleFilter);
  }

  /// 按 [style] 配置描边画笔，并应用描边渐变与 [strokeStyleFilter]
  ///
  /// 显式传入的 [strokeWidth] 优先于 [pathWidth]，两者均为空时使用样式中的描边宽度
  /// 画笔可能来自共享缓存，应在取得后立即用于绘制，避免跨绘制调用保存引用
  @nonVirtual
  Paint getStrokePaint(PaintStyle style, {double? strokeWidth}) {
    return style.asPaint(
      true,
      shader: strokeShader(style),
      styleFilter: strokeStyleFilter,
      strokeWidth: strokeWidth ?? pathWidth,
    );
  }

  /// 计算标签在相对位置 [pos] 对应的锚点及文本对齐方式
  ///
  /// 默认优先参考 [clipBox]，否则使用 [boundary]，并围绕变换中心应用图形缩放
  /// 相对边界的定位规则由 [LabelPosition.apply] 定义，特殊几何可重写此方法
  LabelResult labelPosition(LabelPosition pos) => LabelHelper.computeOfShape(this, pos);

  //=====================形变和动画相关=================================


  /// 为 当前图形到同类型目标图形的过渡准备的路径插值函数
  ///
  /// 返回函数接收通常位于零到一之间的进度，结果为空表示该帧没有可用的形变路径
  /// 默认每次采样调用 [lerp]，子类可重写以在准备阶段缓存路径对齐等重复计算
  /// 几何版本变化后调用方应重新准备，缓存函数不应继续使用旧的几何数据
  Path? Function(double) prepareLerp(covariant Shape end) => (t) => lerp(end, t);


  /// 计算从当前图形到同类型目标 [end] 在进度 [t] 处的形变路径
  ///
  /// 同一个实例或双方都没有几何片段时返回 null
  /// 默认每次调用都会提取曲线并创建形变器，重复采样时子类可通过 [prepareLerp] 缓存准备结果
  /// 子类可重写为适合自身几何的参数插值，并通过协变参数约束目标类型
  Path? lerp(covariant Shape end, double t) {
    if (identical(this, end)) {
      return null;
    }
    final beginSegments = _morphSegmentsOf(this);
    final endSegments = _morphSegmentsOf(end);
    if (beginSegments.isEmpty && endSegments.isEmpty) {
      return null;
    }
    return PathMorph.fromSegments(beginSegments, endSegments).lerp(t);
  }

  /// 提取 [shape] 可用于路径形变的曲线片段
  ///
  /// 优先直接返回已有的 [segments]，保留曲线精度和子路径分隔信息
  /// 没有片段时尝试采样 [getPath]，没有可用路径时返回空列表
  List<Curve?> _morphSegmentsOf(Shape shape) {
    final shapeSegments = shape.segments;
    if (shapeSegments.isNotEmpty) {
      return shapeSegments;
    }
    final path = shape.getPath();
    if (path == null) {
      return const [];
    }
    return _pathSegments(path);
  }

  /// 将路径各轮廓按长度均匀采样为直线片段，作为形变的后备几何数据
  ///
  /// 每个采样区间长度不超过四个内容坐标单位，不同有效轮廓之间插入 null
  /// 跳过零长度轮廓、无法取得切线的采样点以及相邻位置几乎重合的片段
  /// 采样会近似原有曲线，因此已有精确曲线时应优先使用 [segments]
  List<Curve?> _pathSegments(Path path) {
    const sampleStep = 4.0;
    final result = <Curve?>[];
    var hasMetric = false;
    for (final metric in path.computeMetrics()) {
      if (metric.length <= 0) {
        continue;
      }
      final first = metric.getTangentForOffset(0);
      if (first == null) {
        continue;
      }
      if (hasMetric) {
        result.add(null);
      }
      hasMetric = true;
      var previous = first.position;
      final steps = metric.length <= sampleStep ? 1 : (metric.length / sampleStep).ceil();
      for (var i = 1; i <= steps; i++) {
        final tangent = metric.getTangentForOffset(metric.length * i / steps);
        if (tangent == null) {
          continue;
        }
        final current = tangent.position;
        if ((current - previous).distanceSquared <= 1e-9) {
          previous = current;
          continue;
        }
        result.add(CurveUtil.ofLine(previous, current));
        previous = current;
      }
    }
    return result;
  }

  /// 所属渲染上下文共享的形变边界版本对象，未绑定时为 null
  ///
  /// 通过版本更新通知空间索引重新评估受几何、变换或样式影响的保守边界
  BoundsVersion? _boundsRevision;

  /// 绑定用于形变边界失效通知的共享版本对象
  ///
  /// 传入 null 可解除绑定，本次绑定操作不会主动递增版本
  @internal
  void bindMorphBoundsRevision(BoundsVersion? revision) => _boundsRevision = revision;

  /// 通知已绑定的形变边界版本失效，促使相关空间索引重新计算边界
  ///
  /// [rebuild] 以及影响边界的变换和样式属性更新会调用此方法，未绑定时不执行操作
  @override
  void onMorphBoundsChanged() => _boundsRevision?.invalidate();

  /// 路径形变时是否允许使用填充样式，默认允许
  ///
  /// 仅表现为线条的图形应返回 false，避免在样式插值中引入填充区域
  bool get supportsMorphFill => true;

  /// 路径形变时是否允许使用描边样式，默认允许
  ///
  /// 返回 false 后，[morphStyle] 会移除描边颜色、渐变和宽度
  bool get supportsMorphStroke => true;

  /// 是否允许通过 Path表达图形的形变，默认允许
  ///
  /// 局部样式、变宽描边或特殊笔刷无法由单条路径与统一样式表达时应返回 false
  /// 动画前后图形任意一方关闭此能力时，[preparePathMorph] 不会创建路径形变器
  bool get supportsPathMorph => true;

  /// 返回从当前图形到 [end] 的整个插值过程中覆盖全部几何的保守矩形
  ///
  /// 调用方在此基础上扩展描边和阴影范围，用于空间索引剔除和透明度图层合成
  /// 只有能够保证覆盖所有中间帧时才应返回矩形，不能仅因端点已知就假设中间帧也在其中
  /// 默认返回 null，表示无法提前确定安全边界，由绘制流程保留逐帧判断
  Rect? morphBoundsTo(Shape end) => null;

  /// 判断当前图形与 [end] 是否具有可直接复用的相同几何及原生绘制语义
  ///
  /// 返回 true 时，上层可直接绘制原始几何，只对样式和透明度进行过渡
  /// 相同运行时类型本身不足以证明几何相同，子类还应比较所有决定几何的属性
  /// 默认返回 false，由子类显式启用这项优化
  bool hasSameMorphGeometry(Shape end) => false;

  /// 为当前图形到 [end] 的过渡准备原生几何参数插值器
  ///
  /// 适用于可通过圆心、半径、矩形等参数直接插值并使用原生画布指令绘制的图形
  /// 插值器在每帧更新参数后绘制，可避免生成临时路径或图形实例
  /// 默认返回 null，子类可显式提供实现，实际能否使用仍由 [drawNativeTween] 检查当前效果
  NativeShapeTween? prepareNativeTween(Shape end) => null;

  /// 根据起止图形的几何数据准备可复用的路径形变器
  ///
  /// 优先使用双方的 [segments]，没有片段时尝试对 [getPath] 的路径采样
  /// 任一方关闭 [supportsPathMorph]，或非空图形无法提供路径时返回 null
  /// [EmptyShape] 可作为单侧空几何参与出现或消失动画，双方均无几何时仍返回 null
  /// 返回 null 时由上层选择透明度过渡等替代方式
  PathMorph? preparePathMorph(Shape end) {
    if (!supportsPathMorph || !end.supportsPathMorph) return null;
    final beginSegments = _morphSegmentsOf(this);
    final endSegments = _morphSegmentsOf(end);
    if (beginSegments.isEmpty && this is! EmptyShape || endSegments.isEmpty && end is! EmptyShape) {
      return null;
    }
    if (beginSegments.isEmpty && endSegments.isEmpty) {
      return null;
    }
    return PathMorph.fromSegments(beginSegments, endSegments);
  }

  /// 将 [style] 转换为符合当前图形形变绘制能力的新样式
  ///
  /// 不支持填充时移除填充色与渐变，不支持描边时移除描边色与渐变并将线宽设为零
  /// 保留线帽与连接方式，仅当填充或描边至少一项受支持时保留阴影
  /// 用于在样式插值前统一起止图形的有效绘制属性
  PaintStyle morphStyle(PaintStyle style) => PaintStyle(
    strokeColor: supportsMorphStroke ? style.strokeColor : null,
    strokeWidth: supportsMorphStroke ? style.strokeWidth : 0,
    strokeGradient: supportsMorphStroke ? style.strokeGradient : null,
    strokeCap: style.strokeCap,
    strokeJoin: style.strokeJoin,
    fillColor: supportsMorphFill ? style.fillColor : null,
    fillGradient: supportsMorphFill ? style.fillGradient : null,
    shadow: supportsMorphFill || supportsMorphStroke ? style.shadow : const [],
  );

}
