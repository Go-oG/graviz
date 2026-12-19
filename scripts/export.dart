import 'dart:io';

void main() {
  exportGraviz();
 // exportGraph();
  //exportTree();
  // exportScale();
  //
  // exportLottie();
  // exportVenn();

  // exportWordCloud();
  // exportConstraint();
  // exportGeo();
  // exportJson();
}

void exportGraviz() {
  final srcDir = Platform.isWindows
      ? Directory("E:\\Code\\FlutterProject\\graviz\\packages\\graviz")
      : Directory("/Users/wzp/develop/Project/Flutter/graviz/packages/graviz");

  List<String> extras = [
    "export 'package:d_util/d_util.dart';",
    "export 'package:dart_graph/dart_graph.dart' hide Accessor ;",
    " export 'package:graviz_op/graviz_op.dart';",
    "export 'package:graviz_scale/graviz_scale.dart' hide asNum ;",
  ];
  Set<String> exclude = {'src/runtime/gesture/handler.dart'};
  _exportInner(srcDir, extras: extras, exclude: exclude);
}

void exportConstraint() {
  final srcDir = Platform.isWindows
      ? Directory("E:\\Code\\FlutterProject\\graviz\\packages\\graviz_constraint")
      : Directory("/Users/wzp/develop/Project/Flutter/graviz/packages/graviz_constraint");
  _exportInner(srcDir);
}

void exportGeo() {
  final srcDir = Platform.isWindows
      ? Directory("E:\\Code\\FlutterProject\\graviz\\packages\\graviz_geo")
      : Directory("/Users/wzp/develop/Project/Flutter/graviz/packages/graviz_geo");
  _exportInner(srcDir);
}

void exportGraph() {
  final srcDir = Platform.isWindows
      ? Directory("E:\\Code\\FlutterProject\\graviz\\packages\\graviz_graph")
      : Directory("/Users/wzp/develop/Project/Flutter/graviz/packages/graviz_graph");
  _exportInner(srcDir);
}

void exportJson() {
  final srcDir = Platform.isWindows
      ? Directory("E:\\Code\\FlutterProject\\graviz\\packages\\graviz_json")
      : Directory("/Users/wzp/develop/Project/Flutter/graviz/packages/graviz_json");
  _exportInner(srcDir);
}

void exportLottie() {
  final srcDir = Platform.isWindows
      ? Directory("E:\\Code\\FlutterProject\\graviz\\packages\\graviz_lottie")
      : Directory("/Users/wzp/develop/Project/Flutter/graviz/packages/graviz_lottie");
  _exportInner(srcDir);
}

void exportScale() {
  final srcDir = Platform.isWindows
      ? Directory("E:\\Code\\FlutterProject\\graviz\\packages\\graviz_scale")
      : Directory("/Users/wzp/develop/Project/Flutter/graviz/packages/graviz_scale");
  _exportInner(srcDir);
}

void exportTree() {
  final srcDir = Platform.isWindows
      ? Directory("E:\\Code\\FlutterProject\\graviz\\packages\\graviz_tree")
      : Directory("/Users/wzp/develop/Project/Flutter/graviz/packages/graviz_tree");
  _exportInner(srcDir);
}

void exportVenn() {
  final srcDir = Platform.isWindows
      ? Directory("E:\\Code\\FlutterProject\\graviz\\packages\\graviz_venn")
      : Directory("/Users/wzp/develop/Project/Flutter/graviz/packages/graviz_venn");
  _exportInner(srcDir);
}

void exportWordCloud() {
  final srcDir = Platform.isWindows
      ? Directory("E:\\Code\\FlutterProject\\graviz\\packages\\graviz_word_cloud")
      : Directory("/Users/wzp/develop/Project/Flutter/graviz/packages/graviz_word_cloud");
  _exportInner(srcDir);
}

void _exportInner(Directory package, {List<String> extras = const [], Set<String> exclude = const {}}) {
  if (!package.existsSync()) {
    stderr.writeln('项目目录不存在: ${package.path}');
    exitCode = 66;
    return;
  }

  final name = _packageName(File('${package.path}${Platform.pathSeparator}pubspec.yaml'));
  if (name == null) {
    stderr.writeln('未找到 package name: ${package.path}');
    exitCode = 65;
    return;
  }

  final srcDir = Directory('${package.path}${Platform.pathSeparator}lib');
  if (!srcDir.existsSync()) {
    stderr.writeln('未找到 lib 目录: ${package.path}');
    exitCode = 65;
    return;
  }

  final targetFile = File('${srcDir.path}${Platform.pathSeparator}$name.dart');

  final startPath = srcDir.path;
  List<String> outList = [];

  void eachDir(Directory dir) {
    final List<Directory> nextDirList = [];
    final List<File> nextFileList = [];
    for (final v in dir.listSync(followLinks: false)) {
      if (v is Directory) {
        nextDirList.add(v);
        continue;
      }
      if (v is File) {
        final path = v.path;
        if (path != targetFile.path) {
          nextFileList.add(v);
        }
        continue;
      }
    }

    if (nextFileList.isNotEmpty) {
      nextFileList.sort((a, b) {
        final av = a.path.substring(startPath.length + 1);
        final bv = b.path.substring(startPath.length + 1);
        return av.compareTo(bv);
      });

      for (var file in nextFileList) {
        String path = file.path;

        if (!path.endsWith(".dart")) {
          continue;
        }
        path = path.substring(startPath.length + 1);
        if (Platform.isWindows) {
          path = path.replaceAll("\\", "/");
        }
        if (exclude.contains(path)) {
          continue;
        }

        outList.add("export '$path';");
      }
    }

    if (nextDirList.isNotEmpty) {
      nextDirList.sort((a, b) {
        final av = a.path.substring(startPath.length + 1);
        final bv = b.path.substring(startPath.length + 1);
        return av.compareTo(bv);
      });
      for (var tmp in nextDirList) {
        eachDir(tmp);
      }
    }
  }

  eachDir(srcDir);

  if (outList.isEmpty) {
    return;
  }

  StringBuffer buffer = StringBuffer();
  buffer.write("library;\n");
  buffer.write("\n");
  for (var s in extras) {
    buffer.write("$s\n");
  }
  for (var line in outList) {
    buffer.write("$line\n");
  }
  targetFile.writeAsStringSync(buffer.toString());
  print("文件数:${outList.length}");
}

String? _packageName(File pubspec) {
  final content = pubspec.readAsStringSync();
  final match = RegExp(r'^name:\s*(\S+)', multiLine: true).firstMatch(content);
  return match?.group(1);
}
