import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

const _standaloneExamples = {
  'analysis/bin/bin_size.dart',
  'charts/area/population_by_state.dart',
  'charts/area/radial_area.dart',
  'charts/box/box_plot.dart',
  'charts/point/point_matrix.dart',
  'maps/bivariate_choropleth.dart',
};

/// 更新示例源码字符串时运行 dart tool/generate_example_sources.dart
void main() {
  final count = _generateSources(
    sourceRoot: 'lib/src/examples',
    outputFile: 'lib/src/examples/source_code.g.dart',
    mapName: 'exampleSources',
  );
  stdout.writeln('已更新 $count 份示例源码');
}

int _generateSources({
  required String sourceRoot,
  required String outputFile,
  required String mapName,
}) {
  final examples = Directory(sourceRoot);
  final referencePattern = RegExp("sourceCode: $mapName\\['([^']+)'\\]!");
  final paths = <String>{};
  final sourceFiles = examples
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'));
  for (final file in sourceFiles) {
    if (file.path.endsWith('/source_code.g.dart')) continue;
    paths.addAll(referencePattern.allMatches(file.readAsStringSync()).map((match) => match[1]!));
  }

  final formattedSources = Directory.systemTemp.createTempSync('graviz_example_sources_');
  final sortedPaths = paths.toList()..sort();
  try {
    for (final path in sortedPaths) {
      var source = File('${examples.path}/$path')
          .readAsStringSync()
          .replaceAll('\r\n', '\n')
          .replaceAll(RegExp(r"^import '[^']*source_code\.g\.dart';\n", multiLine: true), '')
          .replaceAll(RegExp(r"sourceCode: " + mapName + r"\['[^']+'\]!,\s*"), '');
      if (path.startsWith('components/') ||
          path.startsWith('style/') ||
          path.startsWith('views/') ||
          _standaloneExamples.contains(path)) {
        source = _standaloneSource(source);
      }
      final file = File('${formattedSources.path}/$path');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(source);
    }
    final result = Process.runSync(Platform.resolvedExecutable, [
      'format',
      '--page-width=100',
      formattedSources.path,
    ]);
    if (result.exitCode != 0) {
      throw StateError('示例源码格式化失败: ${result.stderr}');
    }

    final output = StringBuffer('''// 此文件由 dart tool/generate_example_sources.dart 生成
// 修改示例后请重新运行生成命令

const $mapName = <String, String>{
''');
    for (final path in sortedPaths) {
      final source = File('${formattedSources.path}/$path').readAsStringSync();
      output.writeln("  '$path': r'''${source.trim()}\n''',");
    }
    output.writeln('};');
    File(outputFile).writeAsStringSync(output.toString());
    return paths.length;
  } finally {
    formattedSources.deleteSync(recursive: true);
  }
}

String _standaloneSource(String source) {
  final unit = parseString(content: source).unit;
  for (final declaration in unit.declarations.whereType<TopLevelVariableDeclaration>()) {
    final variable = declaration.variables.variables.singleOrNull;
    final arguments = switch (variable?.initializer) {
      InstanceCreationExpression(:final argumentList) => argumentList.arguments,
      MethodInvocation(:final argumentList) => argumentList.arguments,
      _ => null,
    };
    final config = arguments
        ?.whereType<NamedArgument>()
        .where((argument) => argument.name.lexeme == 'option' || argument.name.lexeme == 'builder')
        .firstOrNull;
    if (variable == null || config == null) continue;

    final type = config.name.lexeme == 'builder' ? 'WidgetBuilder' : 'ChartOption';
    final implementation = config.argumentExpression;
    return source
        .replaceRange(
          declaration.offset,
          declaration.end,
          'final $type ${variable.name.lexeme} = '
          '${source.substring(implementation.offset, implementation.end)};',
        )
        .replaceFirst(RegExp(r"^import '(?:\.\./)+model/base\.dart';\n", multiLine: true), '')
        .replaceFirst(
          "import '../../../data/asset_data_provider.dart';",
          "import 'package:examples/src/data/asset_data_provider.dart';",
        );
  }
  return source;
}
