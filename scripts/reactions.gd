extends RefCounted

const Art = preload("res://scripts/stickers.gd")
const Style = preload("res://scripts/member_style.gd")
const FREE := ["laugh","like","cool","wow","clap","think","sweat","fire","angry","cry",
	"wink","love","sleep","tongue","eyeroll","facepalm","kiss","scared","quiet","party"]
const VIP := ["crown","diamond","rocket","star"]
const LIMIT := 20
const HEART = preload("res://assets/lobby/heart.svg")
var pinned: Array = []
var recent: Array = []
var account := ""
var path := "user://reactions.cfg"

static func allowed(key: String) -> bool:
	return key in FREE or (key in VIP and Style.vip()) or (Art.valid(key) and key.left(-2) in Art.owned)

static func texture(key: String) -> Texture2D:
	if Art.valid(key):
		return Art.art(key.left(-2), int(key.right(1)))
	var index := FREE.find(key)
	if key in VIP:
		index = FREE.size() + VIP.find(key)
	return load("res://assets/stickers/emoji_%d.webp" % index) if index >= 0 else null

static func packs() -> Array:
	return ["favorites", "free"] + (["vip"] if Style.vip() else []) + Art.owned

func keys(pack: String) -> Array:
	if pack == "favorites":
		var result := []
		for key in pinned + recent + FREE:
			if key is String and allowed(key) and not result.has(key):
				result.append(key)
			if result.size() == LIMIT:
				break
		return result
	if pack == "free":
		return FREE
	if pack == "vip":
		return VIP if Style.vip() else []
	var items := []
	if pack in Art.owned:
		for i in Art.COUNT:
			items.append(pack + ":" + str(i))
	return items

func restore(uid: String) -> void:
	var section := "player_" + uid.sha256_text()
	if section == account:
		return
	account = section
	pinned.clear()
	recent.clear()
	var config := ConfigFile.new()
	var error := config.load(path)
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_error("Reaction preferences read failed: %s" % error)
		return
	for key in ["pinned", "recent"]:
		var saved = config.get_value(account, key, [])
		if saved is Array:
			set(key, saved.slice(0, LIMIT))

func remember(key: String, favorite := false) -> void:
	var items := pinned if favorite else recent
	if favorite and items.has(key):
		items.erase(key)
	else:
		items.erase(key)
		items.push_front(key)
		if items.size() > LIMIT:
			items.pop_back()
	if account.is_empty():
		return
	var config := ConfigFile.new()
	var error := config.load(path)
	if error not in [OK, ERR_FILE_NOT_FOUND]:
		push_error("Reaction preferences unavailable: %s" % error)
		return
	config.set_value(account, "pinned", pinned)
	config.set_value(account, "recent", recent)
	error = config.save(path)
	if error != OK:
		push_error("Reaction preferences save failed: %s" % error)
