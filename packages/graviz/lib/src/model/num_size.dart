import 'package:d_util/d_util.dart';

class NumSize {
  final Num width;
  final Num height;

  const NumSize(this.width, this.height);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NumSize && runtimeType == other.runtimeType && width == other.width && height == other.height;

  @override
  int get hashCode => Object.hash(width, height);
}
