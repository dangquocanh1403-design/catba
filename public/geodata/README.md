# Cat Ba GIS data

This GIS stage covers the **main Cat Ba island only**. The source search window is WGS84 `106.903056..107.118056 E, 20.711111..20.879167 N`; it is not used as the island outline. The outline comes from the named OSM island relation `15981536` (Đảo Cát Bà), with a projected area of approximately 167.16 km².

## Rebuild

From the repository root, run:

```sh
npm run gis:fetch
npm run gis:buildings
```

`gis:fetch` saves the named OSM relation, four small OSM API extracts covering the search window, and cropped Copernicus DEM COG windows in `raw/`. `gis:buildings` queries Overture's STAC catalog and only the building GeoParquet shard that intersects the AOI, filters its footprints against the main-island boundary, and then processes all GIS outputs. `gis:process` can be run by itself after raw OSM, DEM, and Overture data have been fetched. Network access is needed for the fetch commands. The Overture query uses the pinned Node DuckDB dev dependency and DuckDB `httpfs`/`spatial` extensions.

## Outputs

- `processed/island_boundary.geojson`, `coastline.geojson`, `roads.geojson`, `buildings.geojson`, `hotels.geojson`, `accommodations.geojson`, `restaurants.geojson`, `landuse.geojson`, `natural_features.geojson`, `landmarks.geojson`
- `processed/building_attributes.json` and `building_sources.json` with per-feature IDs, source records, licenses, coordinates, footprint area, names, classifications, and explicit `VERIFIED` / `ESTIMATED` / `UNKNOWN` statuses
- `processed/terrain_dem.tif` and `processed/metadata.json`
- `preview/catba_2d_map.png`, `catba_elevation_map.png`, `catba_roads_map.png`, `catba_town_buildings_map.png`, and editable SVG counterparts
- browser runtime footprint data at `public/data/cat-ba-building-footprints.json`
- `raw/source-metadata.json`, `raw/osm/`, `raw/dem/`, `raw/overture/`

The 2D map uses actual DEM relief/hillshade underneath OSM transport and place features. `catba_town_buildings_map.png` shows town footprints individually and colors them by source. `catba_elevation_map.png` adds 50 m contour intervals. The current main-island building layer has 8,731 unique footprint features: 368 OSM footprints plus 8,363 Overture additions, with 268 OSM-derived records matched by source ID and merged. These counts are processing results, not a guarantee of complete real-world coverage.

## Sources and terms

- OpenStreetMap API and island relation: [OSM API](https://wiki.openstreetmap.org/wiki/API_v0.6), [relation 15981536](https://www.openstreetmap.org/relation/15981536). OSM data is © OpenStreetMap contributors and licensed under the [ODbL](https://www.openstreetmap.org/copyright). Credit OpenStreetMap contributors when redistributing derived map data.
- Building footprints: [Overture Maps Buildings](https://docs.overturemaps.org/getting-data/cloud-sources/), release `2026-10-21.0`, filtered to the main-island polygon. Overture's [Buildings theme](https://docs.overturemaps.org/attribution/) uses ODbL and contains sources including OSM, Google Open Buildings (CC BY 4.0), and Microsoft ML Building Footprints (ODbL). Per-record source and confidence fields are retained. Attribution: `© OpenStreetMap contributors, Overture Maps Foundation`; Google Open Buildings and Microsoft source details remain on each record.
- Elevation: [Copernicus DEM GLO-30](https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM), distributed under the [Copernicus DEM License](https://doi.org/10.5270/ESA-c5d3d65). This product is a **digital surface model (DSM)**; vegetation and buildings can affect elevations, so it is not a bare-earth terrain survey.

Retrieval timestamps, source files, CRS, data counts, and processing notes are recorded in the adjacent metadata JSON files. The processed OSM extract currently uses bbox API nodes and ways; relation-based land-use multipolygons other than the island boundary are not included. OSM coverage also reflects volunteered mapping and is not guaranteed to be complete. Overture's Google/Microsoft-derived footprints are imagery detections; they do not confirm current building use or construction. Most Cát Bà features have no verified height, floor count, façade, or roof attributes. These remain `null`/`UNKNOWN` in data; approximate game appearance is marked `ESTIMATED`.

## Visual reference check

The PNGs are a cartographic rendering of the downloaded vector and elevation data. For a live reference comparison, inspect the same island in [OpenStreetMap](https://www.openstreetmap.org/relation/15981536). This repository does not package OSM raster tiles: the standard tile service is intended for online viewing and its tile usage policy restricts bulk/offline tile capture. The OSM source geometry itself is retained in `raw/osm/` for direct GIS comparison.

## Current 3D building coverage

The runtime renderer extrudes each exact footprint into a low-poly body and switches detailed/far geometry by chunk distance. It does not yet reconstruct verified frontage, balconies, signage, roof forms, or individually modeled hotel silhouettes. building_profiles.json is the per-named-building review inventory; empty reference_assets means no licensed image has been packaged. Hôtel Perle d’Orient has a linked public visual reference, but its game appearance remains an unimplemented estimated profile.

The per-named-building profiles are written to processed/building_profiles.json. Source-linked images are references only; no third-party imagery has been copied into public/assets/buildings/reference. The assets folders are reserved for future original or permissively licensed models and textures.

## Xanh Island 3D district draft

Xanh Island is currently `BLOCKED_PENDING_VERIFIED_GIS` and its estimated geometry is not loaded into the playable 3D scene. The boundary, parks, amenities, and plan blocks were digitized from a non-georeferenced brochure fitted to two OSM cove centroids; they are `ESTIMATED`, not surveyed positions. Nearby OSM/Overture context and a 30 m DSM are not approved as-built project data.

Run `npm run gis:xanh` to rebuild the draft source layers and 2D reference map. Run `npm run gis:xanh-audit` to generate the source-coordinate map, game-coordinate map, transform overlay, and QA report under `preview/xanh-island/` and `processed/xanh-island/qa-report.*`. The overlay checks the coordinate conversion arithmetic only; it cannot validate absolute position. Do not build or enable detailed 3D until the project boundary and source plan are georeferenced against independently surveyed control points and the 2D QA passes. Required inputs are listed in `processed/xanh-island/qa-report.md`.

The playable terrain grid is regenerated with `npm run terrain:runtime` after `npm run gis:process`. It samples the native 30 m DEM only inside a 4× supersampled mask of the OSM Cát Bà island boundary, then keeps the largest connected land component in a 768 × 576 runtime grid; ocean and land outside the island remain sea-level. Town relief is gently flattened over the central 11 world units and blends back into the surrounding hills over the next 9 units. This keeps narrow isthmuses from disappearing during resampling while retaining the outer limestone terrain.
