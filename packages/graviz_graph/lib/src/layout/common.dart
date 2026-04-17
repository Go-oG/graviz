import 'package:dart_graph/dart_graph.dart';

int graphNodeSortFun<V>(Vertex<V> a, Vertex<V> b) => a.id.compareTo(b.id);

double graphDefaultEdgeWeightFun<V, E>(Graph<V, E> g, Vertex<V> v) => v.weight;
