# Painting a keeper portrait

How Tally (`godot-proto/art/portraits/desert_path.png`) was painted with the `drawing` MCP tools, written so the other fourteen keepers come out as one set. `KEEPER_GUIDE.md` has the spec (size, framing, margins); `CAST.md` and each biome brief say who to paint. This file is the method.

The look: an expressionist oil portrait. A face built from flat planes of colour with visible brush marks over them, unnatural colour in the shadows, one strong light, a dark ground the head comes out of. It must read at 195 by 240 px and at 100 by 125 px.

Stages of Tally to compare your own against:

- `design/portraits/tally_1_block.png`: after step 2, the block-in.
- `design/portraits/tally_2_strokes.png`: after step 5, before the glaze and the last lights.
- `godot-proto/art/portraits/desert_path.png`: finished.

## What the tools can and cannot do

- **Oil is the only paint brush to use.** It lays 9 bristle bands at 50 to 100% cover, so one stroke lets the colour under it show through in streaks. That is the brushwork.
- **Flat polygons are the drawing.** `draw_gradient` with `shape: "polygon"` and one `color` gives a hard-edged plane. Oil strokes cannot make a clean plane edge by themselves: their ends are round.
- **There is no wet blending.** `smudge` and `blur` give soft airbrushed smears, and smudging an edge outward gives blurred spikes. `dry_brush` breaks into square dither blocks. Do not use any of the three. Soft transitions are made by laying a dab of a third colour across the edge.
- **Painting at 1280 by 1600 and reducing gains nothing.** Strokes scaled down look the same as strokes painted at size. Paint at 640 by 800, where coordinates match `design/portrait_template.png`.
- **Undo goes back 30 steps and each step of a `batch` counts as one.** Before anything you may regret, `save_canvas` to a scratch file. Never put `adjust_layer` in the middle of a long batch.
- A `batch` shows you the canvas when it ends, so a separate `view_canvas` is only needed for a zoomed crop.

## Canvas and layers

`new_canvas` 640 by 800, background `#2b2230`. Layers, bottom to top:

| Layer | Holds |
| --- | --- |
| `ground` | The background, oil strokes over flat polygons |
| `chalk` (name it for your prop) | A few loose marks from the keeper's garage, blurred 1.5, layer opacity 0.8 |
| `block` | The figure in flat polygons, then the first oil pass |
| `paint2` | The second, denser oil pass |
| `glaze` | Blend mode multiply, opacity 0.6. One flat colour over the skin |
| `features` | Eyes, brows, mouth, lines, hair, small props, last lights |
| `rim` | A thin warm or cold edge light on the far contour |

## Brush settings

All oil strokes use `hardness: 0.9`. Give the brush, size, colour and layer inline on each `stroke` call, and put many strokes of one colour in its `strokes` list.

| Use | Size | Opacity | Stroke |
| --- | --- | --- | --- |
| Ground | 40 to 60 | 0.85 to 1 | Two points, pressure 0.7 to 1, 60 to 80 px long |
| Scarf, clothes, shoulders: big planes | 26 to 46 | 0.9 | Three points, `smooth: true`, pressure 0.3, 1, 0.4 |
| Clothes, second pass | 10 to 20 | 1 | Two points, pressure 0.6 to 1 |
| Face planes | 12 to 24 | 0.9 to 1 | Two points, pressure 0.5 to 1, 25 to 50 px long |
| Face accents (the foreign colours) | 7 to 12 | 1 | The same, shorter |
| Lights and lines | 3 to 9 | 1 | Two points, or three with `smooth` |
| Eyelid line, mouth line | `pen` 4 to 5 | 1 | Three or four points, `smooth` |
| Eyebrow | `ink` 8 to 10 | 1 | Three or four points, `smooth` |

A two-point stroke with rising pressure is a wedge-shaped dab, like the mark of a flat brush. It is the basic mark. A three-point stroke without `smooth` bends into a chevron; with `smooth` and low pressure at both ends it is a leaf, which is right for a fold or a wrinkle and wrong for filling an area.

## Choosing colour

Take the keeper's "Light and palette" cell in `CAST.md` and settle four things before painting:

