extends "res://scripts/online_connection.gd"

const TTL_MS := 30000
var _owner := ""
var _profile := {}
var _profile_at := -TTL_MS
var _catalog := {}
var _catalog_at := -TTL_MS
var _shop_open := false
var _cursor := ""
var shop_visible: Callable

func import_profile(source: Node) -> void:
	if GuestIdentity.changing or GuestIdentity.uid.is_empty() or source._owner != GuestIdentity.uid:
		return
	if not source._profile.has("balance") or not source._profile.has("diamonds"):
		return
	if Time.get_ticks_msec() - source._profile_at >= TTL_MS:
		return
	_owner = source._owner
	_profile = source._profile.duplicate(true)
	_profile_at = source._profile_at

func invalidate() -> void:
	_profile.clear()
	_catalog_at = -TTL_MS
	if active and _kind in ["profile", "catalog"]:
		stop()

func request(kind: String, shop: bool, cursor: String = "") -> void:
	if _owner != GuestIdentity.uid:
		stop()
		invalidate()
		_catalog.clear()
		clear_validators()
		_owner = GuestIdentity.uid
	_shop_open = shop
	if kind == "cached":
		if active and _kind in ["profile", "bonus", "catalog"]:
			return
		if not _profile.is_empty() and Time.get_ticks_msec() - _profile_at < TTL_MS:
			stop()
			_deliver()
			return
		kind = "profile"
	if active and kind == _kind and cursor == _cursor:
		return
	if kind in ["profile", "bonus"]:
		_profile.clear()
		_catalog_at = -TTL_MS
	_cursor = cursor
	start(kind, {"after": cursor} if not cursor.is_empty() else {})

func _receive_http(value: Dictionary) -> void:
	var kind := _kind
	stop()
	if _owner != GuestIdentity.uid:
		return
	if kind == "tables":
		if _profile.get("balance") != value.get("balance"):
			invalidate()
		economy_received.emit(value)
		return
	if kind == "catalog":
		if not value.get("shop") is Dictionary or not value.get("products") is Dictionary:
			clear_validators()
			_fail_economy("ECONOMY_UNAVAILABLE")
			return
		_catalog = value
		_catalog_at = Time.get_ticks_msec()
	else:
		_profile = value
		_profile_at = Time.get_ticks_msec()
	_deliver()

func _deliver() -> void:
	var view := _profile.duplicate(true)
	if view.is_empty():
		_fail_economy("ECONOMY_UNAVAILABLE")
		return
	if view.has("server_time"):
		view.server_time += int((Time.get_ticks_msec() - _profile_at) / 1000.0)
	# Older servers ignore compact=1 and already supply the full catalog.
	if _shop_open and (not shop_visible.is_valid() or shop_visible.call()) and not view.get("shop", {}).has("items"):
		if _catalog.is_empty() or Time.get_ticks_msec() - _catalog_at >= TTL_MS:
			start("catalog", {})
			return
		view.shop.merge(_catalog.shop, true)
		view.products = _catalog.products
	economy_received.emit(view)
