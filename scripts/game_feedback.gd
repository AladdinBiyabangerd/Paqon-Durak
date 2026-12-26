extends Node

# Short, non-musical effects. Build the samples once, independently of the game RNG.
const RATE := 22050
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
	_prepare(tap, 0.065, 960.0, 0.18)
	_paper(card, 0.13, 190.0, 0.65, 1)
	_paper(deal, 0.085, 370.0, 0.35, 1)
	_paper(slide, 0.19, 110.0, 0.0, 1)
	_paper(cover, 0.16, 147.0, 0.88, 2)
	_paper(sweep, 0.32, 120.0, 0.36, 5)
	_prepare(warning, 0.115, 1020.0, 0.02)
	_prepare(chips, 0.12, 1630.0, 0.13)
	chips.max_polyphony = 3
	chips.volume_db = -7.0
	_prepare(turn, 0.21, 740.0, 0.045)

func _prepare(player: AudioStreamPlayer, duration: float, pitch: float, noise: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var data := PackedByteArray()
	data.resize(roundi(duration * RATE) * 2)
	for i in data.size() / 2:
		var t := float(i) / RATE
		var envelope := minf(t * 750.0, 1.0) * exp(-5.0 * t / duration)
		var tone := sin(TAU * pitch * t) * (1.0 - noise)
		var sample := (tone + rng.randf_range(-noise, noise)) * envelope
		data.encode_s16(i * 2, roundi(sample * 15500))
	_install(player, data)

func _paper(player: AudioStreamPlayer, length: float, pitch: float, impact: float, layers: int) -> void:
	# Filtered paper friction followed by short, damped table contacts.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pitch)
	var data := PackedByteArray()
	data.resize(roundi(length * RATE) * 2)
	var low := 0.0
	var mid := 0.0
	for i in data.size() / 2:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.09
		mid += (noise - mid) * 0.67
		var friction := (mid - low) * sin(PI * t / length) * (0.28 + 0.09 * sin(t * 119.0))
		var sound := friction
		for j in layers:
			var age := t - (0.12 + 0.56 * j / layers) * length
			if age >= 0:
				var tap_wave := sin(TAU * pitch * age * (1.12 - age)) * 0.62 + noise * 0.38
				sound += impact * tap_wave * exp(-89 * age)
		data.encode_s16(i * 2, roundi(clampf(sound, -1, 1) * 19500))
	_install(player, data)

func deal_tick() -> void:
	var now := Time.get_ticks_msec()
	if now - last_deal >= 58:
		last_deal = now
		play(deal)

func _install(player: AudioStreamPlayer, data: PackedByteArray) -> void:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	player.stream = stream
	add_child(player)

func play(player: AudioStreamPlayer, haptic_ms := 0) -> void:
	if not AudioServer.is_bus_mute(0):
		player.play()
	if haptic_ms > 0 and OS.has_feature("mobile"):
		Input.vibrate_handheld(haptic_ms)
