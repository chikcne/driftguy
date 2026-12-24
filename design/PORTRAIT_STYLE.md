# Making a keeper portrait

A keeper's portrait is a photograph of a model. Each keeper is a bust built in code, like the cars: `godot-proto/scripts/busts/<outpost_id>.gd`. A tool seats the bust in a small studio, lights it, and saves the picture the game shows, `godot-proto/art/portraits/<outpost_id>.png`. The game still loads a PNG, so a portrait costs nothing at run time.

`KEEPER_GUIDE.md` has the spec (size, margins); `CAST.md` and each biome brief say who the keeper is. This file is the method. Tally (`desert_path.gd`) and Ma Dray (`plains_path.gd`) are the two to read first; Tally was modelled after a drawing, and the look of the whole cast follows hers.

## The look

A drawing in the round, to sit with the game's cel-shaded, painted world:

- **Smooth forms in two flat tones**, with one crisp edge where the light stops. No gradients and no facets.
- **An ink line** round every part (`KeeperBust.INK`, a dark brown), and the lines of the face drawn on it: creases, lids, the curl of a nostril.
- **Strong features.** A face with its own skull, a defined nose, heavy brows, the marks of its age. Not a generic head with different hats.
- **A trace of brush strokes** over every colour, and a plain painted ground behind in the keeper's palette. No scenery.
- **One light with shadows**, and at most one second light without them: a rim, a lamp from below.

It must read at 195 by 240 px and at 100 by 125 px, and be told apart from the other fourteen there by silhouette (the "Told apart in a thumbnail" table in `CAST.md`).

## The pieces

| File | What it is |
| --- | --- |
| `scripts/busts/keeper_bust.gd` | `KeeperBust`, the base class every keeper extends: the head, the features, hats, the body, hands. Its header lists every piece. |
| `scripts/busts/bust_kit.gd` | `BustKit`, the mesh builder: skins over rings, tubes, ropes, balls, boxes, flat marks, and rays onto what is built. |
| `scripts/busts/keeper_studio.gd` | `KeeperStudio`: the ground, the light and the camera. |
| `tools/keeper_portraits.gd` | Takes the pictures. |
| `shaders/look/keeper_painted.gdshader`, `keeper_ink.gdshader`, `keeper_backdrop.gdshader` | The two tones and the second light; the ink line; the ground. |

Everything is in metres. The chin is at the origin, +Y is up, +Z is where the keeper faces, +X is the keeper's left (the viewer's right). A side is -1 for the keeper's right and 1 for their left. An angle round the head is in degrees: 0 ahead, 90 the left ear.

## Building a keeper

Make `scripts/busts/<outpost_id>.gd`, `extends KeeperBust`, and override `_build()`. In order:

