import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';

// Adapt the OpenFreeMap Liberty style to a muted driving-map palette.
// Usage: node scripts/build_navigation_style.mjs path/to/liberty.json
const style = JSON.parse(readFileSync(process.argv[2], 'utf8'));
style.name = 'Road navigation';
delete style.sources.ne2_shaded;
style.layers = style.layers.filter((layer) =>
  !['natural_earth', 'building-3d', 'road_area_pattern'].includes(layer.id) &&
  !layer.paint?.['fill-pattern']);
for (const layer of style.layers) {
  const { id, type } = layer;
  const paint = layer.paint ??= {};
  if (type === 'background') paint['background-color'] = '#d8dee2';
  if (type === 'fill') {
    if (id === 'water') paint['fill-color'] = '#b4d7cc';
    else if (id === 'park' || id.startsWith('landcover_')) {
      paint['fill-color'] = '#c7ded1';
      paint['fill-opacity'] = 1;
    } else if (id.startsWith('landuse_')) {
      paint['fill-color'] = '#d8dee2';
      paint['fill-opacity'] = 1;
    } else if (id === 'building') {
      paint['fill-color'] = '#c7cfd4';
      paint['fill-outline-color'] = '#c1c9ce';
    }
  }
  if (type === 'line') {
    if (id.startsWith('waterway')) paint['line-color'] = '#a8cfc3';
    else if (/^(road|bridge|tunnel)_/.test(id)) {
      paint['line-color'] = id.includes('casing') ? '#c1c9ce' : '#f7f9fa';
    } else if (id === 'park_outline') paint['line-color'] = '#c7ded1';
  }
  if (type === 'symbol') {
    paint['text-color'] = '#59656d';
    paint['text-halo-color'] = '#e5e9eb';
    paint['text-halo-width'] = 1;
    if (id.startsWith('poi_')) paint['icon-opacity'] = 0.7;
  }
}
mkdirSync('assets/maps', { recursive: true });
writeFileSync('assets/maps/navigation.json', JSON.stringify(style));

// Keep the same sources, road classes and labels for the night palette.
style.name = 'Premium Navy';
for (const { id, type, paint } of style.layers) {
  if (type === 'background') paint['background-color'] = '#10243c';
  if (type === 'fill') {
    paint['fill-color'] = id === 'water' ? '#0a3754'
      : /^(park|landcover_|landuse_grass)/.test(id) ? '#123e44'
      : id === 'building' ? '#1c354e' : '#112840';
    if (paint['fill-outline-color']) paint['fill-outline-color'] = '#243e56';
  }
  if (type === 'line') {
    paint['line-color'] = id.includes('casing') ? '#102137'
      : /motorway|trunk|primary/.test(id) ? '#5681a6'
      : /^(road|bridge|tunnel)_/.test(id) ? '#365773' : '#23445c';
  }
  if (type === 'symbol') {
    paint['text-color'] = '#e4f2ff';
    paint['text-halo-color'] = '#0b1f37';
  }
}
writeFileSync('assets/maps/navigation_night.json', JSON.stringify(style));
