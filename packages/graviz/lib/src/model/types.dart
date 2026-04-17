import 'package:dart_graph/dart_graph.dart';
import 'package:equatable/equatable.dart';

enum DataType {
  time(true),
  number(true),
  string(false),
  other(false);

  bool get isTime => this == DataType.time;

  bool get isNumber => this == DataType.number;

  bool get isString => this == DataType.string;

  final bool isContinue;

  const DataType(this.isContinue);
}

enum DragType { longPress, drag }

enum AnimationType { none, layout, update }

enum Position { top, bottom, left, right, center }

enum AxisDir { vertical, horizontal }

enum AxisDim {
  y,
  x;

  static const angle = x;
  static const radius = y;

  bool get isX => this == x;

  AxisDim get transposed {
    if (isX) return y;
    return x;
  }
}

enum Align { start, center, end }

enum Direction { ltr, rtl, ttb, btt, h, v }

class Gravity extends Equatable {
  static const center = Gravity(0, 0);

  static const centerTop = Gravity(0, -1);

  static const centerBottom = Gravity(0, 1);

  static const centerLeft = Gravity(-1, 0);

  static const centerRight = Gravity(1, 0);

  static const leftTop = Gravity(-1, -1);

  static const leftBottom = Gravity(-1, 1);

  static const rightBottom = Gravity(1, 1);

  static const rightTop = Gravity(1, -1);

  final int x;
  final int y;

  const Gravity(this.x, this.y);

  @override
  List<Object?> get props => [x, y];
}

enum SelectedMode { single, group }

enum HandleResult {
  continuance(false),
  stopped(true);

  final bool isStopped;

  const HandleResult(this.isStopped);
}

class ChartError extends Error {
  final String? message;
  late final StackTrace trace;

  ChartError([this.message, StackTrace? trace]) {
    this.trace = trace ?? StackTrace.current;
  }

  @override
  String toString() {
    if (message == null || message!.isEmpty) {
      return "{$runtimeType}()";
    }
    return '$runtimeType() $message';
  }
}

class TextSize {
  num width;
  num height;
  num ascent;
  num descent;

  TextSize(this.width, this.height, this.ascent, this.descent);
}

abstract class EdgeSort {
  void sort(List<Edge> edgeList);
}

typedef LinkSortFun = int Function(Edge, Edge);

final class Link<T> extends Equatable {
  final T source;
  final T target;

  const Link(this.source, this.target);

  @override
  List<Object?> get props => [source, target];
}
