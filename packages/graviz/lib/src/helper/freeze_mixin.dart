import 'package:d_util/d_util.dart';

mixin FreezeMixin {
  int _freeze = 0;

  void freeze() {
    _freeze += 1;
  }

  void unfreeze() {
    if (_freeze <= 0) {
      throw StateError('unfreezeNotify called without matching freezeNotify');
    }
    _freeze -= 1;
  }

  T batchFreeze<T>(T Function() action) {
    freeze();
    try {
      return action();
    } finally {
      unfreeze();
    }
  }

  bool get isFreeze => _freeze > 0;

  void checkFreeze() {
    if (isFreeze) {
      throw const IllegalStatusError("current is Freeze");
    }
  }
}
