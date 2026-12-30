extends Node

signal refresh_failed

const Assets = preload("res://scripts/remote_ui/assets/asset_manager.gd")
const Client = preload("res://scripts/remote_ui/remote_ui_client.gd")
const Cache = preload("res://scripts/remote_ui/remote_ui_cache.gd")
const Validator = preload("res://scripts/remote_ui/remote_ui_validator.gd")
const Defaults = preload("res://scripts/remote_ui/remote_ui_defaults.gd")

const Trial = preload("res://scripts/remote_ui/trial_client.gd")
var trial: Trial
var _assets: Assets
var _textures := {}
var _active_textures := {}
var _client: Client
var _cache: Cache
var _version := 0
var _etag := ""
var _latest := Defaults.config()
var _active := Defaults.config()
var _timer: Timer
var _busy := false
var _retry := 30
var change_pending := false
var _resume_pending := false
var _background := false
var match_active := false
var _due := false

func set_match_active(value: bool) -> void:
	if match_active == value:
		return
	match_active = value
	if trial:
		trial.suspended = value
	if not value and _due and not _background:
		_refresh.call_deferred()

func _trial_changed() -> void:
	change_pending = true

func start(version: int, client: Client, cache: Cache, source: Assets.Downloader = null) -> void:
	if version < 1 or version > 2100000000 or _client != null:
		push_warning("Invalid Remote UI version or duplicate initialization")
		if client != _client:
			client.free()
		return
	_version = version
	if GuestIdentity.android_available():
		trial = Trial.new()
		add_child(trial)
		trial.suspended = match_active
		trial.changed_config.connect(_trial_changed)
		trial.start(version)
	_client = client
	_cache = cache
	_assets = Assets.new(cache.asset_path, source)
	add_child(_assets)
	_restore()
	add_child(_client)
	_client.completed.connect(_received)
	_timer = Timer.new()
	add_child(_timer)
	_timer.one_shot = true
	_timer.timeout.connect(_refresh)
	_refresh.call_deferred()

func _restore() -> void:
	var entries := _cache.entries()
	for i in entries.size():
		var saved := entries[i]
		if saved.is_empty():
			continue
		var textures := _assets.local(saved.config.assets)
		if textures.size() != saved.config.assets.size():
			continue
		_cache.using_backup = i > 0
		_latest = saved.config
		_active = _latest
		_textures = textures
		_active_textures = textures
		_etag = saved.etag
		return

func current() -> Dictionary:
	var config := _active.duplicate(true)
	if not _active_textures.is_empty():
		config.textures = _active_textures.duplicate()
	return config

func enter_home() -> Dictionary:
	change_pending = false
	_active = _latest
	_active_textures = _textures
	if trial:
		var candidate := trial.current(GuestIdentity.uid)
		if not candidate.is_empty():
			return candidate.duplicate(true)
	return current()

func _notification(what: int) -> void:
	if not _client:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_background = true
		_timer.stop()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_background = false
		if _busy:
			_resume_pending = true
		else:
			_refresh.call_deferred()

func _refresh() -> void:
	if match_active:
		_due = true
		return
	if _busy or _background or not is_inside_tree():
		return
	_due = false
	_busy = true
	_timer.stop()
	_client.fetch(_version, _etag)

func _received(status: int, raw: String, tag: String) -> void:
	var unchanged := status == 304 and not _etag.is_empty() and (tag.is_empty() or tag.trim_prefix("W/") == _etag)
	var accepted := unchanged or (status == 200 and await _accept(raw, tag))
	_busy = false
	if _resume_pending:
		_resume_pending = false
		_refresh.call_deferred()
	if accepted:
		_retry = 30
		if not _background:
			_timer.start(_latest.cache_ttl)
		return
	refresh_failed.emit()
	push_warning("Remote UI refresh unavailable (HTTP %d), keeping last valid settings" % status)
	if not _background:
		_timer.start(_retry)
	_retry = mini(_retry * 2, 900)

func _accept(raw: String, tag: String) -> bool:
	var config := Validator.parse(raw)
	if config.is_empty() or config.revision < _latest.revision:
		return false
	var digest := '"%s"' % raw.sha256_text()
	if not tag.is_empty() and tag.trim_prefix("W/") != digest:
		return false
	if config.revision == _latest.revision and config != _latest:
		if config.schema_version <= _latest.schema_version:
			return false
		var legacy := config.duplicate(true)
		legacy.erase("palette")
		legacy.schema_version = _latest.schema_version
		if legacy != _latest:
			return false
	var protected := [_active, _latest, config]
	for entry in _cache.entries():
		protected.append(entry.get("config", {}))
	var textures := await _assets.prepare(config.assets, Assets.protect(protected))
	if textures.size() != config.assets.size():
		return false
	var error := _cache.store(raw)
	if error != OK:
		push_warning("Remote UI cache write failed: " + error_string(error))
		return false
	_latest = config
	_textures = textures
	_etag = digest
	change_pending = change_pending or _latest != _active or _textures != _active_textures
	return true
