extends Node
## Every key in one place. Other code asks for the action name, never for a key.

const KEYS := {
	"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D,
	"jump": KEY_SPACE, "sprint": KEY_SHIFT, "crouch": KEY_C, "prone": KEY_Z, "lean_left": KEY_Q, "lean_right": KEY_E,
	"use": KEY_F, "get_free": KEY_P, "view": KEY_V, "emote": KEY_B, "talk": KEY_Y, "quick_chat": KEY_U, "torch": KEY_L, "handbrake": KEY_SPACE, "horn": KEY_H, "next_seat": KEY_R,
	"reload": KEY_R, "sight": KEY_T, "skin": KEY_N, "inspect": KEY_I, "grenade": KEY_G, "grenade_kind": KEY_H, "holster": KEY_X, "noise": KEY_K,
	"map": KEY_M, "journal": KEY_J, "scores": KEY_TAB, "chat": KEY_ENTER, "help": KEY_F1, "vote_yes": KEY_F2, "vote_no": KEY_F3, "menu": KEY_ESCAPE,
	"slot_1": KEY_1, "slot_2": KEY_2, "slot_3": KEY_3, "slot_4": KEY_4, "slot_5": KEY_5,
	"slot_6": KEY_6, "slot_7": KEY_7, "slot_8": KEY_8, "slot_9": KEY_9, "slot_10": KEY_0,
}
const BUTTONS := {
	"fire": MOUSE_BUTTON_LEFT, "aim": MOUSE_BUTTON_RIGHT, "next": MOUSE_BUTTON_WHEEL_DOWN, "previous": MOUSE_BUTTON_WHEEL_UP,
}

var without_mouse := false             # tests and controllers play without a captured mouse


func _enter_tree() -> void:
	for action: String in KEYS:
		var key := InputEventKey.new()
		key.physical_keycode = KEYS[action]
		_add(action, key)
	for action: String in BUTTONS:
		var button := InputEventMouseButton.new()
		button.button_index = BUTTONS[action]
		_add(action, button)


func _add(action: String, event: InputEvent) -> void:
	InputMap.add_action(action)
	InputMap.action_add_event(action, event)


## The key to show on screen, for example "F".
func key_name(action: String) -> String:
	return OS.get_keycode_string(KEYS[action]) if KEYS.has(action) else "Mouse"


## True while the player is in the game and not in a menu or typing.
func active() -> bool:
	return without_mouse or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
