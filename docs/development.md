# Mountain Cup

Play.command lives at the project root. The other macOS shortcuts are in [launchers](../launchers).

Double-click **Review.command** to start with a spin shot ready. Press F, then P to stage the next move. **Play.command** starts an ordinary single-player match. **Models.command** opens the character viewer. Existing Godot processes keep their loaded scripts and models. Relaunch to pick up edits.

These launchers use Godot 4.8 in ~/Applications. For a fresh checkout, import project.godot first. The game scene is game/match/match.tscn and F5 starts a match.

## Watch and share

**Watch.command** runs a hands-free 11v11 match through the gameplay camera with the normal HUD, arena, match audio and special moves. The camera follows possession and stays off keeper POV. Space pauses, R restarts, N toggles music and V starts or stops a live recording.

**AI Impacts.command** loops three four-second gameplay drills. A bot charges the shot from a set position and the normal AI responds. **Record Impacts.command** opens the same drills in Godot movie mode, closes after one cycle and saves an MP4 with game audio in Highlights.

**Highlights.command** opens the separate broadcast view with freeze frames and zooms. The keys below apply to that view.

| Key | Spectator action |
| --- | --- |
| Space | Pause and resume |
| S | Toggle half speed |
| M | Toggle music during highlight playback |
| C | Toggle between cinematic cuts and a wide view |
| H | Save the current highlight, or the previous seven seconds and next two during a full match |
| Enter | Replay saved plays |
| Left / Right | Previous / next clip during replays |
| Tab | Switch between the full fixture and automatic highlights |
| R | Restart the fixture or reel |

Bookmarks in Godot's user data folder (`user://cup_bookmarks.json`) store time ranges. Gameplay changes can move the events, so export favorites before upgrading.

**Export.command** renders automatic highlights. **Export Saved.command** renders bookmarks and falls back to automatic highlights if none exist. These launch a visible Godot movie recording window and exit after the last clip. Look in **Highlights** for a 30 fps MP4 with sound, or AVI if FFmpeg is unavailable. Allow temporary disk space for an intermediate AVI.

## Controls

| Key | Action |
| --- | --- |
| WASD, Shift | Move and dribble, hold Shift to sprint |
| Left click | Hold to plant and charge. Move the mouse horizontally to aim, up for a lob or down for a low drive. Release to kick. Start with S held for a back kick. Right click while charging to fake, or right click otherwise to free the pointer. |
| Space | Jump in place or while moving. Hold left click before or after jumping and release in midair to kick. Full charge takes half a second. |
| Control or X | Slide toward the ball for 25 stamina. Ground contact can win possession. |
| V | Start or stop recording the game and game audio to Recordings. Five-minute limit per clip. |
| E | Pass toward movement or mouse aim. Control follows the pass and possession. |
| Q | Switch toward a teammate. Without directional input, prioritize the ball. |
| F | Use the selected player's skill. Both goalkeepers are AI-controlled. |
| F or left click while holding | Release a held ball after 0.3 s. Charge the torso blast for 1.5 s. Automatic launch at 3 s. |
| Esc, R | Pause solo. R restarts at full time for solo or host, or resets a drill to a fresh match. |
| Tab, K | Solo only. Change sides or cycle red spiral keeper, gold reflex keeper and torso specialist. |
| P | Solo only. Stage the next drill. F triggers it. R leaves drills and starts a fresh match. |
| 1, 2, 3, 4, 5 | Solo shortcuts to striker, second forward, left back, centre back or winger |
| G | Impact drill. Hold left click without turning, aim low and release beyond 80%. R returns to a fresh match. |
| N | Toggle match music |
| J | Toggle edge hints. Gold points to the attacking goal, mint points to the ball. |
| M | Leave solo match for the model viewer. Enter starts a fresh match. |
| Viewer | Tab changes groups. 1–5 portraits, 0 lineup, B cycles boot angles. Drag or arrows rotate, scroll zoom, R previews running at normal speed. Space cycles signature and other clips. |

Three-minute arcade games. The default camera is left of the player. Cinematic angles temporarily take over on signature actions. The simulation continues. Sky Leap keeps the shoulder view. Scoring pauses live play for the net impact, a slow replay, cheering fans and a coach reaction. Stay near a downed teammate for one second to help them up.

## Motion drills

