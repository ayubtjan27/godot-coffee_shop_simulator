extends SceneTree


func _initialize() -> void:
	call_deferred("_test_cloud_api")


func _test_cloud_api() -> void:
	var manager := root.get_node("GameManager")
	var result: Dictionary = await manager.load_cloud_profiles()
	if not result.get("ok", false):
		push_error("Cloud profile list request failed: %s" % result.get("error", "unknown error"))
		quit(1)
		return
	var profiles: Array = result.get("profiles", [])
	var businesses: Array = result.get("businesses", [])
	if profiles.is_empty() or businesses.is_empty():
		push_error("The configured backend should return biodata and business records.")
		quit(1)
		return
	print("Cloud API read passed: %d biodata and %d businesses." % [profiles.size(), businesses.size()])
	quit()
