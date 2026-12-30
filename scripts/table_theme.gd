extends RefCounted

const ThemeKit = preload("res://scripts/lobby_theme.gd")
static var E = ThemeKit.Emerald
const HUD_EDGE := Color("#9CA889")
const FELT_CENTER := Color("#447669")
const FELT_EDGE := Color("#235449")
const SEASONS := {
	"novruz": [Color("#419561"), Color("#14503B")],
	"winter": [Color("#477EAF"), Color("#1E395F")],
	"summer": [Color("#31979F"), Color("#105263")],
	"tournament": [Color("#984453"), Color("#511B34")],
}
const TOOLBAR_HEIGHT := 94.0
const HEADER_BUTTON := Vector2(56, 60)
const TOOLBAR_Y := 818.0
const PHASE_AT := Vector2(216, 304)
const WIDTH := 432.0
const HEIGHT := 864.0
const MAX_HEIGHT := 936.0
const VELVET_ARENA := Rect2(8, 72, 416, 562)
const VELVET_TABLE_CENTER := Vector2(200, 342)
const VELVET_TABLE_RADII := Vector2(197, 172)
const VELVET_TABLE_WOOD := Color("#80684A")
const VELVET_TABLE_RIM := Color("#D6C29F")
const VELVET_PLAYED_CARD_SCALE := 0.66
const VELVET_STOCK_SCALE := 0.62
const VELVET_STOCK_ANGLE := -0.10
const ATTACK_CARD_OFFSET := Vector2(-8, -10)
const COVER_CARD_OFFSET := Vector2(17, 21)
const INK_CARD := Color("#0F172A")
const RED_CARD := Color("#9c323e")
const PAPER := Color("#FFFFFF")
const PAPER_SHADE := Color("#EEF1F6")
const CARD_EDGE_DEPTH := Color("#DCE2EC")
const CARD_BACK_LIGHT := Color("#6366F1")
const CARD_BACK_SHADE := Color("#3730A3")
const PAPER_EDGE := Color("#D6C29F")
const CARD_BACK := Color("#4F46E5")
const CARD_BACK_LINE := Color("#D6C29F")
const SHADOW := Color(0.06, 0.09, 0.16, 0.18)

