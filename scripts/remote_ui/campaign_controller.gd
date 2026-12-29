extends Node

const Client = preload("res://scripts/remote_ui/campaign_client.gd")
const Registry = preload("res://scenes/ui/remote/ComponentRegistry.gd")
var board
var ui
var client := Client.new()
var item := {}
var _next := 0
var _busy := false
var _panel: PanelContainer
var _epoch := 0

func start(game, online: bool) -> void:
	board = game
	ui = game.lobby
	add_child(client)
	GuestIdentity.signed_out.connect(clear)
	GuestIdentity.ready_for_online_play.connect(_identity)
	var timer := Timer.new()
	add_child(timer)
	timer.timeout.connect(_tick)
	timer.start(0.5)
	if online:
		GuestIdentity.id_token_result.connect(_token)
		ui.entering_home.connect(_refresh.call_deferred)
		_refresh.call_deferred()

func _identity(uid: String, _nickname: String) -> void:
	if uid != item.get("uid", ""):
		clear()

func _home() -> bool:
	return ui.is_visible_in_tree() and ui.tab == ui.Tab.PROFILE and ui.page.is_empty() \
		and not ui.settings_page.opened and not ui.settings_page.dialog.visible and not ui._suspended \
		and ui._waiting.is_empty() and ui._room.is_empty() and ui.room_code.is_empty() \
		and not board.online.active and not board.result_modal.visible and not board.profiles.panel.visible

func _safe(uid: String, epoch: int) -> bool:
	return epoch == _epoch and uid == GuestIdentity.uid and not GuestIdentity.changing \
		and _home() and not board.dialog.visible and not board.chat.visible

func _refresh() -> void:
	if not _busy and item.is_empty() and Time.get_ticks_msec() >= _next and not GuestIdentity.uid.is_empty() \
			and not GuestIdentity.offline() and _safe(GuestIdentity.uid, _epoch):
		GuestIdentity.request_id_token()

func _token(token: String) -> void:
	var uid := GuestIdentity.uid
	if token.is_empty() or uid.is_empty() or _busy or Time.get_ticks_msec() < _next:
		return
	if not item.is_empty():
		if not _home() or uid != item.uid:
			clear()
			return
		_busy = true
		var epoch := _epoch
		_next = Time.get_ticks_msec() + 45000
		var removed := await client.revoked(token, item)
		_busy = false
		if removed and epoch == _epoch:
			clear()
		return
	if not _safe(uid, _epoch):
		return
	_busy = true
	_next = Time.get_ticks_msec() + 45000
	var safe := _safe.bind(uid, _epoch)
	var offer := await client.select(token, uid, safe)
	_busy = false
	if not offer.is_empty() and safe.call():
		present(offer)

func present(offer: Dictionary) -> void:
	if not _safe(offer.uid, _epoch) or not _fresh(offer):
		return
	item = offer
	ui.analytics.record("impression", int(offer.get("id", 0)))
	if item.format == "banner":
		ui._render(false)
		return
	var route := Registry.item(ui, item.target)
	var language := TranslationServer.get_locale().get_slice("_", 0)
	var copy: Dictionary = item.copy.get(language, item.copy.az)
	var dialog = board.dialog
	dialog.present(copy.title, copy.text, route[1], true, true)
	_panel = dialog._panel
	if item.get("texture"):
		var art := TextureRect.new()
		art.texture = item.texture
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size.y = dialog.Design.SHELL_NAV_HEIGHT
		var column: VBoxContainer = _panel.get_child(0)
		column.add_child(art)
		column.move_child(art, 1)
		dialog._fit.call_deferred()
	dialog.add_action(ui.tr(route[0]), route[1], follow, true)
	dialog.add_action(ui.tr("CLOSE"), dialog.BACK)

func _fresh(offer: Dictionary) -> bool:
	return Time.get_ticks_msec() < offer.deadline and Time.get_unix_time_from_system() < offer.end

func banner() -> Dictionary:
	if item.get("format") == "banner" and item.uid == GuestIdentity.uid and _fresh(item):
		return item
	return {}

func follow() -> void:
	if item.is_empty():
		return
	var route := Registry.item(ui, item.target)
	var allowed := _fresh(item) and _safe(item.uid, _epoch)
	if allowed:
		ui.analytics.record("click", int(item.get("id", 0)))
	clear()
	if allowed:
		ui._show_page(route[2])

func _tick() -> void:
	if item.is_empty():
		return
	if not _fresh(item) or item.uid != GuestIdentity.uid or not _home():
		clear()
	elif item.format == "popup" and board.dialog._panel != _panel:
		clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_tick()

func clear() -> void:
	_epoch += 1
	var redraw: bool = item.get("format") == "banner"
	item = {}
	if is_instance_valid(_panel) and board.dialog._panel == _panel:
		board.dialog.dismiss()
	_panel = null
	if redraw and _home():
		ui._render(false)
