# Xanh Island GIS accuracy review

**Status:** BLOCKED_PENDING_VERIFIED_GIS

## Results

- GIS to game transform round-trip maximum error: 0.000e+0 m over 9,536 vertices. This validates the arithmetic only, not source geolocation.
- Estimated project polygon area: 457896.3 m²; official EIA reference: 457,765 m²; difference: 0.03%. The polygon is digitized from a brochure and is not a verified parcel boundary.
- Masterplan observed scale from the two OSM cove anchors: 1.2375 m/pixel; applied scale: 1.1300 m/pixel; difference: -8.69%.
- Independent surveyed checkpoints: 0. The two anchors were reused to fit the brochure image and cannot validate it independently.
- Existing OSM/Overture road-building intersection pairs flagged for review: 0. This is a geometry diagnostic on context data, not a design compliance result.

## Blockers

- Approved 1:500 plan boundary as GeoPackage, SHP, DXF, DWG, or a coordinate table with CRS and vertical datum.
- Survey control points that tie the approved project boundary to WGS84/EPSG:4326 or a documented VN-2000 to EPSG:32648 operation.
- Dated as-built shoreline and reclamation boundary, preferably survey/CAD or orthophoto with acquisition date and stated accuracy.
- Approved or as-built road centerlines/edges and complete project building footprints with stable IDs.
- Verified building heights/floors and surveyed site elevation/fill surfaces with stated vertical datum and accuracy.
- Independent checkpoints not used to georeference the brochure, for positional and scale residual reporting.

## Disposition

2D source/game maps and a transform overlay are generated for review. The Xanh Island estimated 3D scene layer is disabled until the missing sources are supplied and independent checks pass.

The official EIA confirms the project area and cites the approved 1:500 plan, but this workspace does not include that plan's georeferenced boundary or CAD/GIS geometry. The 2D overlay therefore tests only the local-coordinate transformation; it cannot establish the map's absolute positional accuracy.
