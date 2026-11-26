import type { BuildingFootprint } from './BuildingLoader'

export type BuildingRole = 'hotel' | 'residential' | 'commercial' | 'landmark'

export function getBuildingRole(building: BuildingFootprint): BuildingRole {
  if (building.tourism === 'hotel' || building.tourism === 'resort' || building.buildingType === 'hotel') return 'hotel'
  if (['restaurant', 'cafe', 'fast_food', 'shop', 'commercial', 'retail'].includes(building.amenity ?? '')
    || ['commercial', 'retail', 'office', 'hotel'].includes(building.buildingType)) return 'commercial'
  if (building.category === 'landmark' || ['school', 'hospital', 'place_of_worship', 'civic'].includes(building.buildingType)) return 'landmark'
  return 'residential'
}

export function getBuildingRenderHeight(building: BuildingFootprint, verticalScale: number) {
  if (building.heightMeters !== null && building.heightMeters > 0) return building.heightMeters * verticalScale
  if (building.levels !== null && building.levels > 0) return building.levels * 3.1 * verticalScale
  // Geometry and use can be mapped accurately while height is absent from OSM.
  // Keep that limitation in `heightStatus`; these are conservative visual-only
  // massing defaults so hotels and shops remain legible in the game world.
  const role = getBuildingRole(building)
  if (role === 'hotel') return 12.4 * verticalScale
  if (role === 'commercial') return 6.2 * verticalScale
  if (role === 'landmark') return 7.5 * verticalScale
  if (['house', 'residential', 'apartments'].includes(building.buildingType)) return 6.2 * verticalScale
  if (building.buildingType === 'ruins') return 1.8 * verticalScale
  // Most image-derived Cát Bà footprints have no mapped height or building
  // class. Give these generic low-rise masses a visible two-storey silhouette
  // while preserving their GIS footprint and leaving verified heights intact.
  return 5 * verticalScale
}
