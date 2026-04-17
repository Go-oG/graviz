import 'package:graviz/graviz.dart';

class ReverseMarkTransform extends MarkTransform {
  const ReverseMarkTransform();

  @override
  List<DataRow> onPreBuild(Context context, Mark<dynamic> mark, List<DataRow> input) {
    if (input.isEmpty) {
      return input;
    }
    input = List.from(input.reversed);
    return input;
  }

  @override
  Set<Dim> get dataDimSets => const {};
}
