extends RefCounted

const Defaults = preload("res://scripts/remote_ui/remote_ui_defaults.gd")
const Registry = preload("res://scenes/ui/remote/ComponentRegistry.gd")
const Banner = preload("res://scenes/ui/remote/CampaignBanner.gd")

static func build(ui, home) -> void:
	var config: Dictionary = ui.remote_config
	var in_room: bool = not ui._room.is_empty()
	if in_room or not config.enabled:
		config = Defaults.config()
	var textures: Dictionary = config.get("textures", {})
	var layout: Dictionary = config.layout
	var offer: Dictionary = {} if in_room else ui.campaigns.banner()
	var show_banner: bool = not offer.is_empty() or config.features.campaign_banner
	for section in layout.sections:
		if section in config.hidden:
			continue
		match section:
			"hero": home._courtyard(ui, ui._body, show_banner, textures.get("background"))
			"banner":
				if not offer.is_empty():
					Banner.build(ui, offer, Registry.item(ui, offer.target), offer.get("texture"), ui.campaigns.follow)
				elif config.features.campaign_banner:
					Banner.build(ui, layout, Registry.item(ui, layout.target), textures.get("banner"))
			"shortcuts":
				var row: HBoxContainer = ui._line(ui._body)
				row.name = "Shortcuts"
				for key in config.lobby.shortcuts:
					var item := Registry.item(ui, key)
					home._shortcut(ui, row, item[0], item[1], item[2])
			"play": home._play(ui, ui._body)
			"actions":
				if not in_room:
					home._actions(ui, ui._body)
