extends RefCounted

const Client = preload("res://scripts/remote_ui/campaign_client.gd")
const Defaults = preload("res://scripts/remote_ui/remote_ui_defaults.gd")

class Fixture extends Client:
	var reply := {}
	var requests: Array[String] = []
	var allowed := true
	func _fetch(path: String, headers: PackedStringArray, _limit: int, method := HTTPClient.METHOD_GET) -> PackedByteArray:
		if headers[0] != "Authorization: Bearer test" or headers[1] != "X-Pagon-Session: " + session:
			return PackedByteArray()
		requests.append(path)
		if path.begins_with("?current="):
			return '{"active":false}'.to_utf8_buffer()
		if method == HTTPClient.METHOD_POST and not allowed:
			return PackedByteArray()
		return JSON.stringify(reply).to_utf8_buffer()

func run(host) -> void:
	var client := Fixture.new()
	var now := int(Time.get_unix_time_from_system())
	client.reply = {"uid":"one","id":12,"version":3,"now":now,"end":now+300,"format":"banner",
		"target":"tournament","copy":Defaults.config().layout.copy}
	var ready := func(): return true
	var selected := await client.select("test", "one", ready)
	host.check(selected.get("id") == 12 and selected.get("deadline", 0) > Time.get_ticks_msec(), "campaign clock")
	host.check(client.requests == ["", "?id=12&version=3"], "campaign claim")
	host.check(await client.revoked("test", client.reply), "campaign stopped")
	client.requests.clear()
	host.check((await client.select("test", "two", ready)).is_empty(), "campaign UID")
	host.check((await client.select("test", "one", func(): return false)).is_empty(), "unsafe lobby")
	host.check(client.requests == ["", ""], "no unsafe claim")
	client.allowed = false
	host.check((await client.select("test", "one", ready)).is_empty(), "stale selection")
	for patch in [{"end":now},{"target":"url"},{"format":"script"},{"copy":{}},{"asset":{"path":"https://example.org"}}]:
		var data := client.reply.duplicate(true)
		data.merge(patch, true)
		host.check(Client.parse(JSON.stringify(data).to_utf8_buffer(), "one").is_empty(), "invalid campaign " + str(patch))
	client.free()
