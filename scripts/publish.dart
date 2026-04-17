import 'dart:io';

import 'package:pub_semver/pub_semver.dart';
import 'package:yaml_edit/yaml_edit.dart';

Future<void> main(List<String> args) async {
  if (args.length == 1 && (args.single == '--help' || args.single == '-h')) {
    _printUsage();
    return;
  }

  final dryRun = args.contains('--dry-run');
  final versionArgs = args.where((arg) => arg != '--dry-run').toList();
  if (versionArgs.length != 1 || args.length != (dryRun ? 2 : 1)) {
    _printUsage();
    exitCode = 64;
    return;
  }

  final version = versionArgs.single;
  try {
    Version.parse(version);
  } on FormatException {
    stderr.writeln('版本号格式不正确: $version');
    exitCode = 64;
    return;
  }

  try {
    final packages = _findPackages();
    _preparePubspecs(packages, version);
    final ordered = _publishOrder(packages);
    if (ordered.isEmpty) {
      throw const FormatException('没有可发布的模块');
    }

    stdout.writeln('统一版本号: $version');
    stdout.writeln('发布顺序: ${ordered.map((p) => p.name).join(' -> ')}');
    for (final package in packages.where((p) => !p.publishable)) {
      stdout.writeln('${package.name} -> 仅更新版本和内部依赖，跳过 publish_to: none');
    }
    if (dryRun) {
      stdout.writeln(
        '检查模式: 仅运行 flutter pub publish --dry-run，结束后还原 pubspec.yaml',
      );
    }

    try {
      for (final package in packages) {
        package.pubspec.writeAsStringSync(package.yaml.toString());
      }

      for (final package in ordered) {
        stdout.writeln('\n${package.name} $version -> ${dryRun ? '检查' : '发布'}');
        final process = await Process.start(
          'flutter',
          ['pub', 'publish', if (dryRun) '--dry-run' else '--force'],
          workingDirectory: package.pubspec.parent.path,
          mode: ProcessStartMode.inheritStdio,
          runInShell: Platform.isWindows,
        );
        final code = await process.exitCode;
        if (code != 0) {
          stderr.writeln(
            '${package.name} ${dryRun ? '检查' : '发布'}失败，退出码: $code，停止后续模块',
          );
          exitCode = code;
          return;
        }
      }
    } finally {
      if (dryRun) {
        for (final package in packages) {
          package.pubspec.writeAsStringSync(package.original);
        }
        stdout.writeln('已还原所有模块的 pubspec.yaml');
      }
    }

    stdout.writeln(dryRun ? '\n所有模块检查通过，未上传任何代码' : '\n所有模块发布完成: $version');
  } on Exception catch (error) {
    stderr.writeln('发布流程失败: $error');
    exitCode = 1;
  }
}

List<_Package> _findPackages() {
  final packagesDir = Directory.fromUri(
    Platform.script.resolve('../packages/'),
  );
  if (!packagesDir.existsSync()) {
    throw FileSystemException('packages 目录不存在', packagesDir.path);
  }
  final directories =
      packagesDir.listSync(followLinks: false).whereType<Directory>().toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final packages = <_Package>[];
  final names = <String>{};
  for (final directory in directories) {
    final pubspec = File.fromUri(directory.uri.resolve('pubspec.yaml'));
    if (!pubspec.existsSync()) continue;
    final original = pubspec.readAsStringSync();
    final yaml = YamlEditor(original);
    final data = yaml.parseAt([]).value;
    if (data is! Map ||
        data['name'] is! String ||
        (data['name'] as String).isEmpty) {
      throw FormatException('缺少有效的 name 字段: ${pubspec.path}');
    }
    final name = data['name'] as String;
    if (!names.add(name)) {
      throw FormatException('模块名称重复: $name');
    }
    if (data['publish_to'] != null &&
        data['publish_to'] != 'none' &&
        data['publish_to'] != 'https://pub.dev') {
      throw FormatException('$name 的 publish_to 不是 pub.dev');
    }
    packages.add(
      _Package(pubspec, original, yaml, name, data['publish_to'] != 'none'),
    );
  }
  if (packages.isEmpty) {
    throw const FormatException('未找到 packages 目录下的 pubspec.yaml');
  }
  return packages;
}

void _preparePubspecs(List<_Package> packages, String version) {
  final byName = {for (final package in packages) package.name: package};
  for (final package in packages) {
    package.yaml.update(['version'], version);
    final data = package.yaml.parseAt([]).value as Map;
    for (final section in ['dependencies', 'dev_dependencies']) {
      final dependencies = data[section];
      if (dependencies == null) continue;
      if (dependencies is! Map) {
        throw FormatException('${package.name} 的 $section 必须为映射');
      }
      for (final name in dependencies.keys.whereType<String>()) {
        final dependency = byName[name];
        if (dependency == null) continue;
        if (package.publishable && !dependency.publishable) {
          throw FormatException('${package.name} 依赖不可发布的模块 $name');
        }
        package.dependencies.add(name);
        // 工作区仍解析本地模块，发布后则使用 pub.dev 上的版本约束
        package.yaml.update([section, name], '^$version');
      }
    }
  }
}

List<_Package> _publishOrder(List<_Package> packages) {
  final byName = {for (final package in packages) package.name: package};
  final visiting = <String>{};
  final visited = <String>{};
  final ordered = <_Package>[];

  void visit(_Package package) {
    if (visited.contains(package.name)) return;
    if (!visiting.add(package.name)) {
      throw FormatException(
        '模块之间存在循环依赖: ${[...visiting, package.name].join(' -> ')}',
      );
    }
    for (final name in package.dependencies) {
      visit(byName[name]!);
    }
    visiting.remove(package.name);
    visited.add(package.name);
    ordered.add(package);
  }

  for (final package in packages.where((p) => p.publishable)) {
    visit(package);
  }
  return ordered;
}

void _printUsage() {
  stdout.writeln('用法: dart run scripts/publish.dart <版本号> [--dry-run]');
  stdout.writeln('示例: dart run scripts/publish.dart 0.0.2 --dry-run');
  stdout.writeln('默认更新版本并逐个发布；--dry-run 仅检查并在结束后还原 pubspec.yaml');
}

class _Package {
  _Package(this.pubspec, this.original, this.yaml, this.name, this.publishable);

  final File pubspec;
  final String original;
  final YamlEditor yaml;
  final String name;
  final bool publishable;
  final Set<String> dependencies = {};
}
