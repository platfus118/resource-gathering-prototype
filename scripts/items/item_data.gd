## ItemData: the "definition" of an item type (Log, Acorn, Axe...).
##
## WHY a Resource?
## A Resource is a data file (.tres) you can create and edit in the Inspector,
## without touching code. Every log in the world points at the SAME log.tres,
## so if you change its color or stack rules there, every log updates.
## This separates "what an item IS" (this file) from "one item lying on the
## ground" (world_item.gd) and "one item in a slot" (inventory.gd).
##
## To make a new item: in the FileSystem dock, right click > New Resource >
## ItemData, fill in the fields, save it in res://items/.
class_name ItemData
extends Resource

@export var id: StringName = &"item"
@export var display_name: String = "Item"
@export_multiline var description: String = ""

@export_group("Stacking")
## Stackable items share one inventory slot (like coins / seeds in RuneScape).
## Non-stackable items (logs, tools) take one slot EACH.
@export var stackable: bool = false
@export var max_stack: int = 999

@export_group("Furnace")
## Can be thrown into the furnace's log hopper as fuel.
@export var is_fuel: bool = false
## If set, this is a raw ore: the furnace turns `ores_per_bar` of it into
## one of this item.
@export var smelts_into: ItemData

@export_group("Look (placeholder art)")
## Until we have real art, items are drawn as colored rectangles.
@export var color: Color = Color.WHITE
@export var world_size: Vector2 = Vector2(16, 16)
## Optional: drop a texture here later and the UI/world will use it instead.
@export var icon: Texture2D

@export_group("Tool")
## Can this go in the hand slot?
@export var is_tool: bool = false
## What kind of tool it is. Resources compare this against what they want
## (a tree wants an "axe"). Leave empty for non-tools.
@export var tool_type: StringName = &""
## Base damage when swung. Charging and crits multiply this.
@export var tool_damage: float = 1.0
## How far in front of the player this tool reaches (pixels).
@export var tool_reach: float = 46.0
## Height of the hit box (pixels). Big weapons sweep a taller area.
@export var tool_hit_height: float = 48.0

@export_group("Tool swing feel")
## Extra seconds added to the player's windup pause (heavier = slower).
@export var windup_bonus: float = 0.0
## Extra seconds added to recovery after the hit.
@export var recovery_bonus: float = 0.0
## How many things one swing can hit. 1 = only the closest.
@export var max_targets: int = 1
## Seconds between each target being hit in a multi-hit swing.
## This is the Maple Story "ripple": closest first, then the next...
@export var hit_stagger: float = 0.0
## Each extra target in the ripple takes this fraction of the previous damage
## (1.0 = full damage on every target).
@export_range(0.0, 1.0) var multi_hit_falloff: float = 1.0

@export_group("Throwing")
## Thrown instead of swung (boomerang). It flies out, comes back to you,
## and hits things both ways.
@export var is_throwable: bool = false
## Distance of a tap throw, and of a fully charged throw (pixels).
@export var throw_min_distance: float = 140.0
@export var throw_max_distance: float = 460.0
## Seconds to reach the far point (tap / full charge).
@export var throw_out_time_min: float = 0.22
@export var throw_out_time_max: float = 0.45
## Return: max speed and how quickly it gets there.
@export var return_speed: float = 900.0
@export var return_accel: float = 2600.0

@export_group("Tool look (placeholder)")
enum HeadShape { AXE, PICK, DOUBLE }
@export var head_shape: HeadShape = HeadShape.AXE
@export var handle_length: float = 30.0
@export var head_size: Vector2 = Vector2(12, 14)
@export var handle_color: Color = Color(0.4, 0.27, 0.16)
