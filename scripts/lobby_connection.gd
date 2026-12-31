extends "res://scripts/online_connection.gd"

const TTL_MS := 30000
const CatalogConnection = preload("res://scripts/online_connection.gd")
var _owner := ""
var _profile := {}
var _profile_at := -TTL_MS
var catalog_api: CatalogConnection
var _catalog := {}
var _catalog_at := -TTL_MS
var _shop_open := false
var _cursor := ""
var shop_visible: Callable

func _request_catalog() -> void:
	if not catalog_api:
		catalog_api = CatalogConnection.new()
	if not catalog_api.is_inside_tree():
		add_child(catalog_api)
		catalog_api.economy_received.connect(_catalog_received)
		catalog_api.economy_failed.connect(_catalog_failed)
	if not catalog_api.active:
		catalog_api.start("catalog", {})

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
	if active and _kind == "profile":
		stop()

func request(kind: String, shop: bool, cursor: String = "") -> void:
	if _owner != GuestIdentity.uid:
		stop()
		invalidate()
		if catalog_api:
			catalog_api.stop()
			catalog_api.clear_validators()
		_catalog.clear()
		clear_validators()
		_owner = GuestIdentity.uid
	_shop_open = shop
	if kind == "shop_refresh":
		_catalog_at = -TTL_MS
		kind = "profile"
	if kind == "cached":
		if active and _kind in ["profile", "bonus"]:
			return
		if not _profile.is_empty():
			if active:
				stop()
			var fresh := Time.get_ticks_msec() - _profile_at < TTL_MS
			_deliver()
			if fresh:
				return
		kind = "profile"
	if active and kind == _kind and cursor == _cursor:
		return
	if kind in ["profile", "bonus"]:
		_profile.clear()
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
	_profile = value
	_profile_at = Time.get_ticks_msec()
	_deliver()

func _in_shop() -> bool:
	return _shop_open and (not shop_visible.is_valid() or shop_visible.call())

func _catalog_received(value: Dictionary) -> void:
	if _owner != GuestIdentity.uid or GuestIdentity.changing:
		return
	if not value.get("shop") is Dictionary or not value.get("products") is Dictionary:
		catalog_api.clear_validators()
		_catalog_failed("ECONOMY_UNAVAILABLE")
		return
	_catalog = value
	_catalog_at = Time.get_ticks_msec()
	if _in_shop() and not active and not _profile.is_empty():
		_deliver()

func _catalog_failed(key: String) -> void:
	if _owner == GuestIdentity.uid and not GuestIdentity.changing and _in_shop() and not active:
		economy_failed.emit(key)

func _deliver() -> void:
	var view := _profile.duplicate(true)
	if view.is_empty():
		_fail_economy("ECONOMY_UNAVAILABLE")
		return
	if view.has("server_time"):
		view.server_time += int((Time.get_ticks_msec() - _profile_at) / 1000.0)
	# Older servers ignore compact=1 and already supply the full catalog.
	if _in_shop() and not view.get("shop", {}).has("items"):
		if _catalog.is_empty() or Time.get_ticks_msec() - _catalog_at >= TTL_MS:
			_request_catalog()
			if _catalog.is_empty():
				# Release the shared loading state even if the user leaves the shop.
				if catalog_api.active:
					economy_received.emit(view)
				return
		view.shop.merge(_catalog.shop, true)
		view.products = _catalog.products
	economy_received.emit(view)
