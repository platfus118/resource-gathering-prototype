## Recipes: every upgrade you can craft at a camp, in one table.
##
## THE RULE that keeps it from being a grind: every upgrade that opens new
## tower (a pick tier, a bigger canopy) needs at least ONE ore from the zone
## it opens. Each zone starts with a few veins your current pick can mine,
## so getting that one ore is a skill climb, not a farm.
## Light only costs copper (the basic ore).
##
## cost:     item id -> amount (item ids are the .tres names in res://items/)
## requires: recipe ids that must be crafted first
class_name Recipes
extends RefCounted

const LIST := [
	{"id": "parachute", "name": "Parachute",
		"desc": "Hold jump in the air to glide or brake. Refills on veins and at camps.",
		"cost": {"copper_ore": 3}, "requires": []},
	{"id": "lantern1", "name": "Lantern I", "desc": "See further in the dark.",
		"cost": {"copper_ore": 5}, "requires": []},
	{"id": "pick2", "name": "Bronze Pick (II)", "desc": "Mines tier II veins and breaks tier II gates.",
		"cost": {"copper_ore": 8, "tin_ore": 1}, "requires": []},
	{"id": "lantern2", "name": "Lantern II", "desc": "See even further.",
		"cost": {"copper_ore": 12}, "requires": ["lantern1"]},
	{"id": "canopy", "name": "Wide Canopy", "desc": "Glide for much longer.",
		"cost": {"tin_ore": 5, "iron_ore": 1}, "requires": ["parachute"]},
	{"id": "pick3", "name": "Iron Pick (III)", "desc": "Mines tier III veins and breaks tier III gates.",
		"cost": {"tin_ore": 6, "iron_ore": 1}, "requires": ["pick2"]},
	{"id": "lantern3", "name": "Lantern III", "desc": "Light up the whole shaft.",
		"cost": {"copper_ore": 18}, "requires": ["lantern2"]},
]


static func item(id: String) -> ItemData:
	return load("res://items/%s.tres" % id)


## Recipes you can see right now: not crafted yet, requirements met.
static func available() -> Array:
	var out := []
	for r in LIST:
		if GameState.recipes_done.has(r.id):
			continue
		var ok := true
		for req in r.requires:
			if not GameState.recipes_done.has(req):
				ok = false
		if ok:
			out.append(r)
	return out


static func can_afford(r: Dictionary, inv: Inventory) -> bool:
	for id in r.cost:
		if inv.count(item(id)) < r.cost[id]:
			return false
	return true


static func craft(r: Dictionary, inv: Inventory) -> bool:
	if not can_afford(r, inv):
		return false
	for id in r.cost:
		inv.remove(item(id), r.cost[id])
	GameState.recipes_done[r.id] = true
	match r.id:
		"parachute":
			GameState.has_parachute = true
		"lantern1":
			GameState.light_level = 1
		"lantern2":
			GameState.light_level = 2
		"lantern3":
			GameState.light_level = 3
		"pick2":
			GameState.pick_tier = 2
		"pick3":
			GameState.pick_tier = 3
		"canopy":
			GameState.chute_capacity = 3.8
	GameState.notify_progress()
	return true
