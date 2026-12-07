extends SceneTree


func _initialize() -> void:
	call_deferred("_test_start_screen")


func _test_start_screen() -> void:
	if ProjectSettings.get_setting("application/run/main_scene") != "res://ui/start_screen.tscn":
		push_error("The game should boot to the branded start screen.")
		quit(1)
		return
	const logo_path := "res://assets/branding/ayub_tjan_corporation_transparent.png"
	if not ResourceLoader.exists(logo_path):
		push_error("The padded transparent company logo should be bundled for the splash and app icon.")
		quit(1)
		return
	var logo_texture := load(logo_path) as Texture2D
	if logo_texture == null:
		push_error("The company logo should load as a texture.")
		quit(1)
		return
	var logo_image := logo_texture.get_image()
	if logo_image.get_width() != logo_image.get_height():
		push_error("The company logo must load as a square texture without being cropped.")
		quit(1)
		return
	if logo_image.get_pixel(0, 0).a > 0.01:
		push_error("The company logo should have a transparent background.")
		quit(1)
		return
	var inner_white_detail := logo_image.get_pixel(294, 224)
	if inner_white_detail.a > 0.01:
		push_error("The inner triangle of the company mark should stay transparent.")
		quit(1)
		return
	var white_outline := logo_image.get_pixel(290, 160)
	if white_outline.a < 0.98 or white_outline.r < 0.95 or white_outline.g < 0.95 or white_outline.b < 0.95:
		push_error("The white A-shaped inner outline must remain opaque.")
		quit(1)
		return
	var logo_art_bounds := logo_image.get_used_rect()
	if (
		logo_art_bounds.size.x < 200
		or logo_art_bounds.size.y < 200
		or logo_art_bounds.position.x < 24
		or logo_art_bounds.position.y < 24
		or logo_art_bounds.end.x > logo_image.get_width() - 24
		or logo_art_bounds.end.y > logo_image.get_height() - 24
	):
		push_error("The company logo artwork should be intact with clear padding on every edge.")
		quit(1)
		return
	const app_icon_path := "res://assets/branding/ayub_tjan_corporation_app_icon.png"
	if ProjectSettings.get_setting("application/config/icon") != app_icon_path:
		push_error("The application icon should use its white-backed brand asset, not the transparent splash logo.")
		quit(1)
		return
	var app_icon := load(app_icon_path) as Texture2D
	if app_icon == null or app_icon.get_image().get_pixel(0, 0).a < 0.98:
		push_error("The application icon should have an opaque white background.")
		quit(1)
		return

	var manager := root.get_node("GameManager")
	var fields := {
		"display_name": "  Nadia Kusuma ",
		"business_name": " Ruang Seduh Pagi ",
		"bio": "Manual brew and fresh croissants.",
		"tagline": "Kopi segar setiap pagi",
		"district_zone": "area_kampus",
		"seating_capacity": 10,
		"initial_cash": 175000,
	}
	var biodata: Dictionary = manager.call("build_biodata_payload", fields)
	if biodata.get("display_name") != "Nadia Kusuma" or biodata.get("business_name") != "Ruang Seduh Pagi":
		push_error("Cloud profile fields should be trimmed before sending to the API.")
		quit(1)
		return
	if biodata.get("category_code") != "coffee_shop" or biodata.get("initial_cash") != 175000:
		push_error("Biodata payload must include the requested game category and initial cash.")
		quit(1)
		return
	var business: Dictionary = manager.call("build_business_payload", 42, fields)
	if business.get("biodata_id") != 42 or business.get("seating_capacity") != 10 or business.get("is_open") != true:
		push_error("Business payload must link to the created biodata and retain its form values.")
		quit(1)
		return

	var start_scene := load("res://ui/start_screen.tscn") as PackedScene
	var start_screen := start_scene.instantiate()
	root.add_child(start_screen)
	var elapsed := 0.0
	while not start_screen.get_node("MainMenu").visible and elapsed < 30.0:
		await create_timer(0.1).timeout
		elapsed += 0.1
	if not start_screen.get_node("MainMenu").visible:
		push_error("The animated intro and asset loader should proceed to the main menu.")
		quit(1)
		return
	if start_screen.get_node("BrandIntro").visible or start_screen.get_node("LoadingScreen").visible:
		push_error("The splash and loading screens should dismiss after startup.")
		quit(1)
		return
	var buttons := _find_button_texts(start_screen.get_node("MainMenu"))
	for expected in ["LANJUTKAN MAIN", "SHOP", "CLOUD", "KELUAR DARI GAME"]:
		if not buttons.has(expected):
			push_error("Main menu is missing the %s action." % expected)
			quit(1)
			return
	await start_screen.call("_open_cloud")
	if not start_screen.get_node("CloudProfiles").visible:
		push_error("The Cloud action should open the backend profile selector.")
		quit(1)
		return
	if start_screen.get("_cloud_list").get_child_count() == 0:
		push_error("The Cloud screen should render the profiles returned by the backend.")
		quit(1)
		return
	start_screen.call("_close_cloud")
	start_screen.call("_open_shop")
	if not start_screen.get_node("Shop").visible:
		push_error("The Shop action should open the supplies menu.")
		quit(1)
		return
	print("Branded intro, async loading, main menu, and cloud payloads passed.")
	start_screen.queue_free()
	await process_frame
	quit()


func _find_button_texts(node: Node) -> Array[String]:
	var result: Array[String] = []
	if node is Button:
		result.append(node.text)
	for child in node.get_children():
		result.append_array(_find_button_texts(child))
	return result
