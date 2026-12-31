extends VBoxContainer

# Each layout variant has one measured height. Spacers keep ScrollContainer's
# full extent, including gaps, without constructing offscreen controls.
const BUFFER := 2
var cards := {}
var _scroll: ScrollContainer
var _make: Callable
var _kind: Callable
var _prepare: Callable
var _key: String
var _rows: Array = []
var _offsets := PackedFloat64Array()
var _heights := {}
var _spares := {}
var _top := Control.new()
var _bottom := Control.new()
var _first := -1
var _end := -1
var _measuring := false

func setup(scroll: ScrollContainer, key: String, kind: Callable, make: Callable, prepare: Callable) -> void:
	_scroll = scroll
	_key = key
	_kind = kind
	_make = make
	_prepare = prepare
	add_theme_constant_override("separation", get_parent().get_theme_constant("separation"))
	for spacer in [_top, _bottom]:
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(spacer)
	_scroll.get_v_scroll_bar().value_changed.connect(_update_window)
	_scroll.resized.connect(_resize, CONNECT_DEFERRED)
	item_rect_changed.connect(_update_window, CONNECT_DEFERRED)

func _resize() -> void:
	if not is_inside_tree():
		return
	_heights.clear()
	for card in cards.values() + _spares.values():
		_prepare.call(card)
	_queue_measure()
	set_rows(_rows)

func set_rows(rows: Array) -> void:
	_rows = rows
	_offsets.resize(rows.size() + 1)
	var gap := get_theme_constant("separation")
	# Only the first layout uses an estimate. Wrapped labels need a settled width.
	var estimate := (_scroll.size.y if _scroll.size.y > 0 else get_viewport_rect().size.y) / 6.0
	for i in rows.size():
		var variant = _kind.call(rows[i])
		_offsets[i + 1] = _offsets[i] + _heights.get(variant, estimate) + gap
	_first = -1
	_update_window()

func _create(row: Dictionary, variant: int) -> Control:
	var card: Control = _make.call(self, row)
	card.set_meta(&"variant", variant)
	_prepare.call(card)
	return card

func _queue_measure() -> void:
	if not _measuring:
		_measuring = true
		# Container sorting can emit several intermediate heights in one frame.
		get_tree().process_frame.connect(_measure, CONNECT_ONE_SHOT)

func _measure() -> void:
	_measuring = false
	if not is_inside_tree():
		return
	var changed := false
	for card in cards.values():
		var variant: int = card.get_meta(&"variant")
		if card.size.y > 0 and not _heights.has(variant):
			_heights[variant] = card.size.y
			changed = true
	if changed:
		# Preserve the visible anchor when a new layout variant is first measured.
		var start := _local_scroll()
		var anchor := clampi(_offsets.bsearch(start, false) - 1, 0, _rows.size())
		var old_y := _offsets[anchor]
		var scroll_y := _scroll.scroll_vertical
		set_rows(_rows)
		var shift := roundi(_offsets[anchor] - old_y)
		if shift:
			_scroll.set_deferred("scroll_vertical", scroll_y + shift)

func _park(card: Control) -> void:
	var variant: int = card.get_meta(&"variant")
	if _spares.has(variant):
		remove_child(card)
		card.queue_free()
	else:
		card.hide()
		_spares[variant] = card

func _local_scroll() -> float:
	var start := float(_scroll.scroll_vertical)
	var parent: Control = self
	while parent.get_parent_control() != _scroll:
		start -= parent.position.y
		parent = parent.get_parent_control()
	return start

func _update_window(_value := 0.0) -> void:
	if not is_inside_tree() or _rows.is_empty():
		return
	var height := _scroll.size.y if _scroll.size.y > 0 else get_viewport_rect().size.y
	var start := minf(_local_scroll(), maxf(0, _offsets[-1] - height))
	var first := maxi(0, _offsets.bsearch(start, false) - 1 - BUFFER)
	var end := mini(_rows.size(), _offsets.bsearch(maxf(0, start + height)) + BUFFER)
	if first == _first and end == _end:
		return
	_first = first
	_end = end
	_sync_cards()
	var gap := get_theme_constant("separation")
	_top.visible = first > 0
	_top.custom_minimum_size.y = maxf(0, _offsets[first] - gap)
	_bottom.visible = end < _rows.size()
	_bottom.custom_minimum_size.y = maxf(0, _offsets[-1] - _offsets[end] - gap)

func _sync_cards() -> void:
	var wanted := {}
	for i in range(_first, _end):
		var row: Dictionary = _rows[i]
		wanted[str(row[_key])] = row
	var pool := _collect_spares(wanted)
	var next := {}
	for key in wanted:
		var card: Control = cards.get(key)
		if not card or card.is_queued_for_deletion():
			card = _take(wanted[key], pool)
		next[key] = card
		if card.get_index() != next.size():
			move_child(card, next.size())
	cards = next
	for group in pool.values():
		for card in group:
			_park(card)

func _collect_spares(wanted: Dictionary) -> Dictionary:
	var pool := {}
	var focus := get_viewport().gui_get_focus_owner()
	for key in cards:
		var card: Control = cards[key]
		if wanted.has(key) and card.get_meta(&"item") == wanted[key]:
			continue
		# Never retarget a focused or held action to another player.
		if wanted.has(key) or (focus and card.is_ancestor_of(focus)) or _held(card):
			remove_child(card)
			card.queue_free()
			continue
		var variant: int = card.get_meta(&"variant")
		if not pool.has(variant):
			pool[variant] = []
		pool[variant].append(card)
	return pool

func _held(card: Control) -> bool:
	for button: BaseButton in card.find_children("*", "BaseButton", true, false):
		if button.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]:
			return true
	return false

func _take(row: Dictionary, pool: Dictionary) -> Control:
	var variant: int = _kind.call(row)
	if not _heights.has(variant):
		_queue_measure()
	var card: Control
	if pool.has(variant) and not pool[variant].is_empty():
		card = pool[variant].pop_back()
	elif _spares.has(variant):
		card = _spares[variant]
		_spares.erase(variant)
		card.show()
	else:
		card = _create(row, variant)
	card.set_meta(&"item", row.duplicate(true))
	var bind_item: Callable = card.get_meta(&"bind_item")
	bind_item.call(row)
	return card
