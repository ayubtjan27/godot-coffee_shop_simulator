extends RefCounted
class_name Pos2026System

const LIBRARY_VERSION := "pos_sdk_2026_v1"
const PAYMENT_METHODS := [
	"QRIS 2026 Instant",
	"NFC Tap-to-Pay",
	"Kartu Debit Contactless",
	"Tunai Kasir",
]

var _sequence := 1
var _transactions: Dictionary = {}
var _pickup_board: Array[Dictionary] = []
var recent_receipts: Array[Dictionary] = []


func create_transaction(
	order: Dictionary,
	business_name: String,
	cashier_name: String,
	world_minutes: int
) -> Dictionary:
	var code := str(order.get("order_code", ""))
	if code.is_empty():
		code = "POS26-%04d" % _sequence
		_sequence += 1
	else:
		_sequence += 1

	var price := int(order.get("price", 25000))
	var method: String = str(order.get("payment_method", PAYMENT_METHODS[(_sequence + price) % PAYMENT_METHODS.size()]))
	var service_raw := str(order.get("serving", "dine_in"))
	var service_mode := "dine_in" if service_raw == "dine_in" else "take_away"
	var timestamp := _format_clock(world_minutes)

	var tx := {
		"order_code": code,
		"business_name": business_name,
		"cashier_name": cashier_name,
		"customer_name": str(order.get("customer_name", "Pelanggan")),
		"drink": str(order.get("drink", "Kopi")),
		"recipe_code": str(order.get("recipe_code", "GULA_AREN")),
		"service_mode": service_mode,
		"serving": service_raw,
		"notes": str(order.get("notes", "")),
		"subtotal": price,
		"total_amount": price,
		"payment_method": method,
		"payment_status": "AUTHORIZED_HOLD",
		"order_status": "accepted",
		"batch_group_key": "",
		"pickup_slot": -1,
		"customer_called": false,
		"created_clock": timestamp,
		"settled_clock": "",
		"rating_stars": 0,
	}
	_transactions[code] = tx
	return tx


func mark_brewing(order_code: String, batch_group_key: String = "") -> void:
	if not _transactions.has(order_code):
		return
	var tx: Dictionary = _transactions[order_code]
	tx["order_status"] = "brewing"
	tx["payment_status"] = "BREWING_IN_PROGRESS"
	tx["batch_group_key"] = batch_group_key


func sync_to_pickup(order_code: String, pickup_slot: int) -> Dictionary:
	if not _transactions.has(order_code):
		return {}
	var tx: Dictionary = _transactions[order_code]
	tx["order_status"] = "ready_at_pickup"
	tx["payment_status"] = "READY_AT_PICKUP"
	tx["pickup_slot"] = pickup_slot
	tx["customer_called"] = true
	var entry := {
		"order_code": order_code,
		"customer_name": tx["customer_name"],
		"drink": tx["drink"],
		"service_mode": tx["service_mode"],
		"pickup_slot": pickup_slot,
		"payment_method": tx["payment_method"],
		"payment_status": tx["payment_status"],
	}
	_pickup_board.append(entry)
	return entry


func settle_transaction(order_code: String, world_minutes: int, stars: int = 3) -> Dictionary:
	for idx in range(_pickup_board.size() - 1, -1, -1):
		if str(_pickup_board[idx].get("order_code", "")) == order_code:
			_pickup_board.remove_at(idx)
	if not _transactions.has(order_code):
		return {}
	var tx: Dictionary = _transactions[order_code]
	tx["order_status"] = "picked_up"
	tx["payment_status"] = "SETTLED_PAID"
	tx["settled_clock"] = _format_clock(world_minutes)
	tx["rating_stars"] = stars
	recent_receipts.push_front(tx.duplicate(true))
	if recent_receipts.size() > 15:
		recent_receipts.resize(15)
	return tx


func expire_transaction(order_code: String) -> void:
	if not _transactions.has(order_code):
		return
	var tx: Dictionary = _transactions[order_code]
	tx["order_status"] = "expired"
	tx["payment_status"] = "VOID_EXPIRED"


func get_transaction(order_code: String) -> Dictionary:
	return _transactions.get(order_code, {})


func get_pickup_board() -> Array[Dictionary]:
	return _pickup_board


func format_receipt(tx: Dictionary) -> String:
	if tx.is_empty():
		return "POS 2026 (%s)\nBelum ada transaksi dipilih." % LIBRARY_VERSION
	var mode_label := "DINE-IN (Gelas Kafe)" if str(tx.get("service_mode", "dine_in")) == "dine_in" else "TAKE-AWAY (Cup Tutup)"
	var lines := PackedStringArray([
		"=== %s ===" % str(tx.get("business_name", "COFFEE SHOP")).to_upper(),
		"POS 2026 • %s" % LIBRARY_VERSION,
		"No. Struk : %s  (%s)" % [tx.get("order_code", "-"), tx.get("created_clock", "09:00")],
		"Kasir     : %s" % tx.get("cashier_name", "Barista"),
		"Pelanggan : %s" % tx.get("customer_name", "Pelanggan"),
		"Layanan   : %s" % mode_label,
		"--------------------------------",
		"1x %s" % tx.get("drink", "Kopi"),
		"   %s" % tx.get("notes", ""),
		"--------------------------------",
		"TOTAL     : Rp %s" % _format_money(int(tx.get("total_amount", 0))),
		"Metode    : %s" % tx.get("payment_method", "QRIS 2026 Instant"),
		"Status    : %s" % tx.get("payment_status", "AUTHORIZED_HOLD"),
	])
	if int(tx.get("pickup_slot", -1)) >= 0:
		lines.append("Meja Pick-Up : Slot #%d (Dipanggil)" % (int(tx.get("pickup_slot", 0)) + 1))
	return "\n".join(lines)


func _format_clock(world_minutes: int) -> String:
	var h := int(world_minutes / 60) % 24
	var m := world_minutes % 60
	return "%02d:%02d" % [h, m]


func _format_money(amount: int) -> String:
	var digits := str(maxi(0, amount))
	var out := ""
	for i in range(digits.length()):
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += "."
		out += digits[i]
	return out
