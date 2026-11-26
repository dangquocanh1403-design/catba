import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import { fromFile } from 'geotiff'

const width = 768, height = 576, supersample = 4
const bounds = { west: 106.89, east: 107.21, south: 20.67, north: 20.91 }
const rawRoot = new URL('../public/geodata/raw/', import.meta.url)
const outputRoot = new URL('../public/data/', import.meta.url)
await mkdir(outputRoot, { recursive: true })

const imageFile = await fromFile(fileURLToPath(new URL('dem/copernicus-glo30-aoi-native.tif', rawRoot)))
const image = await imageFile.getImage()
const [rawWest, rawNorth] = image.getOrigin(), [rawResX, rawResY] = image.getResolution()
const sourceWidth = image.getWidth(), sourceHeight = image.getHeight()
const source = (await image.readRasters({ samples: [0] }))[0]
const boundary = JSON.parse(await readFile(new URL('osm/cat-ba-island-relation.geojson', rawRoot), 'utf8')).features[0]
if (boundary?.geometry?.type !== 'Polygon') throw new Error('Không đọc được ranh đảo Cát Bà từ quan hệ OSM.')
const rings = boundary.geometry.coordinates

function rasterizeIsland() {
  const mask = new Uint8Array(width * height)
  for (let sampleRow = 0; sampleRow < height * supersample; sampleRow++) {
    const latitude = bounds.north - (sampleRow + 0.5) / (height * supersample) * (bounds.north - bounds.south)
    const row = Math.floor(sampleRow / supersample)
    for (let ringIndex = 0; ringIndex < rings.length; ringIndex++) {
      const intersections = [], ring = rings[ringIndex]
      for (let edge = 0; edge < ring.length - 1; edge++) {
        const [x1, y1] = ring[edge], [x2, y2] = ring[edge + 1]
        if ((y1 > latitude) !== (y2 > latitude)) intersections.push(x1 + (x2 - x1) * (latitude - y1) / (y2 - y1))
      }
      intersections.sort((a, b) => a - b)
      for (let i = 0; i + 1 < intersections.length; i += 2) {
        const first = Math.max(0, Math.floor((intersections[i] - bounds.west) / (bounds.east - bounds.west) * (width - 1)))
        const last = Math.min(width - 1, Math.ceil((intersections[i + 1] - bounds.west) / (bounds.east - bounds.west) * (width - 1)))
        for (let column = first; column <= last; column++) mask[row * width + column] = ringIndex === 0 ? 1 : 0
      }
    }
  }
  return mask
}

function sampleBilinear(longitude, latitude) {
  const px = (longitude - rawWest) / rawResX - 0.5
  const py = (latitude - rawNorth) / rawResY - 0.5
  const x0 = Math.floor(px), y0 = Math.floor(py), tx = px - x0, ty = py - y0
  const x1 = x0 + 1, y1 = y0 + 1
  if (x0 < 0 || y0 < 0 || x1 >= sourceWidth || y1 >= sourceHeight) return 0
  const samples = [source[y0 * sourceWidth + x0], source[y0 * sourceWidth + x1], source[y1 * sourceWidth + x0], source[y1 * sourceWidth + x1]].map(Number)
  const weights = [(1 - tx) * (1 - ty), tx * (1 - ty), (1 - tx) * ty, tx * ty]
  let weighted = 0, totalWeight = 0
  samples.forEach((value, index) => {
    if (Number.isFinite(value) && value > -9990) { weighted += value * weights[index]; totalWeight += weights[index] }
  })
  return totalWeight > 0 ? Math.max(0, weighted / totalWeight) : 0
}

function keepLargestIslandComponent(mask) {
  const visited = new Uint8Array(mask.length), queue = new Int32Array(mask.length)
  let originalLandCells = 0
  let largest = new Int32Array(0), largestSize = 0, componentCount = 0
  for (let start = 0; start < mask.length; start++) {
    if (!mask[start]) continue
    originalLandCells++
    if (visited[start]) continue
    componentCount++
    let head = 0, tail = 0
    queue[tail++] = start; visited[start] = 1
    while (head < tail) {
      const index = queue[head++], column = index % width, row = Math.floor(index / width)
      if (column > 0) { const next = index - 1; if (mask[next] && !visited[next]) { visited[next] = 1; queue[tail++] = next } }
      if (column + 1 < width) { const next = index + 1; if (mask[next] && !visited[next]) { visited[next] = 1; queue[tail++] = next } }
      if (row > 0) { const next = index - width; if (mask[next] && !visited[next]) { visited[next] = 1; queue[tail++] = next } }
      if (row + 1 < height) { const next = index + width; if (mask[next] && !visited[next]) { visited[next] = 1; queue[tail++] = next } }
    }
    if (tail > largestSize) { largest = queue.slice(0, tail); largestSize = tail }
  }
  mask.fill(0)
  for (const index of largest) mask[index] = 1
  return { componentCount, keptCells: largestSize, removedCells: originalLandCells - largestSize }
}

const islandMask = rasterizeIsland()
const componentStats = keepLargestIslandComponent(islandMask)
const data = new Int16Array(width * height)
let landCells = 0, minElevation = Infinity, maxElevation = -Infinity
for (let row = 0; row < height; row++) for (let column = 0; column < width; column++) {
  const index = row * width + column
  if (!islandMask[index]) continue
  const longitude = bounds.west + column / (width - 1) * (bounds.east - bounds.west)
  const latitude = bounds.north - row / (height - 1) * (bounds.north - bounds.south)
  const elevation = sampleBilinear(longitude, latitude)
  const value = Math.min(32767, Math.max(0, Math.round(elevation * 10)))
  data[index] = value
  if (value > 0) { landCells++; minElevation = Math.min(minElevation, value / 10); maxElevation = Math.max(maxElevation, value / 10) }
}

await Promise.all([
  writeFile(new URL('cat-ba-dem.bin', outputRoot), Buffer.from(data.buffer)),
  writeFile(new URL('cat-ba-dem.json', outputRoot), JSON.stringify({
    width, height, bounds, format: 'int16-decimeters-little-endian',
    source: 'Copernicus GLO-30 native COG sampled within OSM main-island relation 15981536.',
    resolution: { sourceNominalMeters: 30, runtimeApproxMeters: { eastWest: 33500 / (width - 1), northSouth: 26700 / (height - 1) } },
    clippedToMainIsland: true, boundarySupersample: supersample, componentsBeforeCleanup: componentStats.componentCount,
    removedDetachedRasterCells: componentStats.removedCells, landCells, minMeters: minElevation, maxMeters: maxElevation,
  }, null, 2)),
])
console.log(JSON.stringify({ width, height, landCells, componentsBeforeCleanup: componentStats.componentCount, minMeters: minElevation, maxMeters: maxElevation }, null, 2))
