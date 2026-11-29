# Resource Gathering Prototype

First playable: a juicy 2D platformer controller, a charged chop attack,
trees that fall with physics, items you vacuum up, and a RuneScape-style
inventory with a hand slot. All art is placeholder shapes (Polygon2D), so
you can swap in sprites later without touching gameplay code.

## Run it
Open the project in Godot 4.7, press **F5** (main scene is `scenes/main.tscn`).

| Action | Keys |
|---|---|
| Move | A / D or Left / Right |
| Jump (hold for higher) | Space or C |
| Interact (furnace) | E, W or Up |
| Attack: tap, or **hold to charge** | X or J |
| Pick up (hold to vacuum several) | Z or K |
| Toggle inventory | Tab or I |
| Restart level | R |
| Enter a door (mine entrance) | Up or W (Interact) |
| Fullscreen | F11 |
| Post-FX on/off (compare) | F2 |
| Debug: plant a tree where you stand | T |

Inventory: **click** a tool to wield it, **click the hand slot** to unwield.
**Drag** to rearrange (dragging onto the hand slot wields, dragging the
hand out puts it in that slot). **Drag outside the panel** or **right click**
to drop on the ground. **Shift + click** drops a slot instantly, and holding
Shift + left mouse while sweeping across slots drops every one you pass over
(RuneScape-style). Tools can be dropped and picked up like anything else;
picking up a tool with an empty hand wields it.

Near the first tree lies the **Boomerang Axe**. Attack to throw it: a tap
throws it a short way, and charging sends it further (up to ~460px). It hits
every tree on the way out and again on the way back, and it homes back to you
wherever you run or jump. While it's flying you can't attack or swap tools.

There's an **Iron Greataxe** lying near the start. It reaches much further
and swings slower, and hits up to 5 trees in a ripple, closest first. Plant a
clump with **T** to try it.

The charge bar over your head: fills yellow, then **flashes cyan** at full.
Release during the flash = PERFECT (always crits, cyan number). Hold too long
and it turns red and power drains.

Tip: *Debug > Visible Collision Shapes* shows the hitbox (red) and the
pickup radius (blue) while playing.

### Combo grades
Every hit on a tree or ore keeps a combo alive for 2 seconds. Each tree felled
in the chain raises the combo level by 1, and so does every 8 hits (so mining
bounce chains count too). Each new level pops a grade word in the middle of
the screen. It starts plain white ("Nice"), gets wavier as the level climbs,
and turns rainbow from level 6 ("Amazing!"). Above LEGENDARY!! (10) come
CUTTHROAT (12), TIMBERLORD (14), FORESTICIDE (17, only if the combo felled
trees) and WHAT ARE YOU DOING?!?! (20). Every new tier punches in bigger,
bolder (emboldened font, thicker outline), more tilted and shakier, and the
top tiers kick the camera too. The words, sizes and effects are a table at the top of
`scripts/game/combo.gd`; the timing is in `combo_window` / `hits_per_level`.

### The furnace
It stands just left of where you spawn. It has two sides:
* **Right side, log hopper:** press Interact to throw one log in, or hold it
  to keep throwing (max 50). Each log keeps the fire burning for 8s.
* **Left side, ore funnel:** same controls for raw ore (max 50).
* **Hit the furnace** with any tool to light it, and hit it again to put it
  out. It also goes out by itself when the logs run out.
* While it's lit, every **5 ores of one type** become **1 bar** (copper, tin or
  iron). A progress bar fills above it and the bar pops out onto the ground.
* What's inside is remembered when you go to the mine and come back.
* T won't plant trees on or right next to the furnace.

### The mine
The cave mouth past the last tree (before the raised ledge) leads to the mine.
Press **Up/W** in it. Your inventory comes with you. Grab the **Bronze
Pickaxe** near the mine entrance. The mine is one tall shaft with **no
platforms**: the only way up is to keep bouncing off rocks. Fall and you go
back to the floor. The higher you get, the better the ore:
* **Copper** (bottom third) and **Tin** (middle): never deplete. The more
  damage a hit does, the more ore flies out (stone is a stacking bonus).
* **Iron** (top third): crumbles after ONE hit and grows back after about
  1.25s, so you can't pogo on the same rock. Keep moving.
The layout comes from a small generator, so ore positions are easy to change
by hand in mine.tscn (Level > Ores).

**Air bounce:** hit anything while airborne (ore OR tree) and you pogo up off
it. A charged air hit bounces much higher. After a bounce, gravity is softer
until you land, and while you're charging in the air you sink slowly (hover),
so you have time to line up the next hit. The rocks zig-zag, so steer between
them while you're in the air.
The rocks snake left and right all the way up. Ore you knock loose falls
to the floor, so vacuum it up when you come down.

