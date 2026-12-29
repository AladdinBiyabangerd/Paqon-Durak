extends Node

signal changed
signal refresh_requested
signal fullscreen(active: bool)
var eligible := false

const RETRY_SECONDS := [1, 2, 4, 8, 15, 30]

var plugin: Object
var offer: Dictionary = {}
var status := ""
var showing := false
var _earned := false
var _pending := false
var _previous_count := 0
var _attempt := 0
var _poll := Timer.new()

func _ready() -> void:
	_poll.one_shot = true
	_poll.timeout.connect(_refresh)
	add_child(_poll)
	if Engine.has_singleton("PaqonRewardedAds"):
		plugin = Engine.get_singleton("PaqonRewardedAds")
		plugin.reward_status.connect(_on_status, CONNECT_DEFERRED)
		plugin.refreshConsent()

func set_eligible(value: bool) -> void:
	eligible = value
	_sync_preload()

func _sync_preload() -> void:
	# The loading state is rendered before showRewarded reaches the UI thread.
	# Do not discard the cached ad during this handoff.
	if showing:
		return
	if plugin and plugin.has_method("setPreloadEnabled"):
		plugin.setPreloadEnabled(eligible and not offer.is_empty() and not at_limit() and not busy())

func reset() -> void:
	_poll.stop()
	offer.clear()
	status = ""
	showing = false
	_pending = false
	_earned = false
	_sync_preload()

func update_profile(data: Variant) -> void:
	if not data is Dictionary or not plugin or data.get("unit", "") != plugin.unitId() \
			or str(data.get("token", "")).is_empty() or int(data.get("limit", 0)) <= 0:
		reset()
		return
	if offer.get("token") != data.token or (not _pending and offer.get("day") != data.day):
		reset()
	offer = data.duplicate()
	if _pending:
		if int(offer.get("total", offer.used)) > _previous_count:
			status = "AD_GRANTED"
			_pending = false
			_poll.stop()
		else:
			_schedule()

	_sync_preload()

func at_limit() -> bool:
	return not offer.is_empty() and int(offer.used) >= int(offer.limit)

func busy() -> bool:
	return showing or _pending

func watch() -> void:
	if offer.is_empty() or busy() or at_limit():
		return
	_previous_count = int(offer.get("total", offer.used))
	showing = true
	_earned = false
	status = "AD_LOADING"
	changed.emit()
	plugin.showRewarded(offer.token)

func privacy_required() -> bool:
	return plugin != null and plugin.privacyRequired()

func _on_status(event: String) -> void:
	if event == "opened":
		fullscreen.emit(true)
		return
	if event in ["closed", "failed"]:
		fullscreen.emit(false)
	if event == "consent":
		_sync_preload()
		changed.emit()
		return
	if not showing:
		return
	if event == "earned":
		_earned = true
		return
	showing = false
	if event == "closed" and _earned:
		status = "AD_PENDING"
		_pending = true
		_attempt = 0
		_refresh()
	else:
		status = "AD_SKIPPED" if event == "closed" else "AD_FAILED"
	_sync_preload()
	changed.emit()

func _refresh() -> void:
	if _pending:
		_schedule()
		refresh_requested.emit()

func _schedule() -> void:
	if _poll.is_stopped():
		if _attempt >= RETRY_SECONDS.size():
			_pending = false
			status = "AD_DELAYED"
			changed.emit()
			return
		_poll.start(RETRY_SECONDS[_attempt])
		_attempt += 1
