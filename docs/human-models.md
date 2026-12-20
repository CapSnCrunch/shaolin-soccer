# Human athletes in Mountain Cup

Use the adult male and female meshes in Blender’s [Human Base Meshes bundle](https://download.blender.org/demo/asset-bundles/human-base-meshes/). The [Blender project asset inventory](https://projects.blender.org/blender/blender/commit/4c4293010c2e21122b54681cd22556b727efbb11) identifies the bundle as CC0 and credits Blender Studio and community contributors. The [Studio base mesh workflow](https://studio.blender.org/training/realistic-human-research/use-of-base-meshes/) explains the relaxed A-pose and quad layout. It also cautions that sculpt topology still needs deformation tests.

## Godot model review

![First five athletes](media/models/group-0.jpg)
![Coaches and three other kit variations](media/models/group-1.jpg)

| Striker | Spiral keeper | Crush Grip keeper |
| --- | --- | --- |
| ![Striker](media/models/striker.jpg) | ![Spiral keeper](media/models/red.jpg) | ![Long-haired keeper](media/models/green.jpg) |

| Run | Kick | Jump |
| --- | --- | --- |
| ![Run](media/models/run.jpg) | ![Kick](media/models/kick.jpg) | ![Jump](media/models/jump.jpg) |

Open Models.command in the launchers folder for an interactive review. Press R for running, Space to cycle animations, Tab to change groups, or 1–5 to inspect a face. For a reproducible set of stills, run `./Play.command game/studio/studio.tscn -- --study`. The viewer saves the captures under previews and closes automatically.

## Build and fit

See [the rebuild instructions](development.md#development) for the exact source archive and export commands.

Set `CUP_HUMAN_BLEND` to the extracted `human_base_meshes_bundle.blend` file. Keep the source scene outside the Godot project. Read only the body assets at their base resolution and fit their landmarks to the existing meter-scale rig, facing Blender −Y with Z up. Keep original face proportions distinct across roles. Use the full body as the garment fitting surface, then prune hidden faces from the exported player. This follows the [Studio retopology guidance](https://studio.blender.org/training/realistic-human-research/retopology/).

The following techniques informed the fitting process. Fit each garment separately. Preserve room under the arms and around bent knees. A positive [Shrinkwrap offset](https://docs.blender.org/manual/en/4.1/modeling/modifiers/deform/shrinkwrap.html) gives clearance. For weight transfer, [interpolate the nearest surface](https://docs.blender.org/manual/en/5.0/modeling/modifiers/modify/data_transfer.html) within the corresponding limb. Avoid mapping a palm to a thigh when they nearly touch. Keep the collar pinned and grade additional motion toward cuffs and hem. Pin hair at the roots and apply damped secondary motion at the ends after evaluating the main clip, as in Godot’s [spring bone system](https://docs.godotengine.org/en/stable/classes/class_springbonesimulator3d.html).

The exporter uses a radial fit for the torso and hand-authored weights for the sleeves and shorts. [Hair generation](../tools/human_hair.py) uses a fitted scalp with overlapping locks. The lock shapes follow the clumping principle in [Epic’s hair card guide](https://dev.epicgames.com/documentation/metahuman/hair-card-generator-in-dataflow-in-unreal-engine). They are solid geometry with a single spring-driven bone per hairstyle.

## Motion checks

- Compare foot contact, loading, toe-off and flight on both legs using the [stance, swing and flight phases](https://pmc.ncbi.nlm.nih.gov/articles/PMC3497945/). Test a complete running cycle for planted-foot drift and a seamless wrap.
- For the instep kick, lead with the thigh and extend the lower leg into contact. Check the supporting foot, ball center and recovery from the side. See [Kellis and Katis on kicking mechanics](https://pubmed.ncbi.nlm.nih.gov/24149324/).
- Block anticipation, takeoff, apex, contact and landing before fine overlap. Drive height in the match simulation to prevent double lift. See [Blender Studio’s jump exercise](https://studio.blender.org/training/animation-fundamentals/5d69ada9bdd59b8da08f9f92/).

Export named, sampled [glTF actions](https://docs.blender.org/manual/en/4.1/addons/import_export/scene_gltf2.html) to GLB with four normalized influences per vertex, skin, normals and vertex colors. Check [Godot import settings](https://docs.godotengine.org/en/latest/tutorials/assets_pipeline/importing_3d_scenes/import_configuration.html), run `tools/check_motion.py`, then inspect the actual imported clips. Structural checks alone cannot identify cloth clipping, incorrect eye placement or foot sliding.


## What the current transfer does

The `fitted_body` function in [human_body.py](../tools/human_body.py) retains all 10,582 source vertices for each anatomically fitted rest model. [tailor.py](../tools/tailor.py) samples this surface to drape the shirt. The final skin includes the exposed face and neck plus the relevant arms, hands and knees. Garments, gloves, cleats, eyebrows, eyes and hair are separately built geometry. The shared rig blends skin across the neck, elbow and knee. Fingers follow the forearm and eyes follow the head. Independent finger articulation, blinking, expressive facial controls and contact-corrective shapes remain future work.
