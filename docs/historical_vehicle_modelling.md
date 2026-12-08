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