const READY_GREEN := Color("#147A50")
const PALETTE := {
	"bg": Color("#EEF1F6"), "panel": Color("#FFFFFF"),
	"engraving": Color("#573D28"), "felt": Color("#EEF1F6"), "rim": Color("#DCE2EC"), "ink": Color("#0F172A"),
	"muted": Color("#64748B"), "accent": Color("#4F46E5"), "press": Color("#3730A3"),
	"primary": Color("#4F46E5"), "primary_light": Color("#6366F1"),
	"icon_badge": Color("#EEF2FF"), "fiş": Color("#F59E0B")
}
const LAYOUT := {
	"rival_profile": Vector2(216, 142), "your_profile": Vector2(65, 818),
	"stock": Vector2(35, 421), "rival_cards": Vector2(216, 210), "play": Vector2(216, 375),
	"drop": Rect2(96, 328, 240, 192), "phase": Vector2(216, 555),
	"hint": Vector2(216, 599), "count": Vector2(404, 620), "radius": 24
}
const ACTION_ICON_SIZE := 24.0
const ACTION_FONT_SIZE := 20
const ACTION_PADDING := 24
const ACTION_GAP := 8
const ACTION_PRESS_SCALE := 0.95
const PHASE_ICON_SIZE := 16.0
const PHASE_PILL_HEIGHT := 26.0
const HUD_ICON_GAP := 4.0
const TURN_TIMER_RADIUS := 20.0
const PLAYABLE_LIFT := 16.0
const DEFENSE_LIFT := 24.0
const TIMER_ICON_SIZE := 14.0
const TIMER_FONT_SIZE := 18
const TIMER_HEIGHT := 24.0
const TIMER_PADDING := 8.0
const TIMER_BASELINE := 16.0
const TOP_BET := Rect2(150, 12, 206, 60)
const TURN_ACTION_SIZE := Vector2(133, 64)
const TURN_ACTION := Rect2(LAYOUT.phase - TURN_ACTION_SIZE / 2, TURN_ACTION_SIZE)
const LIVE_CONTROLS := {
	"EXIT": Rect2(Vector2(12, 12), HEADER_BUTTON), "SOUND": Rect2(Vector2(79, 12), HEADER_BUTTON),
	"PASS": TURN_ACTION, "TAKE": TURN_ACTION,
	"UNDO": Rect2(150, 546, 132, 65)
}
const BATTLE_COLUMN_GAP := 78.0
const BATTLE_ROW_GAP := 110.0
const DISCARD_AT := Vector2(397, 421)
const ART_DENSITY := 3.0
const PROP_RIM_ANGLES := [deg_to_rad(229.0), deg_to_rad(311.0)]
const PROP_RIM_INSET := 0.85
const PROP_LEFT_LIGHT := 0.12
const PROP_RIGHT_LIGHT := 0.07
const PROP_SIZE := Vector2(64, 64)
const CHROME_TINTS := {
	"normal": Color.WHITE, "hover": Color(1.08, 1.08, 1.06),
	"pressed": Color("#e1d4bd"), "disabled": Color("#a8a998")
}
const HAND_CENTER := Vector2(216, 704)
const HAND_ARC := 9.0
const HAND_SIDE_CLEARANCE := 8.0
const HAND_TILT := 0.16
const HAND_MIN_SCALE := 1.05
const HAND_SCAN_THRESHOLD := 12.0
const HAND_SCAN_LIFT := 36.0
const DENSE_HAND := 10
const AVATAR_OFFSET := Vector2(-39, 0)
const FAN_OFFSET := Vector2(0, 37)
const TURN_RING_RADIUS := 24.0
const HAND_SCALE := 1.30
const DRAG_SCALE := 1.20
const FINGER_OFFSET := Vector2(0, 44)
const SETUP_CONTROLS := {
	"ENTRY_1": Rect2(28, 199, 120, 50), "ENTRY_2": Rect2(156, 199, 120, 50),
	"ENTRY_5": Rect2(284, 199, 120, 50),
	"NORMAL": Rect2(28, 398, 184, 50), "FAST": Rect2(220, 398, 184, 50),
	"DECK_24": Rect2(28, 648, 120, 50), "DECK_36": Rect2(156, 648, 120, 50),
	"DECK_52": Rect2(284, 648, 120, 50),
	"DEAL": Rect2(28, 780, 376, 58)
}
const END_CONTROLS := [Rect2(24, 786, 187, 64), Rect2(221, 786, 187, 64)]
const ACCOUNT_DIALOG_WIDTH := 280.0
const LOW_BALANCE_LABEL := Vector2(216, 776)
const SETUP_BALANCE := Rect2(28, 101, 376, 48)
const LIVE_TOKEN_BADGE := Rect2(16, 796, 72, 48)
const RESULT_MODAL_SIZE := Vector2(352, 328)
const HAND_COUNT_BADGE := Rect2(340, 610, 76, 32)

const LOBBY_PADDING := 16
const LOBBY_GAP := 11
const TOUCH := 65
const LOBBY_CONTROL_HEIGHT := TOUCH
const CTA_HEIGHT := 71

