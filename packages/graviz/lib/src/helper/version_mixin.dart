import 'package:flutter/foundation.dart';

mixin VersionMixin {
  final _version = ValueNotifier<int>(0);

  int get version => _version.value;

  Listenable get versionChanges => _version;

  void updateVersion() => _version.value = version + 1;

  bool versionIsChanged(int oldVersion) => version > oldVersion;

  void disposeVersion() {
    _version.dispose();
  }
}
