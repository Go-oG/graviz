import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_lottie/graviz_lottie.dart';

void main() {
  // 内嵌一个缩放圆点，复制示例时无需另行配置动画资源
  final bytes = utf8.encode(_pulse);
  final pulse = LottieShapeSpec.memory(ByteData.sublistView(bytes));

  final option = ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        encoders: [
          xOf((row) => row['genre']),
          yOf((row) => row['sold']),
          styleOf((row) => row['genre']),
        ],
        dataProvider: ConstDataProvider([
          {'genre': 'Sports', 'sold': 275},
          {'genre': 'Strategy', 'sold': 115},
          {'genre': 'Action', 'sold': 120},
          {'genre': 'Shooter', 'sold': 350},
          {'genre': 'Other', 'sold': 150},
        ]),
      ),
      PointMark<String>(
        dataProvider: ConstDataProvider(['Strategy']),
        encoders: [
          xOf((genre) => genre),
          yOf((_) => 155),
          ...sizeValue(48),
          shapeValue(pulse),
        ],
        animation: AnimationSpec.none,
        shapeBuilder: lottieShapeBuilder,
      ),
    ],
    legend: Legend.none,
  );

  runApp(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      debugShowCheckedModeBanner: false,
      builder: (_, _) => ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SafeArea(
          child: Center(
            child: SizedBox(width: 720, height: 400, child: Chart(option)),
          ),
        ),
      ),
    ),
  );
}

const _pulse = '''
{
  "v":"5.7.4","fr":30,"ip":0,"op":60,"w":100,"h":100,
  "layers":[{
    "ty":4,"ind":1,"nm":"Pulse","ip":0,"op":60,"st":0,"sr":1,
    "ks":{
      "p":{"a":0,"k":[50,50,0]},"a":{"a":0,"k":[0,0,0]},
      "o":{"a":0,"k":100},"r":{"a":0,"k":0},
      "s":{"a":1,"k":[
        {"t":0,"s":[45,45,100],"e":[100,100,100],"i":{"x":0.6,"y":1},"o":{"x":0.4,"y":0}},
        {"t":30,"s":[100,100,100],"e":[45,45,100],"i":{"x":0.6,"y":1},"o":{"x":0.4,"y":0}},
        {"t":60,"s":[45,45,100]}
      ]}
    },
    "shapes":[
      {"ty":"el","p":{"a":0,"k":[0,0]},"s":{"a":0,"k":[80,80]}},
      {"ty":"fl","c":{"a":0,"k":[1,0.32,0.12,1]},"o":{"a":0,"k":100}}
    ]
  }]
}
''';