1. **The accent.** One saturated colour, given to one object (Tally's scarf). Nothing else in the picture is as saturated. It is also the keeper's `accent` in their JSON file.
2. **The light.** One direction and one temperature. Lit skin is the skin's own colour pushed toward the light's colour.
3. **The shadow.** One hue family that is not a darker skin colour: teal for Tally, and violet, green, blue or red for others, from their palette. Dark and saturated.
4. **The ground.** Darker than everything but the deepest shadow accents.

Then three foreign colours, used only as small dabs on the skin: one in the half-tones (Tally: olive green), one along the edge where light meets shadow (crimson), one in the deepest darks (violet).

Tally's colours, as a worked example:

| | Colours |
| --- | --- |
| Accent, scarf | `#f58a2c` base, `#ffb04a` light, `#d05a20` fold, `#8c2f2c` and `#6a2440` shadow |
| Lit skin (before the glaze) | `#a85a30` base, `#cf7e3c` and `#e8a458` light planes, `#f6c878` lights, `#84402e` and `#74342e` half-tone |
| Shadow skin | `#1f5458` base, `#2c7270` and `#3a8a80` lighter, `#143846` and `#10303c` darker |
| Foreign dabs | `#5f7a3a` green, `#a8344a` crimson, `#4a2850` and `#3a2a60` violet |
| Glaze | `#c08a8a`, multiply, 0.6 |
| Clothes | lit `#a8a498`, `#c8c3b0`; shadow `#4c5a68`, `#2c3444` |
| Ground | left `#2a1d30`, `#33233a`, `#3f2944`; right `#465659`, `#6a6a58`; then darkened (step 1) |
| Rim | `#f0a050` |

## The order of work

About 12 painting batches. Look at the result of each before the next.

**1. Ground.** Fill `ground` with four to six large polygons: the dark family behind the lit side of the head, a slightly lighter and greyer family behind the shadow side. Then cover every part that will show with two-point oil strokes, size 40 to 60, in colours within a small step of the polygon under them, in two crossing directions, close enough to overlap. Add the garage prop on its own layer (Tally: chalk tally marks, oil size 12, `#ddd5c0`, then `adjust_layer` blur 1.5). Then darken the ground as one separate call: `adjust_layer` on `ground` with contrast and brightness until the darkest parts are nearly black and the strokes are only just visible. Tally's ground went through contrast -35, brightness -8 and then contrast +30, brightness -6; judge yours by eye against hers.

**2. Block-in.** On `block`, about 25 polygons, largest first:

- shoulders and clothes, each in a lit colour and a shadow colour;
- neck;
- headgear or hair;
- the whole face in the lit base colour;
- **the shadow side of the face as one polygon**, from the hairline to the chin, in the shadow base colour;
- then eight to ten planes on the lit side: forehead, eye socket, cheekbone, cheek hollow, jaw, side of the nose, bridge of the nose, under the nose, mouth line, lower lip, chin, ear.

For a three-quarter head facing right, Tally's landmarks: head mass x 160 to 440, top y 105; brows y 285; eyes y 320 at x 307 (near) and x 407 (far); nose tip (400, 388); mouth y 438, x 320 to 400; chin (360, 524); jaw angle (238, 450); ear x 207 to 242, y 300 to 398. Mirror x about 320 for a head facing left. Remember which eye is which: on a head turned to the right, the keeper's left eye is the far one.

Stop and look. It should read as a low-poly head with the light already clear. If the light and shadow shapes do not read here, no brushwork will fix it. Save this stage.

**3. First oil pass.** Still on `block`. Big smooth strokes along the form on the headgear and clothes, three or four colours each (base, light, fold, shadow). On the face, one or two strokes per plane in a colour a step lighter or darker than the plane, and the first foreign dabs. Leave the polygon edges showing.

**4. Features.** On `features`. Each eye: a small smooth polygon for the white (never white: `#b48c70` in light, `#3f8684` in shadow), an ellipse for the iris, then **a lid polygon in skin colour that covers the top third of the iris**, a `pen` lid line under it, one light stroke on the lid above, one light stroke for the lower lid, one violet stroke for the bag, and a catchlight of radius 2. Brows with `ink`, then three or four short lighter dabs over them. Nostril, nose wing, one light on the tip. Mouth: a `pen` line, a darker upper lip, a lit lower lip, a shadow under it. Then the lines of the face: fold from nose to mouth, crow's feet, one forehead line, the marks of age the brief gives.

**5. Second oil pass.** On `paint2`, under `features`. Two-point dabs, 30 to 40 on the face and as many on the clothes, so that no flat polygon is left untouched. Put dabs across the edge between light and shadow in the crimson and the violet so it stops being a ruled line. Put the lighter shadow colour on the planes of the shadow side that face up (brow, cheekbone) and the darker in the socket and under the cheekbone. Save this stage.

**6. Glaze.** Add `glaze` above `paint2`: multiply, opacity 0.6, one polygon of a dull pink (`#c08a8a`) over the lit skin only. It deepens the skin and pulls its saturation under the accent's. Tally's face competed with her scarf until this step. For pale skin use a lighter, greyer glaze or leave it out; the test is that the accent object is the strongest colour.

**7. Last lights.** On `features`: five to eight small strokes of the lightest skin colour on forehead, cheekbone, bridge of the nose, lower lip and chin, and two or three dabs of dulled lit skin on the shadow side's brow and cheekbone, so the head is round and not a two-colour mask.

**8. Rim.** On `rim`: three or four broken strokes, size 4 to 5, along the far contour of the head, in the colour of a second light from the keeper's palette (Tally: the warm door; Sema: red; Kessel: her one orange stroke).

**9. Trim the silhouette.** Use `erase` with `strokes` on `block` and `paint2` to cut a corner off the outline where it is too regular. Do not paint ground colour over the figure to do this: it stops matching as soon as the ground changes.

**10. Check, export, look at it in the game** (below). Fix and repeat.

## Background and light, in short

- The lit side of the head sits against the darkest ground. The shadow side sits against ground a little lighter than itself, so both edges of the head are found.
- Ground strokes must overlap and stay close in value. A stroke that stands apart from its neighbours stops being paint and becomes a thing: a cone, a leaf, a sausage.
- Props from the garage go in the upper corners, few and loose, out of focus.
- The far shoulder may be lost into the ground with two or three strokes of ground colour at opacity 0.6. The near shoulder keeps a hard, lit edge.

## Checking

Thumbnails, with ffmpeg (there is no ImageMagick on the machine):

```sh
ffmpeg -loglevel error -y -i portrait.png -filter_complex \
  "[0]split=2[a][b];[a]scale=195:244:flags=area[a1];[b]scale=100:125:flags=area[b1];color=c=0x1a1a1e:s=340x264[bg];[bg][a1]overlay=10:10[t];[t][b1]overlay=225:10" \
  -frames:v 1 thumbs.png
```

At 100 by 125 you should still be able to say: which way the light falls, what the accent object is, where the eyes are, and which keeper of the fifteen this is (the "Told apart in a thumbnail" table in `CAST.md`). Nothing that matters below y = 768 or within 32 px of a side; Tally's number patch had to move up.

Export: `save_canvas` writes RGBA, so convert, then import:

```sh
ffmpeg -loglevel error -y -i saved.png -pix_fmt rgb24 godot-proto/art/portraits/<outpost_id>.png
godot --headless --path godot-proto --import
```

In the game, at a phone's size (run from `godot-proto`, and delete `override.cfg` afterwards):

```sh
printf '[display]\nwindow/size/no_focus=true\nwindow/size/window_width_override=1792\nwindow/size/window_height_override=828\n' > override.cfg
godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 \
  -s res://tools/outpost_shots.gd -- "$PWD/.godot/shots" outposts=<outpost_id> shots=flow
```

`_02_keeper_first_line.png` shows the portrait at the talk box size and `_06_shop.png` at the shop size. Then `godot --headless --path godot-proto -s res://tools/verify_keepers.gd`. The import leaves `art/upgrades/*.ogv.uid` files and touches `icon.svg.import`; remove and restore them before landing. Commit the portrait's `.import` file with it.

## Mistakes made on Tally

- **A blurred ground.** Blurring the whole ground to put it out of focus removed the brushwork. Blur only the prop layer.
- **Ground strokes as chevrons, then leaves, then cones.** See above: two-point strokes, overlapping, close in value.
- **Painting pale strokes on the finished dark ground.** Any colour reads as pale on near-black. After the ground is darkened, add only colours within a few steps of black, or redo the darkening.
- **Eyes wide open with a full round iris.** It read as a cartoon. The lid over the top third of the iris fixed it.
- **A face as saturated as the accent.** Fixed by the glaze.
- **Patching the outline with ground colour.** The patches showed as dark bars when the ground was adjusted. Erase instead.
- **Thin, feathery clothes.** One pass of leaf strokes leaves the block-in looking like tinted glass. The second pass of short dabs is what makes it paint.
- **Hair as three parallel bars.** Cropped hair is a flat patch with an uneven edge and a few short slanted dabs.

A portrait takes about 30 tool calls this way: 12 or so painting batches, 6 to 8 looks at crops and thumbnails, the export and import, two runs of the screenshot tool, and the check.
