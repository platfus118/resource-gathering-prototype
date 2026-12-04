# Resource Gathering Prototype

First playable: a juicy 2D platformer controller, a charged chop attack,
trees that fall with physics, items you vacuum up, and a RuneScape-style
inventory with a hand slot. All art is placeholder shapes (Polygon2D), so
you can swap in sprites later without touching gameplay code.

## Test level + level editor (F5 starts here now)
`scenes/test_level.tscn` is the main scene: a test course for the core
mechanics, with every ability switched on from the start (no skill tree,
no darkness). Tal's mine is untouched (`scenes/mine.tscn`, F6 on it).

**Controls in the test level**

Two keyboard schemes. **WASD is the default**; switch in the tuning panel
(**P** > Controls dropdown). The choice is saved and used next time.

| Action | WASD (default) | Classic |
|---|---|---|
| Move | A / D | Left / Right (A / D work too) |
| Jump / parachute (hold in the air) | H | Space |
| Pick swing (pogo off things in the air) | G or left click | X, J or left click |
| **Secondary shot** (1s cooldown) | **K** or **X**, hold **W** to fire up | **C**, hold **Up/W** to fire up |
| Dash | Shift | Shift / L |
| Pick up (hold) | L | Z / K |
| Talk / use | E or W | E, W or Up |
| Drop through a wooden platform | S + Jump | Down + Jump |
| Controls card on/off | ? | H |
| Stats readout | ` | G |

Same in both: **P** tuning panel, **F** fullscreen, **O** post FX, **R**
restart, **N** next level, **Tab** inventory.

How it works (`scripts/game/controls.gd`): the game only ever asks about
*actions* ("is `jump` pressed?"), never keys. A scheme just swaps which keys
belong to which action while the game runs. **Classic is whatever is in
Project Settings > Input Map**, so edit keys there and Classic follows; WASD
is a small table at the top of `controls.gd`. The choice is saved in
`user://settings.cfg` (the player's app-data folder), which also works in an
exported build. The controls card text uses `{jump}`, `{attack}`... which are
filled with the current keys, so it's never out of date.

