extends RefCounted

const S = preload("res://scripts/stickers.gd")
const Tile = preload("res://scenes/ui/components/ShopTile.gd")
var selected := ""
var quote := 0

func render(ui, pages) -> void:
	var shop: Dictionary = ui._profile.get("shop", {})
	var costs: Dictionary = shop.get("sticker_prices", {})
	var owned: Array = shop.get("owned", [])
	if selected in S.PACKS:
		_detail(ui, pages, costs, selected in owned)
		return
	var grid := Tile.grid(ui._body)
	for pack in S.PACKS:
		var title: String = S.PACKS[pack]
		var price := _price(ui, pages, pack, costs)
		var label: String = ui.tr("STICKER_OWNED") if pack in owned else price
		var item := S.tile(grid, pack, 0, title + "\n" + label)
		item.name = pack
		item.custom_minimum_size.y += S.D.SHELL_SPACING
		item.pressed.connect(_select.bind(ui, pack))
	ui._selector(ui._body, ui.tr("SHOP_REFRESH"), ui.Glyph.REFRESH, false, pages._refresh.bind(ui))

func _price(ui, pages, pack: String, costs: Dictionary) -> String:
	if pack in S.DIAMONDS:
		return ui.tr("DIAMOND_COUNT") % ui._amount(int(costs[pack])) if costs.has(pack) else ui.tr("SHOP_REFRESH")
	var value: String = pages._price(ui, pack)
	return "Google Play" if value.is_empty() else value

func _select(ui, pack: String) -> void:
	selected = pack
	quote = 0
	ui._render()

func _detail(ui, pages, costs: Dictionary, owned: bool) -> void:
	ui._selector(ui._body, ui.tr("STICKER_PACKS") + "  /  " + S.PACKS[selected],
		ui.Glyph.BACK, false, _select.bind(ui, ""))
	var grid := Tile.grid(ui._body)
	grid.columns = 4
	for i in S.COUNT:
		var button := S.tile(grid, selected, i)
		button.pressed.connect(S.animate.bind(button.glyph, selected, ui.reduced_motion))
	Tile.note(ui, ui.tr("STICKER_PREVIEW"), Tile.E.muted)
	if owned:
		Tile.note(ui, ui.tr("STICKER_OWNED"), Tile.E.accent)
	elif selected in S.DIAMONDS:
		var cost := int(costs.get(selected, 0))
		if cost > 0:
			var title: String = ui.tr("STYLE_CONFIRM" if quote == cost else "STICKER_BUY")
			var buy = ui._selector(ui._body, title + " · " + _price(ui, pages, selected, costs),
				ui.Glyph.ALMAZ, quote == cost, _buy.bind(ui, cost))
			buy.glyph.texture = ui.GemIcon
			buy.disabled = ui._diamond_balance < cost or ui.members.api.active or ui._loading
			if ui._diamond_balance < cost:
				ui._selector(ui._body, ui.tr("SHOP_DIAMONDS"), ui.Glyph.ALMAZ, false, pages._tab.bind(ui, "diamonds"))
	elif GuestIdentity.provider != "google":
		ui._selector(ui._body, ui.tr("GOOGLE_CONTINUE"), ui.Glyph.AVATAR, false, ui.account_requested.emit)
	else:
		var price: String = pages._price(ui, selected)
		if price.is_empty():
			Tile.note(ui, ui.tr("SHOP_PRICE_HINT"), Tile.E.muted)
		else:
			var button = ui._selector(ui._body, ui.tr("STICKER_BUY") + " · " + price,
				ui.Glyph.CROWN, false, ui.members.buy.bind(selected))
			button.disabled = ui.members.billing.active or ui.members.is_checking_out
	if not owned:
		ui._selector(ui._body, ui.tr("SHOP_REFRESH"), ui.Glyph.REFRESH, false, pages._refresh.bind(ui))

func _buy(ui, cost: int) -> void:
	if quote != cost:
		quote = cost
		ui._render(false)
		return
	quote = 0
	ui.members.request("buy", "", selected, "", cost)
