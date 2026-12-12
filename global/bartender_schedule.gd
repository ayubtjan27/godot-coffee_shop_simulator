extends RefCounted

const STARTS: Array[int] = [420, 900, 1260]
const DURATIONS: Array[int] = [480, 360, 480]
const LABELS: Array[String] = ["Shift 1  ·  07:00–15:00", "Shift 2  ·  15:00–21:00", "Shift 3  ·  21:00–05:00"]


static func regular_window(shift: int, now: int) -> Vector2i:
	if shift < 1 or shift > STARTS.size():
		return Vector2i.ZERO
	var start: int = now - posmod(now - STARTS[shift - 1], 1440)
	return Vector2i(start, start + DURATIONS[shift - 1])


static func first_window(shift: int, now: int) -> Vector2i:
	var regular: Vector2i = regular_window(shift, now)
	if now < regular.y:
		return regular
	return Vector2i(now, mini(now + DURATIONS[shift - 1], regular.x + 1440))


static func is_on_duty(shift: int, now: int, first: Vector2i) -> bool:
	if shift == 0:
		return false
	if now >= first.x and now < first.y:
		return true
	var regular: Vector2i = regular_window(shift, now)
	return regular.x >= first.y and now < regular.y


static func current_window(shift: int, now: int, first: Vector2i) -> Vector2i:
	if now >= first.x and now < first.y:
		return first
	var regular: Vector2i = regular_window(shift, now)
	if regular.x < first.y or now >= regular.y:
		regular += Vector2i(1440, 1440)
	return regular