**Player feel: `tuning/default.tres`.** Every movement number (run, air,
jump, coyote, apex, glide, dash, swing, pogo, shot, flinch) lives in one
`MovementTuning` resource. The Player in the test level points at it
(Inspector > Tuning). Why a resource: it's a file, so you can duplicate it
into presets (floaty.tres, snappy.tres...) and swap them by dragging.
Press **P** while playing: sliders for every value, applied instantly.
**Save** writes them back to the .tres, **Save as** makes a new preset
in `tuning/`, **Revert** throws away unsaved changes. A Player with no
tuning file (Tal's mine) just uses its own Inspector values.

**Death:** ground spikes (painted spike tiles and the Spikes element) kill:
you fly off screen spinning and "Press R to try again" appears; R puts you
back on the spawn point. Tune it under *Death* on the Player.

**Damage = flinch.** Enemies and spike blocks call `Player.take_damage()`: you lose
almost all momentum, can't steer for `flinch_time` (0.4s), then blink
(invincible) until `flinch_invuln_time` (1s). Falling out of the level
bounds puts you back on the spawn point.

### Building a level
Start from `scenes/blank_level.tscn` (FileSystem > right click > Duplicate,
give it a name): an empty 60x34-tile room with a floor, border walls, a
spawn point, the Player, the UI and the tuning panel already set up.
1. **Size = what you paint.** `LevelBounds` draws an orange outline around
   every tile on the Walls and Platforms layers, so to make the level bigger
   you just paint further out (the label shows the size in tiles). In the game
   the camera stops at that outline, falling past it respawns you, and the
   `Background` rectangle stretches to fill it. (Untick `fit_to_tiles` on
   LevelBounds to type a fixed size instead.)
   **Tile size:** levels use `level/tileset_64.tres` (64px tiles: rock wall,
   wooden platform, bumpy back wall, plain back wall, plain solid wall). The
   older `level/tileset.tres` is the 32px set the test course uses. Swapping
   a level's tileset is just the `Tile Set` field on its Walls and Platforms
   layers; no code depends on the tile size (spikes read it from Walls).
   The last 4 tiles in the 64px set are **spikes** (up, down, left, right):
   paint them on the Walls layer like anything else. They don't block you,
   they kill you (their collision is on physics layer 8, which the Player
   checks for but doesn't stand on).
2. **Walls and floors:** select the `Walls` TileMapLayer, open the
   **TileMap** panel at the bottom, pick the grey rock tile and paint.
   **Platforms:** select the `Platforms` layer and paint the wooden tile:
   you can jump up through them and Down + Jump drops through.
   Why two layers: platforms sit on their own physics layer (7), so
   dropping through one can never drop you through a wall.
3. **Elements:** the **Elements Shelf** panel (right side, under the
   Inspector) has a button for each scene in `elements/`. **Drag** one into
   the 2D view to drop it where you let go (select `Elements` in the Scene
   tree first so it lands under it), or **click** it to drop it at the centre
   of the view, snapped to the grid. Ctrl+Z undoes. Pan the 2D view with the
   middle mouse button, Space + drag, or two fingers on a trackpad.
   **Snap selected to grid** tidies things up. Turn on the editor's own grid
   snap too (the magnet icons in the 2D toolbar; set the grid step to 32 or 16
   in the ⋮ menu next to them) so dragging snaps.
   To make a new element, save a scene into `elements/` and press Refresh.

| Element | What it does | Knobs (Inspector) |
|---|---|---|
| Spawn Point | where you start and respawn. Only one: clicking it again moves it | |
| Copper Vein | the normal pogo vein (no gating) | same as Tal's veins |
| Timed Vein | on/off on a timer. The ring shows the time left, it flickers before switching off | `on_time`, `off_time`, `time_offset` (put two veins out of step), `warn_time` |
| Spikes | a strip of spikes to put on a floor, wall or ceiling | `length_tiles`, `facing`, `spike_height` |
| Spike Block | a solid block with spikes on every side | `size_tiles`, `hurt_margin` |
| Spiked Potato | static enemy, wobbles and scoots a little around its spot. (Enemies: the pick only gives a small hop off them; the shot stuns them, and only a stunned enemy can be pogoed) | `wiggle_*`, `wander_radius`, `wander_interval`, `stun_time` |
| Fly | moves between its **PointA** and **PointB** (expand the Fly in the Scene tree, select a point and drag it; each fly in a level has its own route) | `hold_time`, `speed`, `smooth`, `start_delay` |
| Crying Girl / Schlongus | NPCs: walk up and press E to talk. Lines are typed in the Inspector, one per box; start a line with `*` for narration | `npc_name`, `lines`, `look`, `facing`, `talk_range` |
| Lever + Switch Ore | the dock places both, already connected. Shoot the lever to switch the ore on for a few seconds (it flickers before it goes); shoot again to restart it | Switch Ore: `on_time` (seconds on, 0 = plain on/off switch), `warn_time` (flicker). Lever: `targets` (add more ores), `starts_on` |

Enemies can be pogo'd with the pick (they're on the same layer as veins) and
get stunned by a pick hit or the shot, but they still hurt to touch.

**Darkness:** the mine's darkness (its CanvasModulate) now has
`scripts/level/darkness.gd`, which hides it in the editor and switches it on
only when the game runs. The test level has one too with `dark_in_game` off.

**How it's built (and why)**
* `scripts/elements/`: one script per element. Spikes, potato and fly all
  use one `HazardArea` (layer 6), so "touching this hurts" is one rule in one
  place. Elements with `@tool` draw themselves in the editor, which is why you
  see spikes and the fly route while editing.
* `TimedVein` and `SwitchOre` *extend* `OreNode`: same drops and set rules
  as Tal's veins, with a timer or a switch on top.
* The lever doesn't know what a switch ore is: it calls `trigger()` (timed things) or `toggle()` on its
  targets, so anything with a `toggle()` (a door, a platform) can be wired
  to it later.
* `addons/level_elements/` is the dock (an editor plugin). Project > Project
  Settings > Plugins turns it on or off.
* Physics layers now: 1 world, 2 player, 3 items, 4 resources (veins, trees,
  enemies), 5 shootables (levers), 6 hazards, 7 platforms.

## Boss test: "My precious eyes" (the Blind Cyclops)

Open `scenes/boss/cyclops_boss_level.tscn` and press Run Current Scene (Cmd+R on the Mac).

* **Phases:** 1 = only the small eyes, the giant hides behind the rocks.
  2 (75% HP) = he rises, his name card shows, his head starts searching
  for you, nipples become bounce pads. 3 (40%) = spike floor + main eye
  volleys. 4 (25%) = main eye stays open.
* **The boss** is one scene, `elements/cyclops_boss.tscn` (also in the Level
  Elements dock). Its origin is the middle of the arena floor. Inside it:
  `GiantClip/Giant` (Body, HeadRig = head + face + MainEye, Nipples),
  `RocksClip/Rocks`, `Eyes/Eye1..4`, `SpikeFloor` (set its `width` to the
  arena), `CeilingSpikes` and `Projectiles`. The two `...Clip` nodes are
  masks: only what's inside their rectangle is drawn (so the sunk giant
  and the falling rocks never show under the floor). Swap any polygon for
  your own Sprite2D in the same spot.
