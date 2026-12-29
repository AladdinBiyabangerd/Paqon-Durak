extends RefCounted

const Gift = preload("res://assets/lobby/bonus.svg")

static func item(ui, key: String) -> Array:
	match key:
		"bonus": return ["HOME_BONUS", Gift, "economy"]
		"shop": return ["HOME_SHOP", ui._glyph(ui.Glyph.CROWN), "design"]
		"ranking": return ["GAME_RATING", ui._glyph(ui.Glyph.RANK), "ranking"]
		"rules": return ["SHELL_RULES", ui._glyph(ui.Glyph.BOOK), "rules"]
		"tournament": return ["CUP_TITLE", ui._glyph(ui.Glyph.RANK), "tournament"]
	return []
