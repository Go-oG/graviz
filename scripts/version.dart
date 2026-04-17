import 'dart:io';

void main(List<String> args) {
  if (args.length != 2) {
    _printUsage();
    exitCode = 64;
    return;
  }

  final root = Directory(args[0]);
  final version = args[1];

  if (!root.existsSync()) {
    stderr.writeln('项目目录不存在: ${root.path}');
    exitCode = 66;
    return;
  }

  if (!_isVersion(version)) {
    stderr.writeln('版本号格式不正确: $version');
    exitCode = 64;
    return;
  }

  final packages = _findPackages(root);
  if (packages.isEmpty) {
    stderr.writeln('未找到 packages 目录下的 pubspec.yaml');
    exitCode = 65;
    return;
  }

  for (final package in packages) {
    final pubspec = File(
      '${package.path}${Platform.pathSeparator}pubspec.yaml',
    );
    final content = pubspec.readAsStringSync();
    final nextContent = content.replaceFirst(
      RegExp(r'^version:\s*.*$', multiLine: true),
      'version: $version',
    );

    if (content == nextContent) {
      stderr.writeln('未找到 version 字段: ${pubspec.path}');
      exitCode = 65;
      return;
    }

    pubspec.writeAsStringSync(nextContent);
    stdout.writeln('${_packageName(content)} -> $version');
  }
}

List<Directory> _findPackages(Directory root) {
  final packagesDir = Directory(
    '${root.path}${Platform.pathSeparator}packages',
  );
  if (!packagesDir.existsSync()) {
    return const [];
  }

  final packages =
      packagesDir
          .listSync()
          .whereType<Directory>()
          .where(
            (dir) => File(
              '${dir.path}${Platform.pathSeparator}pubspec.yaml',
            ).existsSync(),
          )
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return packages;
}

String _packageName(String pubspec) {
  final match = RegExp(r'^name:\s*(\S+)', multiLine: true).firstMatch(pubspec);
  return match?.group(1) ?? 'unknown';
}

bool _isVersion(String value) {
  return RegExp(r'^\d+\.\d+\.\d+([+-][0-9A-Za-z.-]+)?$').hasMatch(value);
}

void _printUsage() {
  stdout.writeln('用法: dart run scripts/version.dart <melos项目目录> <版本号>');
}