* **Moving the eyes for good:** open `elements/cyclops_boss.tscn` and drag
  them there (every level using the boss gets the change). Each eye has a
  `stem_length`. An extra `elements/cyclops_eye.tscn` dropped anywhere in
  the level joins the fight too (the eyes find the boss through a group).
* **Tuning:** every timer, HP and damage number is in
  `tuning/cyclops/cyclops_default.tres` (click it, edit in the Inspector). While
  playing from the editor, **B** opens a live panel with the same values,
  Save/Revert, presets, and jump buttons (Phase 2/3/4, Volley, Kill eye).
  `start_hp_fraction` = start the fight already in a later phase;
  untick `spike_floor_kills` to make the spikes pop you up instead of
  killing you while you test.
* **How it's split:** `cyclops_eye.gd` / `cyclops_main_eye.gd` know HOW to
  open, look, charge, attack, get hurt and die. `cyclops_boss.gd` decides
  WHEN (which eye, which phase). The eyes are layer-4 bodies like veins, so
  the player's own pogo code bounces off them unchanged.
* The boss emits `defeated` when it dies: that's the hook for the room
  transition later.

## Vertical slice: Pogo Mining (branch `vertical-slice`)
F5 now starts in the mine, which is rebuilt as a short handcrafted tower
(the forest is untouched, through the door at the bottom).

* **No charging in the mine:** attack is a single press. The swing still
  has its windup (the tool pulls back for `windup_time`, 0.16s) as
  anticipation. Every hit is a tap, so bounce height comes from
  `bounce_velocity` alone (600 in the mine instead of 480). The combo
  multiplier is what scales ore yield. It's controlled by the player's
  `charge_enabled` export, which is off on the mine's Player and still on
  in the forest. Swinging also slows you less in the mine
  (`swing_move_multiplier` 0.7 instead of 0.3).
* **Sets:** a set runs from leaving the floor until you touch it again.
  Each vein gives ore ONCE per set (spent veins go dim but still bounce you).
  Every new vein raises the ore multiplier (+0.2 each). Touching the floor
  ends the set and recharges every vein. Gliding doesn't end it.
* **Ore level = tier:** copper I, tin II, iron III. A vein or gate above your
  pick shows its roman numeral; hitting it = weak bounce, grey clunk, no ore.
* **Plop:** a drop taller than `hard_fall_height` (430px) flattens you
  (move to get up) and shatters 25-60% of the ore still lying around.
  The zone 1 routes go up to ~-700, so a miss near the top can plop you.
* **Ledges are small** (100-160px, except the camps) so you only land when
  you aim for one, since landing ends the set. Down (S / arrow) + jump on
  a one-way ledge drops through it (`drop_through_time`, 0.25s).
* **Veins are bigger** in the mine (`radius` 34 instead of 24; it scales
  the art and the hit circle) and each ore covers a longer stretch of
  the tower: 15 copper, 13 tin and 15 iron veins.
* **Parachute:** first buy at Base Camp. Hold jump while falling (or press
  it again in the air) to glide; release to dive. It catches you fast
  (`chute_brake` 6000, ~0.15s from full fall speed), slows your sideways
  speed to 70% (`glide_speed_multiplier`), and landing with it open never
  plops you. Drains while open, refills a bit per vein that yields ore,
  fully at camps. The charge left is the gauge in the top-left corner
  (`scripts/ui/chute_gauge.gd`), which turns red and blinks when low.
* **Movement tech:** Jump Reset orb (a bounce gives one air jump) and Dash
  orb (Shift / L), lying on ledges in zones 2 and 3.
* **Camps:** Base, Tin and Summit. Reaching one unlocks it. Up/W opens
  the skill tree. It starts from the camp in the middle and branches out:
  Visibility and Gear to the left, Mine to the right. Each skill is one
  node you click again for its next level (it shows e.g. 1/3). Costs show
  a small gem and the name in each ore's colour. Ore stacks, so there's
  no bag limit.
