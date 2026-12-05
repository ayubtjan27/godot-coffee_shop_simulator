extends SceneTree


func _initialize() -> void:
	call_deferred("_test_hud_layout")


func _test_hud_layout() -> void:
	if int(ProjectSettings.get_setting("display/window/handheld/orientation", -1)) != 0:
		push_error("Android orientation is not set to landscape.")
		quit(1)
		return

	var manager := root.get_node_or_null("GameManager")
	if manager == null:
		manager = (load("res://scripts/game_manager.gd") as GDScript).new()
		manager.name = "GameManager"
		root.add_child(manager)

	var hud_scene := load("res://ui/hud.tscn") as PackedScene
	var hud := hud_scene.instantiate()
	root.add_child(hud)
	await process_frame
	var player := CharacterBody3D.new()
	root.add_child(player)
	hud.call("set_barista", player)
	await process_frame
	root.size = Vector2i(800, 360)
	await process_frame
	hud.call("_layout_ui")
	var joystick := hud.get_node("SafeArea/MovementJoystick") as Control
	var station_panel: PanelContainer = hud.get("_station_panel")
	if joystick == null or station_panel == null:
		push_error("Responsive HUD controls did not initialize.")
		quit(1)
		return
	if absf(joystick.size.x - joystick.size.y) > 1.0:
		push_error("Movement joystick is not square at the test resolution.")
		quit(1)
		return
	var expected_station_top := 0.55 if root.get_visible_rect().size.y < 440.0 else 0.63
	if not is_equal_approx(station_panel.anchor_top, expected_station_top):
		push_error("Station panel did not match the current viewport layout.")
		quit(1)
		return

	manager.set("stage", "accepted")
	manager.set("current_order", {"steps": []})
	var station_positions: Dictionary = manager.get_script().get_script_constant_map()["STATION_POSITIONS"]
	player.global_position = station_positions["cashier"]
	hud.call("_update_action_state")
	var primary_button: Button = hud.get("_primary_button")
	if not primary_button.disabled:
		push_error("Station action should require being near the espresso machine.")
		quit(1)
		return
	player.global_position = station_positions["espresso"]
	hud.call("_update_action_state")
	if primary_button.disabled:
		push_error("Station action should be enabled at the espresso machine.")
		quit(1)
		return
	manager.set("stage", "brewing")
	manager.set("current_order", {"steps": [{"kind": "milk"}, {"kind": "syrup"}]})
	manager.set("current_step", 0)
	if hud.call("_required_station") != "milk":
		push_error("Milk step should route the player to the milk steamer.")
		quit(1)
		return
	manager.set("current_step", 1)
	if hud.call("_required_station") != "syrup":
		push_error("Syrup step should route the player to the syrup station.")
		quit(1)
		return

	hud.call("_toggle_map")
	var map_panel: PanelContainer = hud.get("_map_panel")
	if not is_equal_approx(map_panel.anchor_left, 0.74):
		push_error("Expanded interior map did not open.")
		quit(1)
		return
	if map_panel.anchor_bottom >= station_panel.anchor_top:
		push_error("Expanded interior map overlaps the station interaction panel.")
		quit(1)
		return
		quit(1)
	hud.call("_toggle_queue")
	if (hud.get("_queue_list") as Control).visible:
		push_error("The task queue should collapse when its toggle is pressed.")
		quit(1)
		return
	var expanded_station_top := station_panel.anchor_top
	hud.call("_toggle_utility")
	if (hud.get("_station_body") as Control).visible or station_panel.anchor_top <= expanded_station_top:
		push_error(
			"The bottom station menu should collapse (body_visible=%s, expanded_top=%s, collapsed_top=%s)." % [
				str((hud.get("_station_body") as Control).visible),
				str(expanded_station_top),
				str(station_panel.anchor_top),
			]
		)
		quit(1)
		return
	hud.call("_toggle_phone")
	if not (hud.get("_phone_panel") as Control).visible:
		push_error("The phone menu should open from its HUD button.")
		quit(1)
		return
	print("Landscape orientation, responsive HUD, station interaction, and map passed.")
	quit()