Tools vs nodes: a pickaxe on a tree does 15% damage and only knocks acorns
loose, and an axe on rock does 15% damage and only gives stone.

## Where to tweak feel
Almost everything is an `@export` variable, so it shows in the Inspector.

* **Player** (`scenes/player.tscn`, root node): groups *Run*, *Air control*,
  *Jump & gravity*, *Attack: charge*, *Attack: timing*, *Attack: damage*,
  *Juice*. Good first knobs: `ground_accel / ground_decel`, `air_accel`,
  `coyote_time`, `jump_buffer_time`, `charge_time`, `perfect_window`,
  `windup_time`.
* **Air bounce** (Player): `bounce_velocity` (tap bounce),
  `bounce_charge_bonus` (extra at full charge), `bounce_gravity_multiplier`
  (floatiness after a bounce), `bounce_fall_gravity_multiplier`,
  `air_charge_max_fall_speed` (hover speed while charging),
  `air_charge_speed_multiplier`, `bounce_recovery_multiplier`.
* **Boomerang Axe** (`items/boomerang_axe.tres`, *Throwing* group): min/max
  distance, out time, return speed and acceleration.
* **Ore rocks** (`scenes/ore_node.tscn`, or any rock in `mine.tscn`):
  `damage_per_ore`, `max_ores_per_hit`, colors, which item drops,
  `depletes_on_hit` + `respawn_time` (the iron behaviour).
* **Trees:** `half_hp_log_at` (1 log when HP drops past half),
  `logs_on_fall_min/max` (3), acorn chance and amount.
* **Furnace** (`scenes/furnace.tscn` root): capacity, `seconds_per_log`,
  `ores_per_bar`, `smelt_time`, `hold_delay` / `repeat_interval` (hold to
  add), `fly_time`, `no_tree_radius`. Items say what they are with `is_fuel`
  (log) and `smelts_into` (ore -> bar) in their .tres.
* **Camera** (child of the player): `max_offset`, `decay` for screenshake.
* **Tree** (`scenes/tree.tscn`, root): `max_hp`, drop chances, logs on fall,
  `fall_impulse`, `fall_reference_damage` (the damage of a "normal" killing
  blow; more damage pushes it harder), `launch_threshold`/`launch_impulse`
  (very strong blows make it fly), `felled_hitstop`, `regrow_time`.
* **Items** (`items/*.tres`): click one to edit name, color, size,
  `stackable`, tool damage/reach. Tools also have *Tool swing feel*:
  `windup_bonus`, `recovery_bonus`, `max_targets`, `hit_stagger` (delay
  between each tree in a multi-hit) and `multi_hit_falloff`, plus *Tool
  look* (handle length, head size). Make new items with
  *FileSystem > right click > New Resource > ItemData*.
* **FX** (`scripts/fx/fx.gd`): `shake_scale` (0 = no shake), `hitstop_enabled`.

Tip: while the game runs, open the **Remote** tab in the Scene dock, select
the Player and change values live.

## How it's built (and why)
```
scenes/
  main.tscn        forest: ground, platforms, 5 trees, mine entrance
  mine.tscn        the mine: tall shaft of ore rocks (copper, tin, iron), pickaxe
  ui.tscn          inventory + HUD, shared by both levels
  door.tscn        Area2D that switches scene (target scene + spawn marker)
  ore_node.tscn    a rock that never depletes
  furnace.tscn     log hopper + ore funnel + hearth, smelts bars
  player.tscn      CharacterBody2D + Inventory node + Camera
  tree.tscn        RigidBody2D (frozen while standing)
  stump.tscn       StaticBody2D, regrows a tree after a while
  world_item.tscn  one generic item-on-the-ground, looks itself up from ItemData
items/             ItemData: log, acorn (stacks), axe, greataxe, pickaxe,
                   boomerang_axe, copper_ore, iron_ore, stone (stacks),
                   copper_bar, iron_bar
scripts/
  player/  player.gd (movement + attack state machine + pickup), charge_bar.gd
  world/   choppable_tree.gd, stump.gd
  items/   item_data.gd, world_item.gd, hit_info.gd, boomerang.gd (thrown tool)
  inventory/ inventory.gd   (pure data, no visuals)
  ui/      inventory_ui.gd, slot_ui.gd, hud.gd
  fx/      fx.gd (autoload: shake, hitstop, damage numbers), shake_camera.gd
  debug/   debug_spawner.gd (T = plant tree)
  game/    game_state.gd (autoload: inventory that survives scene changes,
           scene fade, picked-up unique items, furnace contents)
           combo.gd (autoload: combo counter + BBCode grade text)
  world/   + ore_node.gd, door.gd, furnace.gd
```