* **Skill tree** (`scripts/game/skill_tree.gd`, paid in ore at any camp):

  | Branch | Line | Levels |
  |---|---|---|
  | Visibility | Lightly Better | 3 small steps of light radius (95 > 125 > 160 > 200): 4 / 8 / 12 copper |
  | Mine | Pick | Bronze Pick (mines tin): 12 copper. Iron Pick (mines iron): 10 tin |
  | Mine | Mining | +25% base ore each, 125% to 225%: 6 copper, 12 copper, 5 tin, 9 tin, 6 iron (the tin/iron levels need the matching pick) |
  | Gear | Parachute | Parachute: 3 copper. Wide Canopy: 6 tin |

* **Ore yield:** base ore = mining% x (1 - ore level cut). The cut is
  copper 0%, tin 40%, iron 70% (`GameState.ORE_LEVEL_REDUCTION`). So 150%
  mining on iron = 1.5 x 0.3 = 0.45 base. Then the set's combo multiplier,
  and a fraction is a roll (0.45 = 45% chance of 1 ore; a miss says
  "crumbs"). Each new ore starts out hard again even after mining upgrades.

The shaft is 1440 wide. Every zone has more than one way up:

| Zone | Height | Routes | Camps / gate / tech |
|---|---|---|---|
| 1 Copper (tier I) | 0 to -700 | **Chimney** (left): vertical zigzag, 5 veins. **Traverse** (right): sideways pogo along a low row, then up the right wall, 7 veins. **Crossover** (middle): a 3-vein stack that dead-ends unless you drift left into the Chimney. | Base Camp on the floor |
| 2 Tin (tier II) | -700 to -1500 | **Left**: keep climbing the chimney (6 veins) straight into Tin Camp. **Right**: 2 steps up, then a long traverse left (5 veins) that joins the chimney. | Jump Reset on a side ledge at -1020 (right), Tin Camp at -1500 |
| 3 Iron (tier III) | -1500 to -2400 | **Column**: 7 veins. **Traverse**: 3 along the shelf, then 5 up the right wall. | Gate III next to Tin Camp, Dash on a side ledge at -1760, Summit Camp at -2400 |

The level is generated by a small script (vein/ledge lists by hand), but
it's plain nodes in `mine.tscn`, so move things in the editor freely.

## Run it
Open the project in Godot 4.7, press **F5** (main scene is `scenes/test_level.tscn`).

| Action | Keys |
|---|---|
| Move | A / D or Left / Right |
| Jump (hold for higher) | Space |
| Interact (furnace) | E, W or Up |
| Attack: tap, or **hold to charge** (no charge in the mine) | X, J or left click |
| Pick up (hold to vacuum several) | Z or K |
| Toggle inventory | Tab or I |
| Restart level | R |
| Enter a door (mine entrance) | Up or W (Interact) |
| Fullscreen | F |
| Post-FX on/off (compare) | O |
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
  It sits on CanvasLayer 2: above the game world but BELOW the UI (layer 10), combo text and tuning panel, so text stays crisp and readable.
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

### UI text: why the sizes are 16, 32, 48
This is a pixel font drawn on a **16 px grid** (each font "pixel" is 1/16 of
the size). At size 16 one font pixel = one screen pixel; at 32 it's exactly
2x2. At any other size (11, 13, 28...) some font pixels get squeezed to
nothing and others doubled, so letters look uneven and crunchy, and the game
then scales the whole 1280x720 picture up 3x, which makes that 3x more
visible. So:

* Screen text (HUD, panels, dialogue, titles) uses **16, 32 or 48** only.
* The font's Import settings have **Antialiasing: None, Hinting: None,
  Subpixel Positioning: Disabled**. Antialiasing adds grey half-pixels at
  the letter edges, which turn into blur when scaled up; a pixel font wants
  hard edges.
* Text in the **world** (damage numbers, signs) is zoomed by the camera
  (1.5x), so 32 is the crisp size there (2 x 1.5 = 3 screen pixels per font
  pixel); 16 x 1.5 = 1.5 can't be crisp.
* The combo grades keep their sizes in the table but get rounded to the
  nearest 16 when drawn.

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

## Making a Mac build

1. Once: Editor > Manage Export Templates > Download and Install (Godot needs
   these to build a game; about 1 GB).
2. Project > Export > pick **macOS** > Export Project. It writes
   `builds/Diggy Doggy.zip` (the `builds/` folder is ignored by git).
3. Send the zip. It's ad-hoc signed (not with an Apple developer account),
   so the first launch needs System Settings > Privacy & Security >
   Open Anyway.

In a build the dev keys (P tuning, Tab inventory, T debug tree) are off.
Each test level has a `dev_tools_in_build` switch to keep them. The game's
name and build number are in Project Settings > Application > Config.
