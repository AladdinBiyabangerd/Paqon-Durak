extends RefCounted

const D = preload("res://scripts/table_theme.gd")
const Pill = preload("res://scenes/ui/components/IconChoicePill.gd")
const PACKS := {
	"sticker_baku":"Bakı Dayısı", "sticker_cats":"Küçə Pişikləri",
	"sticker_jelly":"Jelly Monsters", "sticker_bomb":"Cartoon Bomb",
	"sticker_mafia":"Mafia Club", "sticker_army":"Paqon Army", "sticker_royal":"Royal Legends",
}
const DIAMONDS := ["sticker_baku", "sticker_cats", "sticker_jelly", "sticker_bomb"]
const COUNT := 8
static var owned: Array = []

static func valid(key: String) -> bool:
	return key.left(-2) in PACKS and key.right(2) in [":0",":1",":2",":3",":4",":5",":6",":7"]

static func art(pack: String, index: int) -> Texture2D:
	return load("res://assets/stickers/%s_%d.webp" % [pack.trim_prefix("sticker_"), index])

static func tile(grid: Container, pack: String, index: int, title := "") -> Pill:
	var button := Pill.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_choice(title, preload("res://assets/craft/chat.svg"), false, true, true)
	grid.add_child(button)
	button.use_emerald()
	button.glyph.material = null
	button.glyph.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.glyph.texture = art(pack, index)
	button.glyph.custom_minimum_size = Vector2.ONE * D.TOUCH
	button.caption.visible = not title.is_empty()
	button.accessibility_name = title if title else "%s · %d" % [PACKS[pack], index + 1]
	button.custom_minimum_size.y = D.SHELL_TILE_HEIGHT if title else D.TOUCH + D.LOBBY_GAP
	return button

static func animate(node: Control, pack: String, reduced: bool) -> void:
	if reduced:
		return
	if node.has_meta("motion"):
		var prior: Tween = node.get_meta("motion")
		if prior.is_valid():
			prior.kill()
	node.pivot_offset = node.size / 2
	var motion := node.create_tween()
	node.set_meta("motion", motion)
	node.scale = Vector2.ONE * 0.55
	node.rotation = 0
	motion.tween_property(node, "scale", Vector2.ONE, 0.23).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	match pack:
		"sticker_cats", "sticker_army":
			var angle := 0.16 if pack == "sticker_cats" else 0.06
			for factor in [-1, 1, -1, 1, 0]:
				motion.tween_property(node, "rotation", angle * factor, 0.09)
		"sticker_bomb", "sticker_jelly":
			var pulse := Vector2(1.12, 0.82) if pack == "sticker_jelly" else Vector2.ONE * 1.12
			for factor in [pulse, Vector2.ONE, pulse, Vector2.ONE]:
				motion.tween_property(node, "scale", factor, 0.13).set_trans(Tween.TRANS_SINE)
		_:
			var angle: float = {"sticker_baku":-0.14, "sticker_mafia":0.21, "sticker_royal":-0.26}[pack]
			motion.tween_property(node, "rotation", angle, 0.19)
			motion.tween_property(node, "rotation", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