const ONLINE_SEAT_SIZE := Vector2(126, 54)
# Live seats and the waiting room have independent geometry.
const MATCH_SEAT_Y := 142.0
const MATCH_SEAT_HEIGHT := 88.0
const MATCH_SEAT_RADIUS := 17
const MATCH_SEAT_GAP := 10.0
const MATCH_SEAT_MAX := 98.0
const MATCH_SEAT_STEP := 132.0
const MATCH_SELF_SIZE := Vector2(118, 62)
const MATCH_FAN := Vector2(0, 55)
const MATCH_AVATAR := Vector2(0, -10)
const MATCH_SELF_AVATAR := Vector2(-30, 0)
const MATCH_FACE_SIZE := 46.0
const MATCH_ATTACK := RED_CARD
const MATCH_DEFENSE := READY_GREEN
const MATCH_HIGHLIGHT_MS := 650
const MATCH_THROW_LIFT := PLAYABLE_LIFT * 0.5
const MATCH_FLIGHT_MS := 320
const ONLINE_SEAT_ROWS := [128.0, 222.0]
const ONLINE_SEAT_GAP := 128.0
const GATHER_MS := 180
const SLIDE_MS := 280
const NEXT_PLAY_MS := 200
const GESTURE_MS := 190
const FLICK_SPEED := 540.0
const FLICK_DISTANCE := 48.0
const CONTROL_FADE := 0.14
const DEAL_STEP_MS := 42
const OPENING_MS := 2500
const DEAL_TRAVEL_MS := 350
const ONLINE_LOCAL_SEAT_Y := 628.0

# Long labels reflow with the system preference. Compact controls use a
# gentler curve to keep the icon and its caption together on narrow phones.
static var text_scale := 1.0

static func read_text_scale() -> void:
	if Engine.has_singleton("PaqonGuestIdentity"):
		var platform := Engine.get_singleton("PaqonGuestIdentity")
		text_scale = clampf(float(platform.fontScalePercent()) / 100.0, 1.0, 2.0)
		if OS.is_debug_build():
			print("Android font scale ", text_scale)

static func type_size(point: int, compact := false) -> int:
	return roundi(point * (sqrt(text_scale) if compact else text_scale))

const SHELL_MAX_WIDTH := 512
const SHELL_SPACING := 24
const SHELL_TILE_HEIGHT := 104
const SHELL_NAV_HEIGHT := 68
const SHELL_HERO_HEIGHT := 176
const SHELL_ICON_SIZE := 28
const SHELL_TITLE_SIZE := 24
const SHELL_SECTION_SIZE := 20
const SHELL_BODY_SIZE := 17
const SHELL_META_SIZE := 17

static func action_height(view: Node) -> int:
	var pixels := view.get_window().get_stretch_transform().get_scale().x
	if OS.has_feature("android"):
		pixels *= 160.0 / maxf(1.0, DisplayServer.screen_get_dpi())
	var scale := maxf(pixels, 0.01)
	return clampi(roundi(56.0 / scale), mini(60, ceili(52.0 / scale)), CTA_HEIGHT)

static func hud(active := false, radius := ThemeKit.CONTROL_RADIUS) -> StyleBoxFlat:
	var box := ThemeKit.emerald_surface(active)
	box.set_corner_radius_all(radius)
	if not active:
		box.bg_color = Color(E.bg, 0.975)
		box.border_color = E.edge if ThemeKit.themed() else HUD_EDGE
	return box

static func pearl_panel(state: String = "normal") -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = {"normal": Color("#FFFFFF"), "hover": Color("#F8FAFF"),
		"pressed": Color("#EEF2FF"), "disabled": Color("#E2E8F0")}.get(state, Color("#FFFFFF"))
	style.set_corner_radius_all(16)
	style.set_border_width_all(1)
	style.border_color = Color("#DCE2EC")
	style.shadow_color = Color(0.06, 0.09, 0.16, 0.16)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 2)
	return style

static func action_panel(state: String = "normal") -> StyleBoxFlat:
	var style := pearl_panel(state)
	style.bg_color = {"normal": Color("#4F46E5"), "hover": Color("#4F46E5"),
		"pressed": Color("#3730A3"), "disabled": Color("#4F46E5")}.get(state, Color("#4F46E5"))
	style.border_color = Color("#3730A3")
	style.shadow_color = Color(0.20, 0.20, 0.55, 0.24)
	if state == "disabled":
		style.shadow_color = Color(0.06, 0.09, 0.16, 0.10)
		style.shadow_size = 3
	return style
