class_name HudState
extends HudCard
## Small and only when it matters: health when hurt, the stance for a moment after it changes, breath
## while swimming.

const STANCE_TIME := 2.5
const BAR := Vector2(170, 14)
const STANCES := {&"ground": ["person", "Standing"], &"crouch": ["crouch", "Crouching"], &"prone": ["prone", "Lying down"],
	&"swim": ["wave", "Swimming"]}

var _icon: TextureRect
var _word: Label
var _health: ProgressBar
var _breath: ProgressBar
var _stance := &""
var _ghost := false
var _left := 0.0


func _init() -> void:
	super(Vector2(0, 1), Vector2(24, -90), Vector2(0, 1))


func _ready() -> void:
	_icon = IslandUI.icon(line, "person", IslandUI.PINK)
	_word = IslandUI.label(line, "", 24)
	line.alignment = BoxContainer.ALIGNMENT_BEGIN
	_health = _bar("heart", IslandUI.PINK, Player.FULL_HEALTH)
	_breath = _bar("breath", IslandUI.TEAL, PlayerMotion.BREATH)


func update(player: Player, bare: bool, delta: float) -> void:
	_left -= delta
	# A jump is not a new stance, and nothing is said about sitting down or getting up: that is plain to see.
	if player.stance != &"air" and (player.stance != _stance or player.ghost != _ghost):
		_left = STANCE_TIME if STANCES.has(_stance) and STANCES.has(player.stance) else 0.0
		_stance = player.stance
		_ghost = player.ghost
		var shown: Array = STANCES.get(_stance, STANCES[&"ground"])
		_word.text = "Ghost" if _ghost else shown[1]
		_icon.texture = load("res://ui/icons/%s.svg" % shown[0])
	line.visible = _ghost or _left > 0.0
	_health.value = player.health
	var hurt := not player.ghost and (player.health < Player.FULL_HEALTH or Activity.of(player.peer) != null)
	_health.get_parent().visible = hurt
	_breath.value = player.motion.breath
	var swimming := _stance == &"swim" and not player.ghost
	_breath.get_parent().visible = swimming
	set_shown(not bare and (line.visible or hurt or swimming))


func _bar(id: String, tint: Color, maximum: float) -> ProgressBar:
	var row := IslandUI.row(box)
	IslandUI.icon(row, id, tint)
	var bar := ProgressBar.new()
	bar.max_value = maximum
	bar.show_percentage = false
	bar.custom_minimum_size = BAR
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := IslandUI.THEME.get_stylebox("fill", "ProgressBar").duplicate() as StyleBoxFlat
	fill.bg_color = tint
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	return bar
