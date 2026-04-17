import 'package:graviz/graviz.dart';

class FilterMarkTransform extends MarkTransform {
  final bool Function(DataRow data) where;

  const FilterMarkTransform(this.where);

  @override
  List<DataRow> onPreBuild(context, mark, List<DataRow> input) {
    return input.where(where).toList();
  }

  @override
  List<Object?> get props => [where];

  @override
  Set<Dim> get dataDimSets => const {};
}
