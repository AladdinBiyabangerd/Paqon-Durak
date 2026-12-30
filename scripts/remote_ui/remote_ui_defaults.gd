extends RefCounted

const SCHEMA := 6
const SECTIONS := ["hero", "banner", "shortcuts", "play", "actions"]
const TARGETS := ["tournament", "bonus", "shop", "ranking", "rules"]
const LANGUAGES := ["az", "en", "ru", "tr"]
const MAX_BYTES := 4096
const SHORTCUTS := ["bonus", "shop", "ranking", "rules"]

static func config() -> Dictionary:
	return {
		"hidden": [], "assets": {}, "schema_version": SCHEMA, "revision": 0, "enabled": false,
		"cache_ttl": 900, "theme": "default",
		"features": {"campaign_banner": false},
		"layout": {
			"sections": SECTIONS.duplicate(), "target": "tournament",
			"copy": {
				"az": {"title":"Turnirə qoşul", "text":"Yarış qaydalarına bax"},
				"en": {"title":"Join the tournament", "text":"See the tournament rules"},
				"ru": {"title":"Участвуй в турнире", "text":"Посмотри правила турнира"},
				"tr": {"title":"Turnuvaya katıl", "text":"Turnuva kurallarına göz at"},
			},
		},
		"lobby": {"background": "courtyard", "shortcuts": SHORTCUTS.duplicate()},
	}
