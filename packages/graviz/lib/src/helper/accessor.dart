import 'package:graviz/graviz.dart';

final class Accessor<I, O> {
  final O? _value;
  final Fun2<I, O>? _fun;

  const Accessor.value(O this._value) : _fun = null;

  const Accessor.by(Fun2<I, O> this._fun) : _value = null;

  O get(I input) {
    if (_fun != null) {
      return _fun(input);
    }
    return _value!;
  }
}
