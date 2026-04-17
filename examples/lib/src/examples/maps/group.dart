import '../../model/base.dart';
import 'bivariate_choropleth.dart' as e10;
import 'bubble_map.dart' as e12;
import 'choropleth_usa.dart' as e0;
import 'choropleth_world.dart' as e8;
import 'flights_airports.dart' as e1;
import 'geotiff_contours.dart' as e11;
import 'hexbin_china.dart' as e6;
import 'hexbin_map.dart' as e9;
import 'hexjson_usa.dart' as e5;
import 'london_tube_lines.dart' as e2;
import 'projection_comparison.dart' as e4;
import 'states_usa_polygon.dart' as e7;
import 'world_map.dart' as e3;

final geoGroup = ExampleGroup("地图", [
  e0.choroplethUsaExample,
  e12.bubbleMapExample,
  e10.bivariateChoroplethExample,
  e1.flightsAirportsExample,
  e2.londonTubeLinesExample,
  e3.worldMapExample,
  e4.projectionComparisonExample,
  e5.hexjsonUsaExample,
  e6.hexbinChinaExample,
  e9.hexbinMapExample,
  e7.statesUsaPolygonExample,
  e8.choroplethWorldExample,
  e11.geotiffContoursExample,
]);
