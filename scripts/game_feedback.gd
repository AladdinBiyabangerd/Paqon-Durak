extends Node

# Short, non-musical effects. Baked mono PCM preserves the original seeded samples.
var tap := AudioStreamPlayer.new()
var card := AudioStreamPlayer.new()
var turn := AudioStreamPlayer.new()
var deal := AudioStreamPlayer.new()
var slide := AudioStreamPlayer.new()
var cover := AudioStreamPlayer.new()
var sweep := AudioStreamPlayer.new()
var warning := AudioStreamPlayer.new()
var chips := AudioStreamPlayer.new()
var last_deal := -100

func _ready() -> void:
	_install(tap, preload("res://assets/performance/tap.wav"))
	_install(card, preload("res://assets/performance/card.wav"))
	_install(turn, preload("res://assets/performance/turn.wav"))
	_install(deal, preload("res://assets/performance/deal.wav"))
	_install(slide, preload("res://assets/performance/slide.wav"))
	_install(cover, preload("res://assets/performance/cover.wav"))
	_install(sweep, preload("res://assets/performance/sweep.wav"))
	_install(warning, preload("res://assets/performance/warning.wav"))
	_install(chips, preload("res://assets/performance/chips.wav"))
	chips.max_polyphony = 3
	chips.volume_db = -7.0

func deal_tick() -> void:
	var now := Time.get_ticks_msec()
	if now - last_deal >= 58:
		last_deal = now
		play(deal)

func _install(player: AudioStreamPlayer, stream: AudioStreamWAV) -> void:
	player.stream = stream
	add_child(player)

func play(player: AudioStreamPlayer, haptic_ms := 0) -> void:
	if not AudioServer.is_bus_mute(0):
		player.play()
	if haptic_ms > 0 and OS.has_feature("mobile"):
		Input.vibrate_handheld(haptic_ms)
