import 'package:d_util/d_util.dart';

final class LateVar<T> {
  static const Object _unset = Object();

  Object? _value = _unset;

  LateVar();

  LateVar.of(T value) : _value = value;

  bool get hasValue => !identical(_value, _unset);

  T get value {
    if (!hasValue) {
      throw StateError('LateVar has no value');
    }
    return _value as T;
  }

  set value(T v) {
    _value = v;
  }

  void clear() {
    _value = _unset;
  }

  void batch(Fun1<T> action) {
    if (hasValue) {
      action(_value as T);
    }
  }
}
