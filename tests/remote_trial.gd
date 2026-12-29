extends RefCounted

const Trial = preload("res://scripts/remote_ui/trial_client.gd")
const Defaults = preload("res://scripts/remote_ui/remote_ui_defaults.gd")

class Fixture extends Trial:
	var reply := {}
	var image := PackedByteArray()
	var paths: Array[String] = []
	func _fetch_bytes(path: String, token: String, limit: int) -> PackedByteArray:
		paths.append(path)
		if token != "fixture":
			return PackedByteArray()
		var data := JSON.stringify(reply).to_utf8_buffer() if path.begins_with("?") else image
		return data if data.size() <= limit else PackedByteArray()

func run(host) -> void:
	var trial := Fixture.new()
	var manager = host.manager
	var previous := GuestIdentity.uid
	var public_config: Dictionary = manager.current()
	var cached: Dictionary = host.cache.restore()
	manager.trial = trial
	manager.add_child(trial)
	GuestIdentity.uid = "one"
	trial.version = 13
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	trial.image = image.save_png_to_buffer()
	var draft := Defaults.config()
	draft.revision = 200
	draft.hidden = ["actions"]
	draft.enabled = true
	draft.assets.background = preload("res://tests/remote_assets.gd").new().descriptor(trial.image, "png")
	trial.reply = {"uid":"one", "config":draft}
	await trial._token("fixture")
	host.check(trial.paths == ["?schema_version=5&version_code=13", "/" + draft.assets.background.path], "trial paths")
	var active: Dictionary = manager.enter_home()
	host.check(active.hidden == ["actions"] and active.get("textures", {}).has("background"), "trial and asset")
	host.check(manager.current() == public_config and host.cache.restore() == cached, "public state isolated")
	GuestIdentity.uid = "two"
	host.check(manager.enter_home() == public_config, "trial account boundary")
	trial.clear()
	await trial._token("fixture")
	host.check(trial.current("two").is_empty(), "reject response for previous UID")
	trial.clear()
	GuestIdentity.uid = "one"
	trial.image[0] = 0
	await trial._token("fixture")
	host.check(manager.enter_home() == public_config, "invalid private image")
	trial.clear()
	host.check(trial.current("one").is_empty(), "trial sign out")
	manager.trial = null
	trial.queue_free()
	GuestIdentity.uid = previous
