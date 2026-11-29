## SkillTree: every upgrade you can buy at a camp, as branches of levelled lines.
##
##   Visibility  - Lightly Better: 3 levels, each lights a little more.
##   Mine        - Pick:     the next pick mines the next ore level.
##               - Mining:   +25% base ore per level. But each ore level
##                           cuts base ore (GameState.ORE_LEVEL_REDUCTION),
##                           so a new ore starts hard again.
##   Gear        - Parachute: parachute, then a wider canopy.
##
## A "line" is one skill with levels you buy in order. GameState.skill_levels
## holds how many levels of each line you own. Buying applies the effect in
## _apply(), which sets the plain GameState values the game reads.
##
## cost: item id -> amount (item ids are the .tres names in res://items/)
## needs: {line id: level} that must be owned before this level is buyable.
class_name SkillTree
extends RefCounted

const BRANCHES := [
	{"name": "Visibility", "lines": [
		{"id": "lantern", "name": "Lightly Better", "levels": [
			{"desc": "Your light reaches a bit further.", "cost": {"copper_ore": 4}},
			{"desc": "Your light reaches a bit further.", "cost": {"copper_ore": 8}},
			{"desc": "Your light reaches a bit further.", "cost": {"copper_ore": 12}},
		]},
	]},
	{"name": "Mine", "lines": [
		{"id": "pick", "name": "Pick", "levels": [
			{"desc": "Bronze Pick: mines tin, breaks tier II gates.", "cost": {"copper_ore": 12}},
			{"desc": "Iron Pick: mines iron, breaks tier III gates.", "cost": {"tin_ore": 10}},
		]},
		{"id": "mining", "name": "Mining", "levels": [
			{"desc": "Base ore 125%.", "cost": {"copper_ore": 6}},
			{"desc": "Base ore 150%.", "cost": {"copper_ore": 12}},
			{"desc": "Base ore 175%.", "cost": {"tin_ore": 5}, "needs": {"pick": 1}},
			{"desc": "Base ore 200%.", "cost": {"tin_ore": 9}, "needs": {"pick": 1}},
			{"desc": "Base ore 225%.", "cost": {"iron_ore": 6}, "needs": {"pick": 2}},
		]},
	]},
	{"name": "Gear", "lines": [
		{"id": "chute", "name": "Parachute", "levels": [
			{"desc": "Hold jump in the air to glide or brake.", "cost": {"copper_ore": 3}},
			{"desc": "Wide Canopy: glide much longer.", "cost": {"tin_ore": 6}, "needs": {"pick": 1}},
		]},
	]},
]

const LINE_NAMES := {"lantern": "Lightly Better", "pick": "Pick", "mining": "Mining", "chute": "Parachute"}


static func item(id: String) -> ItemData:
	return load("res://items/%s.tres" % id)


static func level(line_id: String) -> int:
	return GameState.skill_levels.get(line_id, 0)


## The next level of this line you could buy, or {} when it's maxed.
static func next_level(line: Dictionary) -> Dictionary:
	var l := level(line.id)
	return line.levels[l] if l < line.levels.size() else {}


## Text of what's missing before this level can be bought ("" = nothing).
static func missing_needs(lvl: Dictionary) -> String:
	var parts := []
	var needs: Dictionary = lvl.get("needs", {})
	for id in needs:
		if level(id) < needs[id]:
			parts.append("%s %d" % [LINE_NAMES.get(id, id), needs[id]])
	return ", ".join(parts)


static func can_afford(lvl: Dictionary, inv: Inventory) -> bool:
	for id in lvl.cost:
		if inv.count(item(id)) < lvl.cost[id]:
			return false
	return true


## Levels owned / total in a branch, e.g. Visibility 1/3.
static func branch_progress(branch: Dictionary) -> Vector2i:
	var have := 0
	var total := 0
	for line in branch.lines:
		have += level(line.id)
		total += line.levels.size()
	return Vector2i(have, total)


static func buy(line: Dictionary, inv: Inventory) -> bool:
	var lvl := next_level(line)
	if lvl.is_empty() or missing_needs(lvl) != "" or not can_afford(lvl, inv):
		return false
	for id in lvl.cost:
		inv.remove(item(id), lvl.cost[id])
	GameState.skill_levels[line.id] = level(line.id) + 1
	_apply()
	GameState.notify_progress()
	return true


## Turns owned levels into the values the game reads.
static func _apply() -> void:
	GameState.light_level = level("lantern")
	GameState.pick_tier = 1 + level("pick")
	GameState.mining_level = level("mining")
	GameState.has_parachute = level("chute") >= 1
	GameState.chute_capacity = 3.8 if level("chute") >= 2 else 2.2