P cycles the spin shot, storm shot, leap, torso cannon, flurry, header, shield and sliding tackle. For the torso cannon, tap F once to catch, then again at full charge to launch. During a match the centre back can also intercept using F. The yellow keeper's spiral requires a goal-bound shot.

## Two-human LAN match

On a trusted LAN launch from the project directory. Use the same version on both computers. Replace the example address with the host's LAN address.

```sh
./Play.command -- --host
./Play.command -- --join=192.168.1.25
```

UDP 24711. The host runs Shaolin and the joining human controls Team Evil. The host runs the simulation and sends snapshots 30 times per second. Each human controls one player at a time. AI runs all other players and takes over if the guest leaves. Tested with two processes on one Mac. No cross-machine testing, matchmaking, authentication, prediction or hosting service.

## Prototype scope

Eight athletic models and two sideline coaches share procedural Blender rigs. The 22 slots have individually tuned skills, several using shared dash, shot, interception or pass mechanics. The five yellow field specialists, keeper options and two opposing specialists draw on the [cast descriptions](https://en.wikipedia.org/wiki/Shaolin_Soccer#Cast). Other roles and moves fill gaps in the cast list. The facial sculpts and mascot patches are stand-ins. The number for the red keeper is provisional. See [visual research](ART_RESEARCH.md).

The 17 athlete clips use 60 Hz procedural keyframes with delayed hair and garment motion baked into the rig. Long hair trails the head and the shirt hem and loose cuffs move with each stride. Match animations are supplemented by rotations, lift, effects and joint-based ball placement. No finger articulation, full cloth simulation, joint-based ragdoll or motion capture. Ball contact, crossbar alignment and foot planting remain approximate. The scoreboard follows match time. Crowd close-ups use rigged fans. Shirt tears are a material effect with animated fragments. Knockbacks use scripted motion and skeletal poses. Sound is synthesized. Arcade rebounds replace throw-ins, corners and goal kicks. No fouls, offsides, referee or formal substitutions system.

## Character assets

The shared head and arm geometry in `tools/anatomy.npz` derives from Blender Studio’s [Human Base Meshes 1.4.1](https://download.blender.org/demo/asset-bundles/human-base-meshes/human-base-meshes-bundle-v1.4.1.zip), Body Male – Realistic (CC0). The generator fits the sculpt and baked color samples to each soccer rig. `tools/groom.py` projects the hair roots onto the fitted scalp and weights the tips to `hair_flow`. The two shaved heads skip this step.

Keep the GLBs and `game/players/kit.gd` together. The shader uses the exported UV ranges to separate cloth, skin, hair, eyes and footwear. It reads the face color from `complexion.png`, normal XY and roughness from `dermis.png`, and garment detail from `brocade.png` and `knit.png`. Both the studio and the match use this shader.

Keep the eight player imports at 60 Hz to preserve the run's planted frames. The 40-interval cycle is authored at 6 m/s. Run `tests/stance_test.gd` to check minimum boot height and forward drift at that speed. The test samples each foot at 120 Hz on level ground.

## Development

Run from the project root. The first command uses Blender 4.5 to regenerate all GLBs and overwrites manual edits to them. Append `-- striker black` to rebuild just those two models.

```sh
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P tools/build_models.py
python3 tools/check_motion.py
~/Applications/Godot.app/Contents/MacOS/Godot --headless --import
~/Applications/Godot.app/Contents/MacOS/Godot --headless --script tests/tests.gd
~/Applications/Godot.app/Contents/MacOS/Godot --headless --script tests/integration.gd
~/Applications/Godot.app/Contents/MacOS/Godot --headless --script tests/motion_test.gd
~/Applications/Godot.app/Contents/MacOS/Godot --headless --script tests/stance_test.gd
~/Applications/Godot.app/Contents/MacOS/Godot --headless --script tests/director_test.gd -- --highlights
```

## Project layout

| Folder | Contents |
| --- | --- |
| [game/match](../game/match) | Match scene, rules, AI and LAN play |
| [game/players](../game/players) | Kits and procedural movement |
| [game/stadium](../game/stadium) | Arena, spectators, weather and turf |
| [game/presentation](../game/presentation) | HUD, effects, sound and goal cinematics |
| [game/replays](../game/replays) | AI showcases, broadcast and recording |
| [game/studio](../game/studio) | Model viewer |
| [assets](../assets) | Models, audio and textures |
| [tests](../tests) | Headless Godot checks |
| [tools](../tools) | Asset generation, animation validation and video production |
