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
	trial.cache_root = "user://trial_test_" + str(Time.get_ticks_usec())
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
	trial.reply = {"uid":"one", "config":draft, "variant":"B"}
	await trial._token("fixture")
	var query := "?schema_version=6&version_code=13&experiments=1"
	host.check(trial.paths == [query, "/" + draft.assets.background.path + query], "trial paths")
	var reopened := Fixture.new()
	reopened.cache_root = trial.cache_root
	reopened.reply = trial.reply
	reopened.version = 13
	manager.add_child(reopened)
	await reopened._token("fixture")
	host.check(reopened.paths == [query] and not reopened.current("one").is_empty(), "private disk cache on restart")
	reopened.queue_free()
	var active: Dictionary = manager.enter_home()
	host.check(active.variant == "B", "assigned variant")
	var metrics := preload("res://scripts/remote_ui/analytics.gd").new()
	metrics.version = 13
	metrics.home(active)
	metrics.begin({"quick":true}, false)
	metrics.started()
	metrics.started()
	metrics.begin({"resume_only":true}, true)
	metrics.registered()
	metrics.begin({}, true)
	metrics.registered()
	metrics.registered()
	host.check(metrics.pending.size() == 3 and metrics.pending[1].kind == "start" and metrics.pending[2].kind == "tournament", "confirmed events once")
	metrics._pack()
	var body := metrics._body
	metrics._pack()
	host.check(body == metrics._body and JSON.parse_string(body).events[0].experiment == 200, "stable batch")
	host.check(active.hidden == ["actions"] and active.get("textures", {}).has("background"), "trial and asset")
	host.check(manager.current() == public_config and host.cache.restore() == cached, "public state isolated")
	GuestIdentity.uid = "two"
	metrics.record("shop")
	host.check(metrics._body.is_empty() and metrics.pending == [{"kind":"shop","campaign":0,"ms":0}], "no metrics across accounts")
	metrics.free()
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
	host.check(DirAccess.remove_absolute(trial.cache_root) == OK, "private cache cleanup")
	manager.trial = null
	trial.queue_free()
	GuestIdentity.uid = previous