1. **Light and frame.** `key_from`, `key_color` and `shadow_light` (what the shadow tone is lit by: this is where the brief's shadow colour goes); `second_from`, `second_color`, `second_reach` for a rim or a lamp; `ground_behind_lit` and `ground_behind_shadow`; `frame_middle` and `frame_height`; `view_rise_deg` for a view from above or below.
2. **Pose.** `turn_deg` for the shoulders, `head_turn_deg`, `head_nod_deg` and `head_tilt_deg` for the head on them.
3. **The head.** Set `skin`, the `skull` sections and the `sculpt` pushes, then call `head_skin()`. The sections are the face: a child has a big cranium and a small jaw, a gaunt face is long and hollow under the cheekbone. Start from the keeper nearest in build and change it.
4. **Features.** `eye()`, `brow()`, `ear()`, `nose()`, `mouth()`, `glasses()`, then `crease()` for every line the face has. `mouth()` opens, with teeth, and `jaw_drop` lets the chin hang for it.
5. **What is on the head.** `shell()` for hair, a scarf or a knitted cap; `crown()` and `brim()` for a hat and its brim or peak. Anything else is a `BustKit` of your own, added with `add_part(kit, head)`.
6. **The body.** Set `chest`, then `neck()`, `shoulders()`, `arm()`, `collar()`. Clothes are drawn on the chest with `decal()` and `chest_line()`.
7. **Hands and what they hold.** `hand()` returns where the hand is, so the thing held can be put in it; `limb()` is the forearm.

Things that will catch you out:

- Call `head_skin()` before anything laid on the face, and `shoulders()` before anything laid on the chest. Marks are laid by a ray from in front (or from a side), and only onto the skin: a warning that there is "nothing at (x, y) to stand on" means a point is off it.
- Parts added to `head` turn with it. Parts added to the bust itself do not.
- A fist reads best with the palm toward the viewer. Fingers stand a little apart so the ink line can draw between them.
- A vertex colour with alpha below 1 glows by that much: a flame, a lit lens, the glint of an eye.
- A prop between the light and the face shadows it. Turn `cast_shadow` off on that part.
- A coloured light multiplies the skin. A strongly green or cyan key turns a brown face green; keep the key pale and let `shadow_light` and the ground carry the colour.
- The body's turn carries the hands with it. For a keeper seen from the side or over a shoulder, place props in the picture's space and turn them back (see `rainforest_rail.gd` and `urban_rail.gd`).

## Taking the picture

From `godot-proto`:

```sh
printf '[display]\nwindow/size/no_focus=true\n' > override.cfg
godot --path . -s res://tools/keeper_portraits.gd -- keepers=<outpost_id> out=/tmp/portraits turns=-60,60
rm override.cfg
```

It needs a window, so not `--headless`. `out=` saves somewhere else while you work, and `turns=` saves the bust turned as well: look at it from both sides at least once, or it will only be right from the front. Leave both out, and `keepers=` too, to retake every portrait into `art/portraits/`. Then:

```sh
godot --headless --path . --import
```

and commit each portrait's `.import` file and each new script's `.uid` with it.

## Checking

Thumbnails, with ffmpeg (there is no ImageMagick on the machine):

```sh
ffmpeg -loglevel error -y -i portrait.png -filter_complex \
  "[0]split=2[a][b];[a]scale=195:244:flags=area[a1];[b]scale=100:125:flags=area[b1];color=c=0x1a1a1e:s=340x264[bg];[bg][a1]overlay=10:10[t];[t][b1]overlay=225:10" \
  -frames:v 1 thumbs.png
```

At 100 by 125 you should still be able to say which way the light falls, where the eyes are, and which keeper of the fifteen this is.

In the game, at a phone's size (delete `override.cfg` afterwards):

```sh
printf '[display]\nwindow/size/no_focus=true\nwindow/size/window_width_override=1792\nwindow/size/window_height_override=828\n' > override.cfg
godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 \
  -s res://tools/outpost_shots.gd -- "$PWD/.godot/shots" outposts=<outpost_id> shots=flow
```

On the Mac, leave out `--display-driver x11`: with it the tool saves nothing. `_02_keeper_first_line.png` shows the portrait at the talk box size and `_06_shop.png` at the shop size. Then `godot --headless --path godot-proto -s res://tools/verify_keepers.gd`. The import leaves `art/upgrades/*.ogv.uid` files and touches `icon.svg.import`; remove and restore them before landing.

## Mistakes made on the first busts

- **Faceted shading and four tones.** It read as blocky. Smooth normals and two tones are the look.
- **A nose out of a tube and balls.** Every primitive got its own outline. A feature is one skin.
- **Light from the side and behind.** The sockets and the far cheek became one dark mass and the nose vanished. Light a face from the front and above unless the brief says otherwise, and then check the nose still reads.
- **A hard overhead light under a peaked cap.** The whole face went into shadow. Lower the light until the eyes are found.
- **A saturated coloured key.** See above: green skin.
- **Hands as mittens.** Fingers curled away from the viewer are only knuckles. Show the fingers.
- **Detail that is scenery.** Things behind the keeper do not read at the small size and fight the silhouette. The ground stays plain.
