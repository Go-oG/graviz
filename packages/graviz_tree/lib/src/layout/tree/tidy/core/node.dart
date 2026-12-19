/// Reused numeric and contour state. No references to user data or elements.
final class TidyNode {
  double width = 0;
  double height = 0;
  double x = 0;
  double y = 0;
  double relativeX = 0;
  int depth = 0;
  TidyNode? parent;
  final List<TidyNode> children = [];
  double get bottom => height + y;

  TidyNode? threadLeft;
  TidyNode? threadRight;
  TidyNode? extremeLeft;
  TidyNode? extremeRight;

  double shiftAcceleration = 0;
  double shiftChange = 0;

  double modifierToSubtree = 0;
  double modifierThreadLeft = 0;
  double modifierThreadRight = 0;
  double modifierExtremeLeft = 0;
  double modifierExtremeRight = 0;

  void reset(TidyNode? parent, double width, double height) {
    this.parent = parent;
    this.width = width;
    this.height = height;
    depth = parent == null ? 0 : parent.depth + 1;
    children.clear();
    extremeLeft = extremeRight = threadLeft = threadRight = null;
    shiftAcceleration = shiftChange = 0;
    modifierToSubtree = modifierExtremeLeft = modifierExtremeRight = 0;
    modifierThreadLeft = modifierThreadRight = relativeX = 0;
  }
}
