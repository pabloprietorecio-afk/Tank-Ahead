# Historical vehicle modelling — reference baseline

## Modelling policy

- Model a named production mark/configuration, not an anonymous generic tank. Record the chosen mark and the evidence used.
- Keep the exterior dimensions and major silhouette in real-world proportions. Gameplay scale must be a uniform scale factor; it must not distort width, length or height independently.
- Treat track width, track outer span, hull width and removable/variant-specific fittings as separate measurements.
- Build high-detail geometry for close inspection and use distance/device-aware LOD to remove only small details at lower quality. LOD must never alter the vehicle's silhouette or dimensions.
- Add detail only when supported by photographs, technical drawings or museum references for the chosen mark.

## Churchill baseline — Mk VII candidate

The current resource is named only "CHURCHILL". For a consistent model, use a clearly identified mark. The existing heavy-protection/gameplay profile makes the Mk VII a reasonable candidate, but the variant should remain explicit in the resource and gallery.

Reference dimensions:
- Overall length: approximately 7.54 m.
- Overall width with side air louvres: approximately 3.25 m.
- Width without the side louvres / over tracks: approximately 2.74 m.
- Height: approximately 2.49 m.
- Track width: approximately 0.56 m.
- The Churchill's characteristic running gear has eleven small road wheels per side; the tracks wrap high around the hull.
- Mk VII: redesigned, more heavily armoured late variant; 75 mm gun in the standard gun-tank configuration.

The sources do not all report dimensions in exactly the same way. Keep "overall width with louvres" distinct from "width over tracks"; do not collapse them into one number.

### Sources
- US War Department, FM 30-40 (1943), Recognition Pictorial Manual on Armored Vehicles, Churchill identification drawing and dimensions: https://hmcthebigredone.com/wp-content/uploads/2025/06/FM-30-40-1943-Recognition-Pictorial-Manual-on-Armored-Vehicle.pdf
- The Tank Museum, Churchill collection history and mark development: https://tankmuseum.org/tank-nuts/tank-collection/churchill-iv
- Churchill Mk VII dimensions and specifications: https://www.onwar.com/wwii/tanks/uk/uk004churchill7.html
- Churchill Mk IV/V/VI dimension tables distinguishing width with and without side louvres: https://wardrawings.be/WW2/Files/1-Vehicles/Allies/3-UK/04-InfantryTanks/Mk4-Churchill/Data/Churchill-Mk6.htm

## Current implementation audit

The present TankModel uses a generic hull/track construction shared by multiple vehicles. For the Churchill resource, the generic constants and resource scale imply a width-to-length ratio substantially broader than the documented vehicle. The model needs a Churchill-specific track envelope and side-louvre treatment; changing paint or adding surface detail alone will not solve the silhouette error.

## Planned asset quality tiers

- High: full running-gear and track-link detail, hatches, vision blocks, weld/cast seams, fittings, stowage and mark-specific equipment.
- Medium: preserve exact silhouette and major components; simplify hidden/very small geometry and track-link repetition.
- Low: preserve dimensions, silhouette, turret and gun; reduce small fittings, material complexity and distant wheel detail.

All three tiers must depict the same historically correct vehicle.

## Implemented first modelling pass (Churchill Mk VII and running gear)

The in-game Churchill entry is now explicitly pinned to the **Churchill Mk VII, 75 mm gun tank** instead of blending generic Churchill marks.

Dimension targets used by the procedural model:
- Overall length: 7.67 m (25 ft 2 in).
- Overall width including side louvres: 3.25 m (10 ft 8 in).
- Width over tracks: approximately 2.74 m (9 ft 1 in).
- Track width: approximately 0.56 m.
- Overall height: approximately 2.49 m.
- Eleven small road wheels per side.
- Rear drive sprocket and front idler.

The resource's model proportions now resolve to approximately 7.67 m length. The track envelope is independently constrained to approximately 2.74 m, while the side louvres define the 3.25 m overall width. This keeps the two width measurements separate. The model also uses the cast-turret profile and commander cupola associated with the selected late mark.

The model generator now has vehicle-specific running-gear layouts for:
- Churchill: eleven small road wheels, narrower tracks and rear drive sprocket.
- Tiger I: eight triple-wheel stations per side (24 road wheels).
- Panther: nine paired/interleaved wheel stations (18 wheels per side).
- Tiger II: nine paired/interleaved wheel stations.
- Elefant: six paired stations.
- Panzer IV: eight paired stations and four return rollers.
- Panzer III / StuG III: six stations.
- Marder III: four stations.

These are geometry-level improvements to the current procedural model, not a claim that every external fitting, weld, casting texture or production sub-variant has been fully recreated. Remaining work is to validate each vehicle against orthographic references and refine each named mark/production version individually.

## Adaptive vehicle detail

Vehicle detail follows the existing AUTO/manual scenery profile:
- **High**: 16-segment road-wheel surfaces, 20-tooth drive sprocket geometry, and the full stowage/tool detail already authored by the model.
- **Medium**: 12-segment wheels and 16-tooth sprocket geometry.
- **Low**: 8-segment wheels, 12-tooth sprocket geometry, and optional stowage/tool micro-geometry omitted.

The silhouette, hull dimensions, turret, gun, track envelope and historically defining wheel count remain unchanged at every quality level. This is intentionally separate from distance-based LOD: distance LOD can simplify a tank that occupies few screen pixels, while device quality controls the amount of geometry built for the session.

## Performance implementation notes

Godot's documentation recommends combining mesh LOD with visibility ranges/HLOD and using simpler distant materials where the visual difference is negligible. It also notes that mobile GPUs are particularly sensitive to concentrated small geometry and pixel/overdraw cost. Resolution scaling can reduce GPU load on devices that are GPU-bound, but should complement rather than replace geometry and effect settings.

References:
- Churchill dimensions and track layout: https://www.britishmilitaryhistory.co.uk/wp-content/uploads/sites/124/2024/08/The-Assault-on-Brest-V3_1.pdf (Appendix B).
- Tiger I early/late road-wheel arrangements and Tiger II wheel count: https://tankmuseum.org/article/tiger-wheels.
- Panther suspension and 18 overlapping road wheels per side: https://tankmuseum.org/tank-nuts/tank-collection/panther/
- Godot mesh LOD: https://docs.godotengine.org/en/4.6/tutorials/3d/mesh_lod.html
- Godot visibility ranges / HLOD: https://docs.godotengine.org/en/4.6/tutorials/3d/visibility_ranges.html
- Godot GPU optimization: https://docs.godotengine.org/en/latest/tutorials/performance/gpu_optimization.html
- Godot resolution scaling: https://docs.godotengine.org/en/4.4/tutorials/3d/resolution_scaling.html