* **Data vs. visuals are separate.** `Inventory` only stores items and emits
  `changed`. The UI listens and redraws. You can rebuild the UI completely
  without risking the item data.
* **ItemData resources** describe what an item *is*; a `WorldItem` is one on
  the ground; an inventory slot is `{item, amount}`. One log.tres, many logs.
* **Hits are a package (`HitInfo`)** passed to anything with a `take_hit()`
  function. A rock or an enemy just needs its own `take_hit()`; the player
  code doesn't change. Trees check `tool_type` against `preferred_tool`
  (hands do 25% damage), which is the hook for "the right tool for the job".
* **Attack = a small state machine:** NONE > CHARGING > WINDUP > RECOVERY.
  Each phase has its own rules (move speed, facing lock, tool pose).
* **Trees use real physics to fall.** Standing trees are frozen rigid
  bodies; on death they unfreeze and get a shove at the top. Each fall is
  different and costs zero animation work.
* **Physics layers:** 1 world, 2 player, 3 items, 4 resources. The player
  doesn't collide with trees (walk in front of them), items only collide
  with the world, and the attack only looks at layer 4.
* **Changing scenes deletes every node**, including the Player. So the
  inventory's data lives in the `GameState` autoload (autoloads are never
  deleted) and each scene's Inventory node just points at it. Doors carry a
  spawn name; the new scene's Player moves to the Marker2D with that name.
* **Ores and trees share one interface** (`take_hit`, `is_hittable`), so the
  player's attack and the bounce work on both without knowing which is which.
* **Juice lives in one autoload (FX)** so every system asks for shake /
  hitstop / numbers the same way, and you tune it in one place.

## Post-processing (the "crunchy" look)

- **Lower render resolution:** Project Settings > Display > Window > Stretch > Mode is `viewport`.
  The game is drawn at the base size (1280x720) and then scaled up 3x to the 4K window,
  so every pixel becomes a chunky 3x3 block. With `canvas_items` (the old setting) Godot redrew
  everything at full 4K, which is why it looked so clean. Want it crunchier? Lower the base
  Viewport Width/Height (e.g. 960x540, 4x) but note the camera then sees less of the world.
  Want it clean again? Set the mode back to `canvas_items`.
- **Nearest-neighbor:** Rendering > Textures > Canvas Textures > Default Texture Filter = Nearest, so the
  upscale copies pixels as hard blocks instead of blending them (linear blending is what made it soft).
  Stretch > Scale Mode = `integer` keeps every game pixel the same size (2x, 3x...), because a 2.4x scale
  would make some pixels 2 wide and some 3 wide. On window sizes that aren't an exact multiple,
  `aspect = expand` shows a bit more of the world instead of adding black bars.
- **Grain, vignette, chromatic aberration:** one shader, `resources/shaders/post_fx.gdshader`,
  drawn by the `PostFX` autoload (`scenes/post_fx.tscn`). Open that scene, select **Effect**,
  and tune the values under Material > Shader Parameters. Each one has a 0 = off.
  It sits on CanvasLayer 90: above the game and UI, below the scene-fade (100) so fades stay clean black.
- **Why one full-screen shader:** it reads back the finished frame (`hint_screen_texture`)
  and adjusts it in one pass, which is cheap and means nothing in the game needs to know about it.

- **Dithering:** the same shader cuts colors down to `dither_levels` steps per channel and uses a
  4x4 Bayer pattern to blend between them, so smooth gradients (sky, mine light) get a retro cross-hatch.
- **Mine darkness:** the mine's CanvasModulate is almost black, and a PointLight2D on the Player
  (in mine.tscn only, script `scripts/fx/flicker_light.gd`) adds a small, flickering warm circle of light back.
  Tune radius / energy / flicker on Mine > Player > Light. A faint blue `ExitGlow` marks the way out.
  The CanvasModulate color controls how dark the unlit areas are.

## Font
The whole game and UI use `resources/fonts/runescape_uf.ttf`, set in
Project Settings > GUI > Theme > Custom Font. Swap the file there to change it.

## Known placeholder stuff / next ideas
* Tool swing is code-driven rotation. When you have animations, drive the
  `ToolPivot` with an AnimationPlayer instead and call `_perform_hit()` from
  a method track on the impact frame.
* No sound yet, no swing smear, no drop-through platforms.
* Regrown trees use the scene defaults, not per-instance overrides.
* Leaving a scene resets it: trees regrow, and dropped items left on the
  ground disappear. Unique pickups (greataxe, pickaxe) stay taken.
* The window opens maximized and renders at 3840x2160 with a 1280x720
  base, so everything is scaled 3x and stays crisp. Change it in Project
  Settings > Display > Window.
