import '../../model/base.dart';
import 'area/catalog.dart' as g3;
import 'bar/catalog.dart' as g0;
import 'beeswarm/catalog.dart' as g30;
import 'box/catalog.dart' as g16;
import 'bullet/catalog.dart' as g23;
import 'candlestick/catalog.dart' as g13;
import 'dual/catalog.dart' as g7;
import 'ema/catalog.dart' as g29;
import 'funnel/catalog.dart' as g22;
import 'gauge/catalog.dart' as g20;
import 'heatmap/catalog.dart';
import 'helix/catalog.dart' as g28;
import 'image/catalog.dart' as g18;
import 'line/catalog.dart' as g1;
import 'link/catalog.dart' as g14;
import 'liquid/catalog.dart' as g19;
import 'parallel/catalog.dart' as g12;
import 'pie/catalog.dart' as g6;
import 'point/catalog.dart' as g2;
import 'radar/catalog.dart' as g11;
import 'radial/catalog.dart' as g9;
import 'rose/catalog.dart' as g8;
import 'text/catalog.dart' as g17;
import 'timeline/catalog.dart';
import 'vector/catalog.dart' as g15;
import 'venn/catalog.dart' as g27;
import 'violin/catalog.dart' as g25;
import 'voronoi/catalog.dart';

final generalCatalog = ExampleCatalog("基础图表", [
  g0.intervalGroup,
  g1.lineGroup,
  g2.pointGroup,
  g3.areaGroup,
  timelineGroup,
  heatmapGroup,
  g6.pieGroup,
  g7.dualGroup,
  g8.roseGroup,
  g9.radialGroup,
  voronoiGroup,
  g11.radarGroup,
  g12.parallelGroup,
  g13.candlestickGroup,
  g14.linkGroup,
  g15.vectorGroup,
  g16.boxGroup,
  g17.textGroup,
  g18.imageGroup,
  g19.liquidGroup,
  g20.gaugeGroup,
  g22.funnelGroup,
  g23.bulletGroup,
  g25.violinGroup,
  g27.vennGroup,
  g28.helixGroup,
  g29.emaGroup,
  g30.beeswarmGroup,
]);
