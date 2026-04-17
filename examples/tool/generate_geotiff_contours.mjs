import { readFile, writeFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

// 临时安装依赖后执行 node tool/generate_geotiff_contours.mjs /tmp/graviz-d3-geo-tools
// 依赖版本：d3@7、d3-geo-projection@4、geotiff@2.0.7
const require = createRequire(resolve(process.argv[2] ?? '.', 'package.json'));
const d3 = await import(pathToFileURL(require.resolve('d3')));
const { geoStitch } = await import(pathToFileURL(require.resolve('d3-geo-projection')));
const { fromArrayBuffer } = await import(pathToFileURL(require.resolve('geotiff')));
const assets = new URL('../assets/data/geo/d3_maps/', import.meta.url);
const buffer = await readFile(new URL('sfctmp.tiff', assets));
const tiff = await fromArrayBuffer(buffer.buffer.slice(buffer.byteOffset, buffer.byteOffset + buffer.byteLength));
const image = await tiff.getImage();
const width = image.getWidth();
const height = image.getHeight();
const values = (await image.readRasters())[0];

// 按原例将经度从 0～360 度旋转到 -180～180 度
for (let row = 0; row < height; row++) {
  const start = row * width;
  values.subarray(start, start + (width >> 1)).reverse();
  values.subarray(start + (width >> 1), start + width).reverse();
  values.subarray(start, start + width).reverse();
}

// 保留原例的环绕方向和日期变更线拼接规则
// 来源：https://observablehq.com/@d3/geotiff-contours-ii
function invert(contour) {
  const crossings = new Map();
  const rings = contour.coordinates.flatMap((polygon) => polygon.map((ring) =>
    ring.map(([x, y]) => [x / width * 360 - 180, 90 - y / height * 180]).reverse()
  ));
  for (const ring of rings) {
    for (const [longitude, latitude] of ring) {
      if (longitude === -180) crossings.set(latitude, (crossings.get(latitude) ?? 0) | 1);
      if (longitude === 180) crossings.set(latitude, (crossings.get(latitude) ?? 0) | 2);
    }
  }
  for (const ring of rings) {
    for (const point of ring) {
      if (Math.abs(point[0]) === 180 && crossings.get(point[1]) !== 3) {
        point[0] = point[0] < 0 ? -179.9995 : 179.9995;
      }
    }
  }
  const stitched = geoStitch({ type: 'Polygon', coordinates: rings });
  return stitched.coordinates.length
    ? { type: 'Polygon', coordinates: stitched.coordinates }
    : { type: 'Sphere' };
}

const extent = d3.extent(values);
const contours = d3.contours().size([width, height])(values);
const collection = {
  type: 'FeatureCollection',
  metadata: {
    source: 'https://observablehq.com/@d3/geotiff-contours-ii',
    width, height, min: extent[0], max: extent[1],
    thresholds: contours.map((contour) => contour.value),
  },
  features: contours.map((contour) => ({
    type: 'Feature',
    id: contour.value,
    properties: { value: contour.value, name: `等值线 ≥ ${contour.value}` },
    geometry: invert(contour),
  })),
};
await writeFile(new URL('sfctmp-contours.geojson', assets), JSON.stringify(collection) + '\n');
console.log(JSON.stringify({ width, height, extent, contours: collection.features.length }));
