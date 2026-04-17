import 'package:graviz/graviz.dart';

///普通Mark使用的默认视图
///通过MarkLayoutRuntime接入CoreMarkView布局生命周期
class NormalMarkView<G extends Mark> extends CoreMarkView<List<Object?>, Object?, MarkLayoutRuntime, G> {
  NormalMarkView(super.context, super.mark);
}
