import 'dart:ui';

import 'package:equatable/equatable.dart';
import 'package:graviz/graviz.dart';

class ShapeDesc extends Equatable {
  final MarkElement? element;
  final Boundary boundary;
  final LineStyle lineStyle;
  final List<double> dash;
  final Corner? corner;

  const ShapeDesc({
    required this.element,
    required this.boundary,
    this.dash = const [],
    this.lineStyle = const NormalLineStyle(),
    this.corner,
  });

  Datum? get datum => (element is LeafElement) ? (element as LeafElement).datum : null;

  @override
  List<Object?> get props => [boundary, dash, lineStyle, corner];
}

class ShapeMeta {
  static final empty = ShapeMeta(rawPath: Path(), fillPath: null, sideDashPath: null);

  final Path rawPath;
  final Path? fillPath;

  final Path? sideDashPath;

  const ShapeMeta({required this.rawPath, this.fillPath, this.sideDashPath});

  bool isEmpty() => identical(this, empty);
}
