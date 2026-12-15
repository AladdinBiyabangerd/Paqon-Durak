extends RefCounted

const WIDTH := 432.0
const HEIGHT := 864.0
const MAX_HEIGHT := 936.0
const VELVET_ARENA := Rect2(8, 72, 416, 562)
const VELVET_TABLE_CENTER := Vector2(200, 342)
const VELVET_TABLE_RADII := Vector2(197, 172)
const VELVET_TABLE_WOOD := Color("#43271b")
const VELVET_TABLE_RIM := Color("#b0844c")
const VELVET_TABLE_SURFACE := Color("#245348")
const VELVET_PLAYED_CARD_SCALE := 0.66
const VELVET_STOCK_SCALE := 0.79
const VELVET_STOCK_ANGLE := -0.10
const ATTACK_CARD_OFFSET := Vector2(-8, -10)
const COVER_CARD_OFFSET := Vector2(17, 21)
const INK_CARD := Color("#172b29")
const RED_CARD := Color("#9c323e")
const PAPER := Color("#fff8e9")
const PAPER_SHADE := Color("#e5d4b7")
const CARD_EDGE_DEPTH := Color("#aa8c68")
const CARD_BACK_LIGHT := Color("#3d6b61")
const CARD_BACK_SHADE := Color("#163630")
const PAPER_EDGE := Color("#d2b896")
const CARD_BACK := Color("#24504d")
const CARD_BACK_LINE := Color("#b6b68a")
const SHADOW := Color(0.02, 0.03, 0.05, 0.22)

const PALETTE := {
	"bg": Color("#0c201b"), "panel": Color("#16332a"),
	"felt": Color("#174639"), "rim": Color("#8a7851"), "ink": Color("#fff2d8"),
	"muted": Color("#c5cbb6"), "accent": Color("#f3cb81"), "press": Color("#2d2110")
}
const LAYOUT := {
	"rival_profile": Vector2(156, 108), "your_profile": Vector2(34, 614),
	"stock": Vector2(62, 399), "rival_cards": Vector2(216, 167), "play": Vector2(216, 375),
	"drop": Rect2(96, 328, 240, 192), "phase": Vector2(216, 288),
	"hint": Vector2(216, 780), "count": Vector2(404, 620), "radius": 24
}
const ACTION_ICON_SIZE := 24.0
const ACTION_FONT_SIZE := 20
const ACTION_PADDING := 24
const ACTION_GAP := 8
const ACTION_PRESS_SCALE := 0.95
const PHASE_ICON_SIZE := 16.0
const PHASE_PILL_HEIGHT := 26.0
const HUD_ICON_GAP := 4.0
const TIMER_ICON_SIZE := 14.0
const TIMER_FONT_SIZE := 13
const TIMER_HEIGHT := 24.0
const TIMER_PADDING := 8.0
const TIMER_BASELINE := 16.0
const TOP_BET := Rect2(150, 12, 132, 48)
const LIVE_CONTROLS := {
	"EXIT": Rect2(12, 12, 72, 48), "SOUND": Rect2(92, 12, 48, 48),
	"RULES": Rect2(372, 12, 48, 48), "CHAT": Rect2(368, 796, 48, 48),
	"PASS": Rect2(142, 552, 148, 48), "TAKE": Rect2(142, 552, 148, 48),
	"UNDO": Rect2(150, 550, 132, 52)
}
const BATTLE_COLUMN_GAP := 78.0
const BATTLE_ROW_GAP := 110.0
const DISCARD_AT := Vector2(370, 407)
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
const HAND_SIDE_CLEARANCE := 8.0
const HAND_TILT := 0.16
const HAND_MIN_SCALE := 0.82
const SETUP_CONTROLS := {
	"ENTRY_1": Rect2(28, 199, 120, 50), "ENTRY_2": Rect2(156, 199, 120, 50),
	"ENTRY_5": Rect2(284, 199, 120, 50),
	"PLAYERS": Rect2(28, 287, 184, 52),
	"MODE_POD": Rect2(28, 494, 184, 48), "MODE_TRANSFER": Rect2(220, 494, 184, 48),
	"THROW_RULE": Rect2(28, 550, 184, 48), "ONLINE_ENTRY": Rect2(220, 550, 184, 48),
	"ACCOUNT": Rect2(220, 287, 184, 52),
	"NORMAL": Rect2(28, 398, 184, 50), "FAST": Rect2(220, 398, 184, 50),
	"DECK_24": Rect2(28, 648, 120, 50), "DECK_36": Rect2(156, 648, 120, 50),
	"DECK_52": Rect2(284, 648, 120, 50),
	"ONLINE": Rect2(28, 712, 376, 50),
	"DEAL": Rect2(28, 780, 376, 58)
}
const END_CONTROLS := [Rect2(24, 789, 188, 51), Rect2(220, 789, 188, 51)]
const ACCOUNT_DIALOG_WIDTH := 280.0
const LOW_BALANCE_LABEL := Vector2(216, 776)
const SETUP_BALANCE := Rect2(28, 101, 376, 48)
const LIVE_TOKEN_BADGE := Rect2(16, 796, 72, 48)

const LOBBY_PADDING := 16
const LOBBY_GAP := 8
const LOBBY_WIDTH := 384
const LOBBY_CONTROL_HEIGHT := 56
const ONLINE_SEAT_SIZE := Vector2(120, 48)
const ONLINE_SEAT_ROWS := [128.0, 222.0]
const ONLINE_SEAT_GAP := 128.0
const ONLINE_TRANSFER_RECT := Rect2(224, 552, 148, 48)
const ONLINE_TAKE_RECT := Rect2(60, 552, 148, 48)
const ONLINE_LOCAL_SEAT_Y := 628.0
