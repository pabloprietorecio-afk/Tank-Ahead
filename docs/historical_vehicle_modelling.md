# Historical vehicle modelling — reference baseline

## Modelling policy

- Model a named production mark/configuration, not an anonymous generic tank. Record the chosen mark and the evidence used.
- Keep the exterior dimensions and major silhouette in real-world proportions. Gameplay scale must be a uniform scale factor; it must not distort width, length or height independently.
- Treat track width, track outer span, hull width and removable/variant-specific fittings as separate measurements.
- Build high-detail geometry for close inspection and use distance/device-aware LOD to remove only small details at lower quality. LOD must never alter the vehicle's silhouette or dimensions.
- Add detail only when supported by photographs, technical drawings or museum references for the chosen mark.

## Churchill baseline — Mk VII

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

## Planned asset quality tiers

- High: full running-gear and track-link detail, hatches, vision blocks, weld/cast seams, fittings, stowage and mark-specific equipment.
- Medium: preserve exact silhouette and major components; simplify hidden/very small geometry and track-link repetition.
- Low: preserve dimensions, silhouette, turret and gun; reduce small fittings, material complexity and distant wheel detail.

All three tiers must depict the same historically correct vehicle.

## Implemented first modelling pass (Churchill Mk VII and running gear)

The in-game Churchill entry is now explicitly pinned to the **Churchill Mk VII, 75 mm gun tank** instead of blending generic Churchill marks.

Dimension targets used by the procedural model:
- Overall length: 7.54 m for the Mk VII represented here.
- Overall width including side louvres: 3.25 m (10 ft 8 in).
- Width over tracks: approximately 2.74 m (9 ft 1 in).
- Track width: approximately 0.56 m.
- Overall height: approximately 2.49 m.
- Eleven small road wheels per side.
- Rear drive sprocket and front idler.

The resource's model proportions now resolve to approximately 7.54 m length. The track envelope is independently constrained to approximately 2.74 m, while the side louvres define the 3.25 m overall width. This keeps the two width measurements separate. The model also uses the cast-turret profile and commander cupola associated with the selected late mark.

The model generator now has vehicle-specific running-gear layouts for:
- Churchill: eleven small road wheels, narrower tracks and rear drive sprocket.
- Tiger I: eight triple-wheel stations per side (24 road wheels).
- Panther: eight overlapping road-wheel stations per side, 860 mm in diameter.
- Tiger II: nine paired/interleaved wheel stations.
- Ferdinand (Kursk, July 1943): six stations per side. The existing save identifier is `elefant`.
- Panzer IV: eight paired stations and four return rollers.
- Panzer III / StuG III: six stations.
- Marder III: four stations.

## Close-up geometry references

The model uses metres. Compare the assembled hull, turret and gun with the barrel horizontal. Exclude flexible aerials and crew. Record roof equipment when comparing height. The gallery regression checks overall dimensions and minimum turret body heights. The latter are visual regression limits derived from the chosen models.

| Gallery model | Hull / overall length (m) | Overall width / height (m) | Reference |
| --- | --- | --- | --- |
| Churchill Mk VII | 7.54 / 7.54 | 3.25 / 2.49 | [Mk VII dimensions](https://wardrawings.be/WW2/Files/1-Vehicles/Allies/3-UK/04-InfantryTanks/Mk4-Churchill/Data/Churchill-Mk7.htm), [Bovington turret photograph](https://www.historyofwar.org/Pictures/pictures_churchill_VII_turret_left.html) |
| M8 Greyhound | 5.00 / 5.00 | 2.54 / 2.25 | [AFV Database dimensions](https://afvdatabase.com/usa/lacm8.html), [M49C ring photographs](https://afvdatabase.com/usa/pics/lacm8/lacm8.html) |
| Crusader Mk III | 5.97 / 6.31 | 2.77 / 2.24 | [Mk III dimensions](https://wardrawings.be/WW2/Files/1-Vehicles/Allies/3-UK/03-CruiserTanks/Mk6-Crusader/Data/Crusader-Mk3.htm), [Tunisia, IWM NA 323](https://commons.wikimedia.org/wiki/File:Crusader_Mk_III_tanks_in_Tunisia,_31_December_1942._NA323.jpg) |
| Sd.Kfz. 234/2 | 6.02 / 6.80 | 2.40 / 2.33 | [Dimensions](https://www.wardrawings.be/WW2/Files/1-Vehicles/Axis/1-Germany/09-ArmoredCars/8-rad/Data/Sd.Kfz.234-2.htm), [IWM STT 7861](https://www.iwm.org.uk/collections/item/object/205095129) |
| Ferdinand | 6.80 / 8.14 | 3.38 / 2.97 | [Early vehicle dimensions](https://www.wardrawings.be/WW2/Files/1-Vehicles/Axis/1-Germany/04-Panzerjaegers/Jagdpanzer-Tiger%28P%29/Data/Ferdinand-Elefant_early.htm), [Kubinka vehicle](https://preservedtanks.com/Profile.aspx?UniqueID=82) |

The two lengths can differ through gun overhang. The three rotating open turrets are the M8, BA-64 and M10. The Marder III has a fixed open fighting compartment. The flat sides and two circular hatches of the 1942 T-34/76 are intentional.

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
- Panther suspension and development: https://tankmuseum.org/tank-nuts/tank-collection/panther/
- Godot mesh LOD: https://docs.godotengine.org/en/4.6/tutorials/3d/mesh_lod.html
- Godot visibility ranges / HLOD: https://docs.godotengine.org/en/4.6/tutorials/3d/visibility_ranges.html
- Godot GPU optimization: https://docs.godotengine.org/en/latest/tutorials/performance/gpu_optimization.html
- Godot resolution scaling: https://docs.godotengine.org/en/4.4/tutorials/3d/resolution_scaling.html
