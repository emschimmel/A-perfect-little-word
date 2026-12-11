# 3D village map

Status: Decided (D-401/D-490). Scope: the village map view only.

## Rules

| Topic | Rule |
|-------|------|
| Technology | SceneKit through SwiftUI `SceneView`/`NSViewRepresentable`; system framework, no package; works with the Command Line Tools (spike-verified, builds) |
| Data | The scene is built from `WorldSnapshot` only (grid positions, building appearance, season, weather, `dayProgress`). No data-contract change; no game rules in scene code |
| Camera | Oblique overview and street view; street view permits horizontal rotation but cannot be turned upside down. Pan is available with the keyboard without directional buttons; use one zoom control, not both slider and buttons (D-490). Zoom limits follow `world-map-layout.md` |
| Models | Simple shapes built in code (boxes, cylinders, cones, spheres) coloured like the mockup; no imported model files. Wall and roof colours follow building customisation |
| Sky and light | Sun and light follow the village clock; night is dark (as in D-397/D-398 day/night); season and weather (rain, snow, heatwave tint) are visible |
| Selection | Clicking a building or resident opens the same popups and selection as the 2D mockup; tables, settings and info popups stay 2D SwiftUI |
| Interiors | Castle rooms (D-365…D-398 layout, doors, stairs, balcony) and building interiors (school, house) are 3D scenes too, as far as feasible; where a view cannot be 3D yet it falls back to 2D |
| Movement | Residents move along the grid routes from `travel-distances.md`; the scene only interpolates between snapshot positions |
| Performance | Same soft cap as D-335; the scene must stay smooth at 200 workers on macOS 14; reduce detail instead of dropping features |
| Style setting | Setting `visualStyle`: low-poly (default, bright mockup colours), realistic (softer colours, shadows) or cartoon (black outlines), chosen in the settings menu (D-403). Only materials, lighting and outlines differ; geometry, positions and behaviour are identical. Applies to map and interiors |
| Mockup | `mockups/dorp-kaart-voorbeeld.html` stays 2D and unchanged; it remains the reference for layout, colours and behaviour |

## Not decided here

Animation detail (walk cycles) and shadows are implementation choices; test on the development Mac (D-469).

## Sources

D-401/D-490, `world-map-layout.md`, `travel-distances.md`, `ui-feasibility.md`.
