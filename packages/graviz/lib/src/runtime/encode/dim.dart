import 'package:graviz/graviz.dart' hide Curve;

final class Dim {
  final String name;
  final int priority;
  final bool visual;

  ///是否为数值类型
  final bool isNumType;

  const Dim(this.name, {required this.visual, required this.priority, this.isNumType = false});

  static Dim of(String str, {bool isNumType = false}) {
    final dim = Dims.defaultDimMap[str];
    if (dim != null) {
      return dim;
    }
    return Dim(str, priority: 200, visual: false, isNumType: isNumType);
  }

  static const x = Dim('x', priority: -1, visual: true, isNumType: true);
  static const x0 = Dim('x0', priority: -1, visual: true, isNumType: true);
  static const x1 = Dim('x1', priority: -1, visual: true, isNumType: true);

  static const y = Dim('y', priority: -1, visual: true, isNumType: true);
  static const y0 = Dim('y0', priority: -1, visual: true, isNumType: true);
  static const y1 = Dim('y1', priority: -1, visual: true, isNumType: true);

  static const width = Dim('width', priority: 0, visual: true, isNumType: true);
  static const height = Dim('height', priority: 0, visual: true, isNumType: true);
  static const maxWidth = Dim('maxWidth', priority: 0, visual: true, isNumType: true);
  static const maxHeight = Dim('maxHeight', priority: 0, visual: true, isNumType: true);
  static const minWidth = Dim('minWidth', priority: 0, visual: true, isNumType: true);
  static const minHeight = Dim('minHeight', priority: 0, visual: true, isNumType: true);

  static const shape = Dim('shape', priority: 1, visual: true);
  static const style = Dim('style', priority: 1, visual: true);
  static const color = style;
  static const opacity = Dim('opacity', priority: 1, visual: true, isNumType: true);
  static const rotate = Dim('rotate', visual: true, priority: 1, isNumType: true);

  static const label = Dim('label', priority: 1, visual: false);
  static const index = Dim('index', priority: 1, visual: false);

  static const group = Dim('group', priority: 2, visual: false);
  static const series = Dim('series', priority: 2, visual: false);

  static const animationKey = Dim('animationKey', visual: false, priority: 20);

  static const enterType = Dim('enterType', visual: false, priority: 20);
  static const enterEasing = Dim('enterEasing', visual: false, priority: 20);
  static const enterDuration = Dim('enterDuration', visual: false, priority: 20, isNumType: true);
  static const enterDelay = Dim('enterDelay', visual: false, priority: 20, isNumType: true);

  static const updateType = Dim('updateType', visual: false, priority: 20);
  static const updateEasing = Dim('updateEasing', visual: false, priority: 20);
  static const updateDuration = Dim('updateDuration', visual: false, priority: 20, isNumType: true);
  static const updateDelay = Dim('updateDelay', visual: false, priority: 20, isNumType: true);

  static const exitType = Dim('exitType', visual: false, priority: 20);
  static const exitEasing = Dim('exitEasing', visual: false, priority: 20);
  static const exitDuration = Dim('exitDuration', visual: false, priority: 20, isNumType: true);
  static const exitDelay = Dim('exitDelay', visual: false, priority: 20, isNumType: true);

  static const r = y;
  static const angle = x;
  static const posDimSet = [x, x0, x1, y, y0, y1];
  static const xDimSet = [x, x0, x1];
  static const yDimSet = [y, y0, y1];

  bool get isX => this == x;

  bool get isY => this == y;

  bool get isAngle => this == angle;

  bool get isPosDim => posDimSet.contains(this);

  bool get isXPos => xDimSet.contains(this);

  bool get isYPos => yDimSet.contains(this);

  bool get effectLegend => this == series || this == shape || this == style;

  @override
  bool operator ==(Object other) {
    return identical(this, other) || other is Dim && runtimeType == other.runtimeType && name == other.name;
  }

  @override
  int get hashCode => Object.hash(runtimeType, name);
}

abstract class Dims {
  Dims._();

  static final List<Dim> defaultValues = List.unmodifiable([
    ...Dim.posDimSet,
    Dim.width,
    Dim.height,
    Dim.maxWidth,
    Dim.maxHeight,
    Dim.minWidth,
    Dim.minHeight,
    Dim.group,
    Dim.series,
    Dim.shape,
    Dim.style,
    Dim.opacity,
    Dim.rotate,
    Dim.label,
    Dim.index,
    Dim.animationKey,
    Dim.enterType,
    Dim.enterEasing,
    Dim.enterDuration,
    Dim.enterDelay,
    Dim.updateType,
    Dim.updateEasing,
    Dim.updateDuration,
    Dim.updateDelay,
    Dim.exitType,
    Dim.exitEasing,
    Dim.exitDuration,
    Dim.exitDelay,
  ]);

  static final Map<String, Dim> defaultDimMap = Map.unmodifiable(defaultValues.valueMap((e, i) => e.name));

  static final Set<String> defaultDims = Set.unmodifiable(defaultValues.map((e) => e.name));
}
