extends RefCounted

const MODELS := {
	"water_bottle": "res://avatar/assets/water_bottle.glb",
	"flashlight": "res://avatar/assets/flashlight.glb",
	"notebook": "res://avatar/assets/notebook.glb",
}
const NAMES := {"water_bottle": "Botol minum", "flashlight": "Senter", "notebook": "Buku catatan"}
const MAX_ITEMS := 32
const MAX_DROPS := 64
const START_DROPS := {
	"hub_bottle": {"type": "water_bottle", "zone": "starter_hub", "position": [1.35, 0.15, -1.2]},
	"hub_flashlight": {"type": "flashlight", "zone": "starter_hub", "position": [1.75, 0.11, -1.2]},
	"hub_notebook": {"type": "notebook", "zone": "starter_hub", "position": [2.05, 0.08, -1.2]},
	"cafe_bottle": {"type": "water_bottle", "zone": "coffee_shop_district", "position": [0.85, 0.15, 4.5]},
}


static func initial() -> Dictionary:
	return {"inventory": {}, "held": "", "drops": START_DROPS.duplicate(true)}


static func valid(data: Variant) -> bool:
	if not data is Dictionary or not data.get("inventory") is Dictionary or not data.get("drops") is Dictionary:
		return false
	var inventory: Dictionary = data["inventory"]
	var held: Variant = data.get("held")
	var drops: Dictionary = data["drops"]
	if not held is String or (held != "" and not NAMES.has(held)) or drops.size() > MAX_DROPS:
		return false
	var item_count: int = 0
	for kind: Variant in inventory:
		var qty: Variant = inventory[kind]
		if not NAMES.has(kind) or not (qty is int or qty is float) or qty != int(qty) or int(qty) <= 0 or int(qty) > MAX_ITEMS:
			return false
		item_count += int(qty)
	if item_count > MAX_ITEMS:
		return false
	for id: Variant in drops:
		var item: Variant = drops[id]
		if not id is String or id.length() > 40 or not item is Dictionary or not NAMES.has(item.get("type")):
			return false
		if item.get("zone") not in ["starter_hub", "city_district", "coffee_shop_district"]:
			return false
		var coordinates: Variant = item.get("position")
		if not coordinates is Array or coordinates.size() != 3:
			return false
		for value: Variant in coordinates:
			if not (value is int or value is float) or not is_finite(float(value)) or absf(float(value)) > 620.0:
				return false
	return true


static func instantiate_item(kind: String) -> Node3D:
	var asset: PackedScene = load(MODELS[kind]) as PackedScene
	return asset.instantiate() as Node3D


static func can_use(kind: String) -> bool:
	return kind in ["water_bottle", "flashlight"]
