import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz_geo/graviz_geo.dart';

void main() {
  test('量化弧段独立解码并支持反向引用、共享端点和附加坐标维度', () {
    final topology = _topology();
    final before = jsonEncode(topology);
    final features = GeoFeatureParser.parseString(before, object: 'regions');

    expect(features, hasLength(2));
    expect(features.first.id, 0);
    expect(features.first.properties, {'name': '区域'});
    expect(features.first.toJson()['bbox'], [100, 10, 110, 25]);
    expect(features.first.geometry!.toJson()['coordinates'], [
      [
        [100, 10],
        [110, 10],
        [110, 25],
        [100, 25],
        [100, 10],
      ],
    ]);
    expect(features.last.geometry!.toJson()['coordinates'], [110, 25, 42]);
    final route = GeoFeatureParser.parseMap(topology, object: 'route').single;
    expect(route.geometry!.toJson()['coordinates'], [
      [104, 19, 7],
      [106, 22, 9],
    ]);
    expect(jsonEncode(topology), before);
  });

  test('非量化数据支持所有几何类型并保留嵌套集合', () {
    final topology = {
      'type': 'Topology',
      'objects': {
        'shapes': {
          'type': 'GeometryCollection',
          'geometries': [
            {
              'type': 'Point',
              'coordinates': [1, 2, 3],
            },
            {
              'type': 'MultiPoint',
              'coordinates': [
                [1, 2],
                [3, 4],
              ],
            },
            {
              'type': 'LineString',
              'arcs': [-1],
            },
            {
              'type': 'MultiLineString',
              'arcs': [
                [0],
                [-1],
              ],
            },
            {
              'type': 'Polygon',
              'arcs': [
                [1],
              ],
            },
            {
              'type': 'MultiPolygon',
              'arcs': [
                [
                  [1],
                ],
                [
                  [-2],
                ],
              ],
            },
            {
              'type': 'GeometryCollection',
              'id': 'nested',
              'geometries': [
                {'type': null},
                {
                  'type': 'LineString',
                  'arcs': [0],
                },
              ],
            },
            {'type': null},
          ],
        },
      },
      'arcs': [
        [
          [1, 2, 3],
          [3, 4, 5],
        ],
        [
          [0, 0],
          [1, 0],
          [0, 1],
          [0, 0],
        ],
      ],
    };
    final before = jsonEncode(topology);
    final features = GeoFeatureParser.parseMap(topology, object: 'shapes');
    final coordinates = [
      for (final feature in features) feature.geometry!.toJson()['coordinates'],
    ];

    expect(features, hasLength(7));
    expect(coordinates[0], [1, 2, 3]);
    expect(coordinates[1], [
      [1, 2],
      [3, 4],
    ]);
    expect(coordinates[2], [
      [3, 4, 5],
      [1, 2, 3],
    ]);
    expect(coordinates[3], [
      [
        [1, 2, 3],
        [3, 4, 5],
      ],
      [
        [3, 4, 5],
        [1, 2, 3],
      ],
    ]);
    expect(coordinates[4], [
      [
        [0, 0],
        [1, 0],
        [0, 1],
        [0, 0],
      ],
    ]);
    expect(coordinates[5], [
      [
        [
          [0, 0],
          [1, 0],
          [0, 1],
          [0, 0],
        ],
      ],
      [
        [
          [0, 0],
          [0, 1],
          [1, 0],
          [0, 0],
        ],
      ],
    ]);
    expect(features.last.id, 'nested');
    expect(features.last.geometry!.toJson()['geometries'], [
      {
        'type': 'LineString',
        'bbox': null,
        'coordinates': [
          [1, 2, 3],
          [3, 4, 5],
        ],
      },
    ]);
    expect(jsonEncode(topology), before);
  });

  test('单个命名对象及地图工厂可直接解析 TopoJSON', () async {
    final topology = _topology();
    final feature = GeoFeatureParser.parseMap(topology, object: 'point').single;
    expect(feature.geometry!.toJson()['coordinates'], [102, 16]);
    expect(feature.properties, isEmpty);

    final fromMap = GeoMark.fromMap(topology, object: 'regions');
    final fromJson = GeoMark.fromJson(jsonEncode(topology), object: 'regions');
    addTearDown(fromMap.dataProvider.dispose);
    addTearDown(fromJson.dataProvider.dispose);
    await fromMap.dataProvider.init();
    await fromJson.dataProvider.init();
    final expected = [
      for (final feature in GeoFeatureParser.parseMap(
        topology,
        object: 'regions',
      ))
        feature.toJson(),
    ];
    expect([
      for (final feature in fromMap.dataProvider.value) feature.toJson(),
    ], expected);
    expect([
      for (final feature in fromJson.dataProvider.value) feature.toJson(),
    ], expected);
  });

  test('缺少对象名称或对象不存在时报告格式错误', () {
    final topology = _topology();
    expect(() => GeoFeatureParser.parseMap(topology), throwsFormatException);
    expect(
      () => GeoFeatureParser.parseMap(topology, object: 'missing'),
      throwsFormatException,
    );
    expect(() => GeoMark.fromJson(jsonEncode(topology)), throwsFormatException);
  });
}

Map<String, dynamic> _topology() => {
  'type': 'Topology',
  'transform': {
    'scale': [2, 3],
    'translate': [100, 10],
  },
  'objects': {
    'regions': {
      'type': 'GeometryCollection',
      'geometries': [
        {
          'type': 'Polygon',
          'id': 0,
          'bbox': [100, 10, 110, 25],
          'properties': {'name': '区域'},
          'arcs': [
            [0, -2],
          ],
        },
        {
          'type': 'Point',
          'coordinates': [5, 5, 42],
        },
      ],
    },
    'point': {
      'type': 'Point',
      'coordinates': [1, 2],
    },
    'route': {
      'type': 'LineString',
      'arcs': [2],
    },
  },
  'arcs': [
    [
      [0, 0],
      [5, 0],
      [0, 5],
    ],
    [
      [0, 0],
      [0, 5],
      [5, 0],
    ],
    [
      [2, 3, 7],
      [1, 1, 9],
    ],
  ],
};
