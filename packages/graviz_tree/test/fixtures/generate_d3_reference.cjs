const fs = require('node:fs');
const path = require('node:path');

// 参数指定 d3-hierarchy 3.1.2 的 UMD 文件，不向 Flutter 工程添加 Node 依赖
const d3 = require(path.resolve(process.argv[2]));
const parents = [-1, 0, 0, 0, 1, 1, 4, 2, 2, 7, 7, 9, 3, 12, 12, 14, 14];
function hierarchy() {
  const nodes = parents.map((_, id) => ({ id, children: [] }));
  parents.forEach((parent, id) => {
    if (parent >= 0) nodes[parent].children.push(nodes[id]);
  });
  return d3.hierarchy(nodes[0]);
}
function coordinates(root) {
  return root.descendants().sort((a, b) => a.data.id - b.data.id)
    .map(n => [n.data.id, n.x, n.y]);
}
const weights = [6, 4, 3, 2, 1, 0, 0, 0];
const tiles = {};
for (const [name, tile] of Object.entries({
  binary: d3.treemapBinary,
  dice: d3.treemapDice,
  slice: d3.treemapSlice,
  sliceDice: d3.treemapSliceDice,
  square: d3.treemapSquarify,
  resquare: d3.treemapResquarify,
})) {
  const root = d3.hierarchy({ children: weights.map(value => ({ value })) })
    .sum(n => n.value || 0);
  d3.treemap().size([200, 100]).tile(tile)(root);
  tiles[name] = root.children.map(n => [n.x0, n.y0, n.x1, n.y1]);
}
const result = {
  source: 'd3-hierarchy 3.1.2',
  parents,
  tree: coordinates(d3.tree().nodeSize([1, 1])(hierarchy())),
  cluster: coordinates(d3.cluster().size([200, 100])(hierarchy())),
  weights,
  tiles,
};
fs.writeFileSync(path.join(__dirname, 'd3_hierarchy_3_1_2.json'), JSON.stringify(result, null, 2) + '\n');
