import 'package:graviz/graviz.dart';

class FacetRect extends FaceComposition {
  final CompositionField? fieldX;
  final CompositionField? fieldY;
  final double gap;

  FacetRect({this.fieldX, this.fieldY, required super.coord, this.gap = 8, super.id, super.padding});

  @override
  ViewNode buildCompositionTree(Context context, Map<String, ViewNode> coordViewMap) {
    throw StateError('FacetRect($id) must be compiled via CompositionInfo before building the composition tree.');
  }
}
