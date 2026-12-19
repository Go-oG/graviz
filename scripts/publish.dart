import 'dart:collection';
import 'dart:convert';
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
    final skipped = <String, String>{};
    for (final package in packages.where((p) => !p.publishable)) {
      skipped[package.name] = 'publish_to: none';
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

      if (!dryRun) {
        await _publishAll(ordered, version, skipped);
        return;
      }

      for (final package in ordered) {
        stdout.writeln('\n${package.name} $version -> 检查');
        final process = await _startPublish(package, dryRun: true);
        final code = await process.exitCode;
        if (code != 0) {
          stderr.writeln('${package.name} 检查失败，退出码: $code');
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

    stdout.writeln('\n所有模块检查通过，未上传任何代码');
  } on Exception catch (error) {
    stderr.writeln('发布流程失败: $error');
    exitCode = 1;
  }
}

typedef _PublishFailure = ({int code, String reason});

Future<void> _publishAll(
  List<_Package> ordered,
  String version,
  Map<String, String> skipped,
) async {
  final client = HttpClient();
  final failures = <String, _PublishFailure>{};
  var uploaded = 0;

  Future<bool> skipIfPublished(String name) async {
    try {
      final published = await _isPublished(
        client,
        name,
        version,
      ).timeout(const Duration(seconds: 10));
      if (!published) return false;
    } on Exception catch (error) {
      stderr.writeln('$name 查询 pub.dev 失败，按发布命令的结果处理: $error');
      return false;
    }
    skipped[name] = 'pub.dev 已存在该版本';
    stdout.writeln('\n$name $version -> pub.dev 已存在该版本，跳过');
    return true;
  }

  try {
    for (final package in ordered) {
      final name = package.name;
      if (await skipIfPublished(name)) continue;

      stdout.writeln('\n$name $version -> 发布');
      try {
        final failure = await _publish(package);
        if (failure == null) {
          uploaded++;
          continue;
        }
        // 首次查询后，其他发布任务可能已上传同一版本
        if (await skipIfPublished(name)) continue;
        failures[name] = failure;
      } on Exception catch (error) {
        failures[name] = (code: 1, reason: error.toString());
      }
    }
  } finally {
    client.close(force: true);
  }

  stdout.writeln(
    '\n版本 $version 发布汇总：成功 $uploaded 个，跳过 ${skipped.length} 个，失败 ${failures.length} 个',
  );
  if (skipped.isNotEmpty) {
    stdout.writeln('跳过上传的模块');
    skipped.forEach((name, reason) => stdout.writeln('  $name -> $reason'));
  }
  if (failures.isNotEmpty) {
    exitCode = failures.values.first.code;
    stdout.writeln('上传失败的模块');
    failures.forEach((name, failure) {
      stdout.writeln('  $name（退出码 ${failure.code}）');
      stdout.writeln('    ${failure.reason.replaceAll('\n', '\n    ')}');
    });
  }
}

Future<Process> _startPublish(_Package package, {required bool dryRun}) {
  return Process.start(
    'flutter',
    ['pub', 'publish', if (dryRun) '--dry-run' else '--force'],
    workingDirectory: package.pubspec.parent.path,
    mode: dryRun ? ProcessStartMode.inheritStdio : ProcessStartMode.normal,
    runInShell: Platform.isWindows,
  );
}

Future<_PublishFailure?> _publish(_Package package) async {
  final process = await _startPublish(package, dryRun: false);
  await process.stdin.close();
  final [output, errors] = await Future.wait([
    _forwardOutput(process.stdout, stdout),
    _forwardOutput(process.stderr, stderr),
  ]);
  final code = await process.exitCode;
  if (code == 0) return null;
  // Flutter 有时只向标准错误写入通用提示，详细原因在标准输出中
  final reason =
      errors.isEmpty ||
          (errors == 'Failed to update packages.' && output.isNotEmpty)
      ? output
      : errors;
  return (code: code, reason: reason.isEmpty ? '发布命令未输出错误信息' : reason);
}

Future<String> _forwardOutput(Stream<List<int>> stream, IOSink sink) async {
  // 实时转发日志，保留开头的报错和末尾的诊断信息，省略过长的文件列表或调用栈
  final head = <String>[];
  final tail = Queue<String>();
  var truncated = false;
  final lines = stream
      .map((bytes) {
        sink.add(bytes);
        return bytes;
      })
      .transform(const Utf8Decoder(allowMalformed: true))
      .transform(const LineSplitter());
  await for (final line in lines) {
    if (line.trim().isEmpty) continue;
    if (head.length < 4) {
      head.add(line.trimRight());
      continue;
    }
    if (tail.length == 12) {
      tail.removeFirst();
      truncated = true;
    }
    tail.add(line.trimRight());
  }
  return [...head, if (truncated) '…', ...tail].join('\n');
}

Future<bool> _isPublished(
  HttpClient client,
  String name,
  String version,
) async {
  final uri = Uri.https('pub.dev', '/api/packages/$name');
  final request = await client.getUrl(uri);
  request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.pub.v2+json');
  final response = await request.close();
  if (response.statusCode != HttpStatus.ok) {
    await response.drain<void>();
    if (response.statusCode == HttpStatus.notFound) return false;
    throw HttpException('HTTP ${response.statusCode}', uri: uri);
  }

  final data = jsonDecode(await utf8.decoder.bind(response).join());
  if (data case {'versions': final List versions}) {
    return versions.any((v) => v is Map && v['version'] == version);
  }
  throw const FormatException('缺少版本列表');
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
  stdout.writeln('默认逐个发布，跳过 pub.dev 已有版本，遇到失败继续发布，最后汇总失败原因');
  stdout.writeln('--dry-run 仅检查并在结束后还原 pubspec.yaml');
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
