import 'package:d_util/d_util.dart';

final class RuntimeLifecycle extends AbstractDisposable with DisposerMixin {
  int _generation = 0;

  LifecycleToken capture() => LifecycleToken._(this, _generation);

  bool isActive(Object token) {
    return token is LifecycleToken &&
        identical(token._owner, this) && !isDisposed && token._generation == _generation;
  }

  @override
  void dispose() {
    if(isDisposed){
      return;
    }
    _generation++;
    super.dispose();
  }

}

final class LifecycleToken {
  final RuntimeLifecycle _owner;
  final int _generation;

  const LifecycleToken._(this._owner, this._generation);
}
