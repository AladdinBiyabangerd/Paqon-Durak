extends RefCounted

const S = preload("res://scripts/stickers.gd")
const Chat = preload("res://scenes/ui/components/QuickChatPanel.gd")

func run(test) -> void:
	var ui = test.ui
	ui._profile.shop.sticker_prices = {"sticker_baku":100, "sticker_cats":150, "sticker_jelly":200, "sticker_bomb":250}
	ui._profile.shop.owned.append("sticker_cats")
	ui.Style.update(ui._profile)
	ui.pages._tab(ui, "stickers")
	await test._inspect("stickers")
	for pack in S.PACKS:
		for i in S.COUNT:
			if not S.valid(pack + ":" + str(i)) or not S.art(pack, i):
				test.failures.append("Missing sticker " + pack + str(i))
		if not ui._body.find_child(pack, true, false):
			test.failures.append("Missing pack " + pack)
	for pack in ["sticker_baku", "sticker_cats", "sticker_mafia"]:
		ui._body.find_child(pack, true, false).pressed.emit()
		await test._inspect(pack)
		if not ui.handle_back() or not ui.pages.stickers.selected.is_empty():
			test.failures.append("Sticker preview back")
	await _chat(test)
	ui.Style.update({})
	ui.pages._tab(ui, "diamonds")

func _chat(test) -> void:
	var chat := Chat.new()
	test.add_child(chat.trigger)
	test.add_child(chat)
	chat.size = Vector2(S.D.WIDTH, S.D.HEIGHT)
	var sent := []
	chat.chosen.connect(func(key): sent.append(key))
	chat.library.path = "user://stickers-test-%d.cfg" % OS.get_process_id()
	chat.sync_trigger(true, S.D.WIDTH - S.D.LOBBY_GAP, S.D.TOOLBAR_Y)
	await test.get_tree().process_frame
	var button := chat.trigger
	if button.caption.get_line_count() != 1 or not button.get_global_rect().encloses(button.caption.get_global_rect()):
		test.failures.append("Sticker label overflow: " + button.caption.text)
	button.pressed.emit()
	chat.show_pack("sticker_cats")
	chat._select("sticker_army:1")
	if not sent.is_empty() or chat.choices.size() != S.COUNT:
		test.failures.append("Sticker ownership check")
	chat._hold("sticker_cats:2")
	chat.deadline = 0
	chat._process(0.0)
	chat._select("sticker_cats:2")
	if not sent.is_empty() or not chat.visible:
		test.failures.append("Long press sent a reaction")
	chat._hold("sticker_cats:7")
	chat.choices[7].pressed.emit()
	chat.display(0, "sticker_cats:7", true)
	chat.library.restore("other-test-account")
	if not chat.library.pinned.is_empty() or not chat.library.recent.is_empty():
		test.failures.append("Reaction preferences shared between accounts")
	chat.open()
	if chat.library.keys("favorites").slice(0, 2) != ["sticker_cats:2", "sticker_cats:7"]:
		test.failures.append("Pinned and recent reactions order")
	chat.clear_chat()
	if DirAccess.remove_absolute(ProjectSettings.globalize_path(chat.library.path)) != OK:
		test.failures.append("Reaction fixture cleanup")
	if sent != ["sticker_cats:7"]:
		test.failures.append("Sticker reaction key")
	chat.display(1, "sticker_royal:8", false)
	if not chat.bubbles.is_empty():
		test.failures.append("Unknown sticker accepted")
	chat.display(1, "sticker_royal:0", false, true)
	if not chat.bubbles.has(1) or chat.bubbles[1].scale != Vector2.ONE:
		test.failures.append("Remote sticker with reduced motion")
	chat.clear_chat()
	chat.trigger.queue_free()
	chat.queue_free()
