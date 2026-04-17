import 'package:graviz/graviz.dart';

class MapMarkTransform extends MarkTransform {
  /// 映射结果不等于原值时，是否同时保留原始数据项
  final bool keepOld;

  final DataRow Function(DataRow value) mapFun;

  const MapMarkTransform(this.mapFun, {this.keepOld = true});

  @override
  List<Object?> get props => [keepOld, mapFun];

  @override
  List<DataRow> onPreBuild(Context context, Mark<dynamic> mark, List<DataRow> input) {
    List<DataRow> list = [];
    for (var ele in input) {
      var result = mapFun.call(ele);
      if (result == ele) {
        list.add(result);
      } else {
        if (keepOld) {
          list.add(ele);
        }
        list.add(result);
      }
    }
    return list;
  }

  @override
  Set<Dim> get dataDimSets => const {};
}
