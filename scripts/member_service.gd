extends Node

signal notices_changed
signal changed
signal refresh_profile
signal cup_notification(id: String, opened: bool)
signal invitation(id: String, sender: String)
const Connection = preload("res://scripts/online_connection.gd")
const Style = preload("res://scripts/member_style.gd")
var catalog_images := preload("res://scripts/remote_ui/catalog_images.gd").new()
var api := Connection.new()
var billing := Connection.new()
var devices := Connection.new()
var notices := Connection.new()
const FRIENDS_TTL_MS := 30000
const NOTICES_TTL_MS := 300000
var _friends_until := 0
var _notices_until := 0
var notice_values := {}
var notice_status := ""
var notice_item := ""
var registered_token := ""
var pending_token := ""
var notice_pending := true
var background := false
var waiting_for_token := false
var retry_device := 0
var device_delay := 30000
var next_page := ""
var _appending := false
var plugin: Object
var prices := {}
var _prices_pending := false
var friends := []
var found := ""
var search := ""
var status := ""
var action := ""
var selected := ""
var orders := {}
var verifying := ""
var account_uid := ""
var is_checking_out := false
var exchange_ids := {}
var exchange_item := ""

func _ready() -> void:
	GuestIdentity.notice_available.connect(func(): notice_pending = true)
	add_child(catalog_images)
	Style.catalog = catalog_images
	add_child(api)
	add_child(billing)
	add_child(notices)
	notices.economy_received.connect(_notice_result)
	notices.economy_failed.connect(_notice_error)
	add_child(devices)
	devices.economy_received.connect(func(_data: Dictionary):
		notice_pending = true
		registered_token = pending_token
		device_delay = 30000
		retry_device = 0)
	devices.economy_failed.connect(func(_error_key: String): _retry_device())
	api.economy_received.connect(_response)
	api.economy_failed.connect(_error)
	billing.economy_received.connect(_billing_response)
	billing.economy_failed.connect(_billing_failed)
	if Engine.has_singleton("PaqonShop"):
		plugin = Engine.get_singleton("PaqonShop")
		plugin.shop_price.connect(_price, CONNECT_DEFERRED)
		plugin.shop_purchase.connect(_order, CONNECT_DEFERRED)
		plugin.shop_state.connect(_state, CONNECT_DEFERRED)
	reset()

func reset() -> void:
	api.stop()
	billing.stop()
	devices.stop()
	notices.stop()
	_friends_until = 0
	_notices_until = 0
	notice_values.clear()
	notice_status = ""
	notice_item = ""
	registered_token = ""
	waiting_for_token = false
	retry_device = 0
	device_delay = 30000
	next_page = ""
	orders.clear()
	exchange_ids.clear()
	friends.clear()
	prices.clear()
	search = ""
	found = ""
	status = ""
	selected = ""
	verifying = ""
	is_checking_out = false
	notice_pending = true
	account_uid = GuestIdentity.uid
	Style.update({})
	restore()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		background = true
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		background = false
		notice_pending = true
		if plugin and GuestIdentity.provider == "google":
			plugin.resumeShop()

func ensure_prices() -> void:
	if plugin and GuestIdentity.provider == "google":
		plugin.ensurePrices()

func restore() -> void:
	if plugin and GuestIdentity.provider == "google":
		plugin.refresh()

func invalidate_friends() -> void:
	_friends_until = 0

func refresh_friends() -> void:
	invalidate_friends()
	request("list")

func request(kind: String, code := "", item := "", room := "", expected_cost := 0) -> void:
	if api.active:
		return
	if kind == "list" and account_uid == GuestIdentity.uid and Time.get_ticks_msec() < _friends_until:
		found = ""
		status = ""
		return
	if kind in ["request", "accept", "remove"]:
		_friends_until = 0
	_appending = false
	action = kind
	status = "MEMBER_WAIT"
	var body := {"action": kind, "code": code, "item": item, "room": room}
	if kind == "buy" and expected_cost > 0:
		body.expected_cost = expected_cost
	api.start("community", body)
	changed.emit()

func more_friends() -> void:
	if next_page.is_empty() or api.active:
		return
	action = "list"
	_appending = true
	api.start("community", {"action":"list", "after":next_page})

func exchange(amount: int) -> void:
	if api.active or account_uid != GuestIdentity.uid:
		return
	var item := str(amount)
	if not exchange_ids.has(item):
		exchange_ids[item] = Crypto.new().generate_random_bytes(16).hex_encode()
	exchange_item = item
	request("exchange", exchange_ids[item], item)

func _response(data: Dictionary) -> void:
	status = ""
	if data.has("updated"):
		if action == "exchange":
			exchange_ids.erase(exchange_item)
			status = "DIAMOND_DONE"
		refresh_profile.emit()
	else:
		if data.has("friends"):
			if _appending:
				friends.append_array(data.friends)
			else:
				friends = data.friends
				if action == "list":
					_friends_until = Time.get_ticks_msec() + FRIENDS_TTL_MS
			next_page = data.get("next", "")
		found = data.get("found", "")
		if action == "invite":
			status = "FRIEND_INVITED"
	changed.emit()

