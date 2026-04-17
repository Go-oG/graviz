import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

class ExampleCatalog {
  final String title;
  final List<ExampleGroup> groups;
  late final int itemCount = _itemCount();

  ExampleCatalog(this.title, this.groups);

  int _itemCount() {
    return groups.fold(0, (total, group) => total + group.items.length);
  }
}

class ExampleGroup {
  final String title;
  final List<ExampleItem> items;

  ExampleGroup(this.title, this.items);
}

class ExampleItem {
  final String title;
  final String imgPath;
  final ChartOption? option;
  final WidgetBuilder? builder;
  final String sourceCode;

  const ExampleItem(this.title, this.imgPath, {required ChartOption this.option, this.builder, this.sourceCode = ''});

  const ExampleItem.of(this.title, this.imgPath, {required WidgetBuilder this.builder, this.sourceCode = ''})
    : option = null;

  String get assetsImage {
    String path = imgPath;
    if (path.startsWith("assets")) {
      return imgPath;
    }
    if (path.startsWith("/")) {
      return "assets$path";
    }
    return "assets/$path";
  }
}
