import 'package:graviz/graviz.dart';

/// 缩略轴配置
class SliderSpec {
  final AxisDim direction;

  /// 是否启用控件绘制，如果没有启用那么将不会绘制任何东西
  final bool enableDraw;

  /// 是否使用滚动条模式
  final bool isScrollbar;

  /// 单页面占整个内容区的比例
  final double pageRatio;

  /// 选择范围占轨道长度的最小比例 `[0,1]`
  final double minRangeRatio;

  /// 滚动条或缩略轴的初始归一化选择范围，长度必须为2 且值在`[0,1]`
  final List<double> initValue;

  /// 控件相对坐标系的对齐位置
  final Align align;

  /// 控件在垂直于轨道方向上的尺寸
  final Num viewSize;

  /// 交互命中区域的最小尺寸
  final Num minHitSize;

  /// 轨道厚度，如果是百分比则表示相对于 [viewSize] 的百分比
  final Num trackSize;

  /// 控件与相邻坐标轴或控件之间的间距
  final double offset;

  /// 轨道两端与控件边界之间的内边距
  final Num padding;

  /// 轨道
  final SliderTrack track;

  /// 选择区域
  final SliderSelection selection;

  /// 是否允许拖动选择区域
  final bool selectionDraggable;

  /// 手柄，为空时不绘制手柄
  final SliderHandle? handle;

  /// 是否允许拖动起止手柄
  final bool handlesDraggable;

  /// 是否响应交互
  final bool interactive;

  /// 点击轨道时的响应方式
  final SliderTrackBehavior trackBehavior;

  /// update 通知的节流间隔，设为 [Duration.zero] 时不进行节流
  final Duration notifyThrottleWait;

  /// 将控件交互转换为图表动作的构建器
  final SliderActionBuilder actionBuilder;

  const SliderSpec({
    required this.direction,
    required this.isScrollbar,
    this.enableDraw = true,
    this.align = Align.start,
    this.pageRatio = 0.5,
    this.initValue = const [0, 0.25],

    this.viewSize = const Num.fixed(28),
    this.trackSize = const Num.fixed(4),
    this.offset = 8,
    this.padding = const Num.fixed(8),
    this.minRangeRatio = 0.01,
    this.minHitSize = const Num.fixed(12),
    this.track = const DefaultSliderTrack(),
    this.selection = const DefaultSliderSelection(),
    this.handle = const DefaultSliderHandle(),
    this.interactive = true,
    this.selectionDraggable = true,
    this.handlesDraggable = true,
    this.trackBehavior = SliderTrackBehavior.center,
    this.notifyThrottleWait = const Duration(milliseconds: 8),
    this.actionBuilder = const DefaultSliderActionBuilder(),
  });

  const SliderSpec.x({
    this.enableDraw = true,
    this.align = Align.start,
    this.pageRatio = 0.5,
    this.initValue = const [0, 0.25],
    this.viewSize = const Num.fixed(28),
    this.trackSize = const Num.fixed(4),
    this.offset = 8,
    this.padding = const Num.fixed(8),
    this.minRangeRatio = 0.01,
    this.minHitSize = const Num.fixed(12),
    this.track = const DefaultSliderTrack(),
    this.selection = const DefaultSliderSelection(),
    this.handle = const DefaultSliderHandle(),
    this.interactive = true,
    this.selectionDraggable = true,
    this.handlesDraggable = true,
    this.trackBehavior = SliderTrackBehavior.center,
    this.notifyThrottleWait = const Duration(milliseconds: 8),
    this.actionBuilder = const DefaultSliderActionBuilder(),
  }) : direction = AxisDim.x,
       isScrollbar = false,
       assert(minRangeRatio >= 0 && minRangeRatio <= 1);

  const SliderSpec.y({
    this.enableDraw = true,
    this.align = Align.end,
    this.pageRatio = 0.5,
    this.initValue = const [0, 0.25],
    this.viewSize = const Num.fixed(28),
    this.trackSize = const Num.fixed(4),
    this.offset = 8,
    this.padding = const Num.fixed(8),
    this.minRangeRatio = 0.01,
    this.minHitSize = const Num.fixed(12),
    this.track = const DefaultSliderTrack(),
    this.selection = const DefaultSliderSelection(),
    this.handle = const DefaultSliderHandle(),
    this.interactive = true,
    this.selectionDraggable = true,
    this.handlesDraggable = true,
    this.trackBehavior = SliderTrackBehavior.center,
    this.notifyThrottleWait = const Duration(milliseconds: 8),
    this.actionBuilder = const DefaultSliderActionBuilder(),
  }) : direction = AxisDim.y,
       isScrollbar = false,
       assert(minRangeRatio >= 0 && minRangeRatio <= 1);

  factory SliderSpec.scrollbar({
    required AxisDim direction,
    bool enableDraw = true,
    Align? align,
    double ratio = 0.5,
    double beginRatio = 0,
    double thumbRatio = 0.5,

    Num viewSize = const Num.fixed(12),
    Num trackSize = const Num.fixed(6),
    double offset = 4,
    Num padding = Num.zero,
    Num minHitSize = const Num.fixed(12),
    SliderTrack track = const DefaultSliderTrack(),
    SliderSelection selection = const DefaultSliderSelection(),
    bool interactive = true,
    bool selectionDraggable = true,
    SliderTrackBehavior trackBehavior = SliderTrackBehavior.center,
    Duration notifyThrottleWait = const Duration(milliseconds: 8),
    SliderActionBuilder actionBuilder = const DefaultScrollbarActionBuilder(),
  }) {
    align ??= (direction == AxisDim.x ? Align.start : Align.end);

    double endRatio = beginRatio + thumbRatio;
    if (endRatio > 1) {
      endRatio = 1;
    }
    beginRatio = endRatio - thumbRatio;

    return SliderSpec(
      align: align,
      pageRatio: ratio,
      initValue: [beginRatio, endRatio],
      minRangeRatio: thumbRatio,
      direction: direction,
      isScrollbar: true,
      enableDraw: enableDraw,
      viewSize: viewSize,
      trackSize: trackSize,
      offset: offset,
      padding: padding,
      minHitSize: minHitSize,
      track: track,
      selection: selection,
      interactive: interactive,
      selectionDraggable: selectionDraggable,
      trackBehavior: trackBehavior,
      notifyThrottleWait: notifyThrottleWait,
      actionBuilder: actionBuilder,
      handle: null,
      handlesDraggable: false,
    );
  }
}

typedef SliderStyleResolver = PaintStyle? Function(SliderStyleContext details);