func _error(key: String) -> void:
	if action == "buy":
		refresh_profile.emit()
	status = "FRIEND_MISSING" if action == "search" else key
	if action == "invite" and key == "ECONOMY_UNAVAILABLE":
		status = "SEAT_RETRY"
	found = ""
	changed.emit()

func _price(key: String, price: String) -> void:
	if prices.get(key) == price:
		return
	prices[key] = price
	# Play can report every product price in one batch.
	if not _prices_pending:
		_prices_pending = true
		_publish_prices.call_deferred()

func _publish_prices() -> void:
	_prices_pending = false
	changed.emit()

func _state(event: String) -> void:
	is_checking_out = false
	status = {"cancel": "", "pending": "SHOP_PENDING"}.get(event, "SHOP_UNAVAILABLE")
	changed.emit()

func buy(key: String) -> void:
	if not plugin or not prices.has(key) or billing.active or is_checking_out or GuestIdentity.provider != "google":
		return
	selected = key
	status = "MEMBER_WAIT"
	billing.start("identity", {})
	changed.emit()

func _order(product: String, token: String) -> void:
	if GuestIdentity.provider != "google" or token.is_empty():
		return
	is_checking_out = false
	orders[token] = product
	_next()

func _next() -> void:
	if billing.active or orders.is_empty() or account_uid != GuestIdentity.uid:
		return
	verifying = orders.keys()[0]
	billing.start("verify", {"product": orders[verifying], "purchase_token": verifying})

func _billing_response(data: Dictionary) -> void:
	if account_uid != GuestIdentity.uid:
		return
	if not verifying.is_empty():
		orders.erase(verifying)
		verifying = ""
		status = "SHOP_VERIFIED" if data.get("new_delivery", false) and data.get("delivery_confirmed", false) else ""
		refresh_profile.emit()
	elif data.has("google_obfuscated_account_id") and not selected.is_empty():
		status = ""
		is_checking_out = true
		plugin.purchase(selected, data.google_obfuscated_account_id)
		selected = ""
	changed.emit()
	_next()

func _billing_failed(_key: String) -> void:
	orders.erase(verifying)
	verifying = ""
	selected = ""
	status = "SHOP_UNAVAILABLE"
	changed.emit()
	_next()

func _retry_device() -> void:
	retry_device = Time.get_ticks_msec() + device_delay + randi_range(0, 5000)
	device_delay = mini(900000, device_delay * 2)

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if background or not (notice_pending or (retry_device > 0 and now >= retry_device and not devices.active)):
		return
	if not GuestIdentity.android_available():
		return
	if GuestIdentity.changing or GuestIdentity.uid.is_empty() or GuestIdentity.uid != account_uid:
		return
	notice_pending = false
	var token := GuestIdentity.invite_token()
	if not devices.active and token.is_empty() and now >= retry_device:
		waiting_for_token = true
		_retry_device()
		GuestIdentity.refresh_device_token()
	elif not devices.active and not token.is_empty() and (waiting_for_token or now >= retry_device):
		if waiting_for_token:
			device_delay = 30000
			waiting_for_token = false
		retry_device = 0
		var device := {"action":"device", "room":"inbox_v1", "code":token, "item":GuestIdentity.notice_zone(),
			"version_code": GuestIdentity.installed_code()}
		var key := JSON.stringify(device).sha256_text()
		if key != registered_token:
			pending_token = key
			devices.start("community", device)
	var invite := GuestIdentity.consume_invite().split("|", true, 1)
	if not invite[0].is_empty():
		notice_pending = true
	if invite.size() == 2 and invite[0] in ["cup_open", "cup_started"] and invite[1].length() == 36:
		cup_notification.emit(invite[1], invite[0] == "cup_open")
	elif invite[0].length() == 36:
		invitation.emit(invite[0], invite[1] if invite.size() > 1 else "")

func sync_notices(item := "", enabled := false) -> void:
	if notices.active or account_uid != GuestIdentity.uid:
		return
	if item.is_empty() and Time.get_ticks_msec() < _notices_until:
		notice_status = ""
		return
	_notices_until = 0
	var request_data := {"action": "notifications"}
	if not item.is_empty():
		request_data.merge({"item": item, "enabled": enabled})
	notice_item = item
	notice_status = "MEMBER_WAIT" if notice_values.is_empty() or not item.is_empty() else ""
	notices.start("community", request_data)
	notices_changed.emit()

func _notice_result(data: Dictionary) -> void:
	for item in ["cups", "games", "friends", "promos"]:
		if not data.get(item) is bool:
			_notice_error("NOTICE_FAILED")
			return
	_notices_until = Time.get_ticks_msec() + NOTICES_TTL_MS
	notice_values = data
	notice_status = "" if notice_item.is_empty() else "NOTICE_SAVED"
	notices_changed.emit()

func _notice_error(_key: String) -> void:
	notice_status = "NOTICE_FAILED"
	notices_changed.emit()
