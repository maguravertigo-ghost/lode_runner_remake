## Key setup overlay (CONTROLS): a dark clone of the options window that
## walks the player through rebinding the eight game actions one key at a
## time. PRESS KEY FOR : names the action, the bracket field captures a
## single key and shows its symbol; reserved keys flash [  ERROR  ] and a
## key already taken also reports KEY IS ALREADY ASSIGNED. Nothing is
## applied until CONFIRM CHANGES; DISCARD CHANGES throws the capture away.
## Both paths end with a two-second message and close the whole overlay.
class_name KeySetup_class
extends Control

signal finished

const PANEL_COLOR:Color = Color(0.32, 0.32, 0.32)
const BORDER_COLOR:Color = Color.WHITE
const ITEM_COLOR:Color = Color(0.55, 0.55, 0.55)
const HINT_COLOR:Color = Color(0.75, 0.75, 0.75)
const ERROR_COLOR:Color = Color(0.9, 0.2, 0.2)

const WIDTH_RATIO:float = 0.8
const PANEL_H:float = 152.0
const LETTER:float = 10.0
const OPEN_LOCK_SECONDS:float = 0.2
const CAPTURE_SHOW_SECONDS:float = 0.55
const BLINK_SECONDS:float = 0.12
const MESSAGE_SECONDS:float = 2.0

enum Phase { BIND, CONFIRM, MESSAGE }

var phase:int = Phase.BIND
var step:int = 0
var pending:Dictionary = {}
var status_text:String = ""
var capture_timer:float = 0.0
var blink_timer:float = 0.0
var blink_left:int = 0
var message_timer:float = 0.0
var confirm_selection:int = 0
var input_lock:float = 0.0

var title_label:PixelFont
var action_label:PixelFont
var field_label:PixelFont
var status_label:PixelFont
var confirm_labels:Array[PixelFont] = []
var message_labels:Array[PixelFont] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 4093
	# The same window box as the options it floats over.
	anchor_left = 0.5 - WIDTH_RATIO / 2.0
	anchor_right = 0.5 + WIDTH_RATIO / 2.0
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = 0.0
	offset_right = 0.0
	offset_top = -PANEL_H / 2.0
	offset_bottom = PANEL_H / 2.0
	title_label = _make_label(14.0)
	action_label = _make_label(38.0)
	field_label = _make_label(62.0)
	status_label = _make_label(86.0)
	for index:int in 2:
		confirm_labels.append(_make_label(54.0 + 24.0 * index))
	for index:int in 3:
		message_labels.append(_make_label(42.0 + 22.0 * index))
	hide()

func _make_label(y:float) -> PixelFont:
	var label:PixelFont = PixelFont.new()
	label.char_size = Vector2(LETTER, LETTER)
	label.spacing = -1
	label.horizontal_alignment = 0
	label.vertical_alignment = -1
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.anchor_left = 0.0
	label.anchor_right = 1.0
	label.anchor_top = 0.0
	label.anchor_bottom = 0.0
	label.offset_left = LETTER
	label.offset_right = -LETTER
	label.offset_top = y
	label.offset_bottom = y + LETTER
	return label

func _draw() -> void:
	var style:StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.anti_aliasing = false
	draw_style_box(style, Rect2(Vector2.ZERO, size))

func open() -> void:
	# The capture starts from the live bindings: an action that is never
	# re-bound keeps its old key in the new scheme.
	pending = G.key_scheme()
	step = 0
	phase = Phase.BIND
	status_text = ""
	capture_timer = 0.0
	blink_left = 0
	input_lock = OPEN_LOCK_SECONDS
	_refresh()
	show()

func _refresh() -> void:
	var binding:bool = phase == Phase.BIND
	title_label.visible = binding
	action_label.visible = binding
	field_label.visible = binding
	status_label.visible = binding and status_text != ""
	if binding:
		title_label.set_text("PRESS KEY FOR :", HINT_COLOR)
		action_label.set_text(G.KEY_LABELS[step], Color.WHITE)
		field_label.set_text("[  . . .  ]", Color.WHITE)
		status_label.set_text(status_text, ERROR_COLOR)
	for label:PixelFont in confirm_labels:
		label.visible = phase == Phase.CONFIRM
	if phase == Phase.CONFIRM:
		confirm_labels[0].set_text("CONFIRM CHANGES", Color.WHITE if confirm_selection == 0 else ITEM_COLOR)
		confirm_labels[1].set_text("DISCARD CHANGES", Color.WHITE if confirm_selection == 1 else ITEM_COLOR)
	for label:PixelFont in message_labels:
		label.visible = phase == Phase.MESSAGE

func _process(delta:float) -> void:
	if not visible:
		return
	if input_lock > 0.0:
		input_lock -= delta
		return
	if blink_left > 0:
		blink_timer -= delta
		if blink_timer <= 0.0:
			blink_timer = BLINK_SECONDS
			blink_left -= 1
			field_label.visible = blink_left % 2 == 0
			if blink_left == 0:
				_refresh()
	if capture_timer > 0.0:
		capture_timer -= delta
		if capture_timer <= 0.0:
			_advance()
	if phase == Phase.MESSAGE:
		message_timer -= delta
		if message_timer <= 0.0:
			hide()
			finished.emit()

func _advance() -> void:
	step += 1
	status_text = ""
	if step >= G.KEY_ACTIONS.size():
		phase = Phase.CONFIRM
		confirm_selection = 0
	_refresh()

func _input(event:InputEvent) -> void:
	if not visible or input_lock > 0.0:
		return
	if not (event is InputEventKey):
		return
	var key_event:InputEventKey = event
	if not key_event.pressed or key_event.echo:
		return
	var keycode:int = key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
	if phase == Phase.BIND and capture_timer <= 0.0 and blink_left <= 0:
		_handle_bind_key(keycode, key_event)
		get_viewport().set_input_as_handled()
	elif phase == Phase.CONFIRM:
		_handle_confirm_key(keycode)
		get_viewport().set_input_as_handled()

func _handle_bind_key(keycode:int, key_event:InputEventKey) -> void:
	# Modifier combos are not single keys: Shift+A must not register as
	# plain A. A modifier pressed alone still binds (L_SHIFT / L_CTRL).
	var is_modifier:bool = keycode == KEY_SHIFT or keycode == KEY_CTRL or keycode == KEY_ALT or keycode == KEY_META
	if not is_modifier and (key_event.shift_pressed or key_event.ctrl_pressed or key_event.alt_pressed or key_event.meta_pressed):
		return
	if G.key_is_reserved(keycode):
		_show_error("")
		return
	if _key_taken(keycode, G.KEY_ACTIONS[step]):
		_show_error("KEY IS ALREADY ASSIGNED")
		return
	pending[G.KEY_ACTIONS[step]] = {"keycode": keycode, "location": int(key_event.location)}
	status_text = ""
	field_label.set_text("[  " + G.key_display_name(keycode, int(key_event.location)) + "  ]", Color.WHITE)
	status_label.visible = false
	capture_timer = CAPTURE_SHOW_SECONDS

func _key_taken(keycode:int, except_action:String) -> bool:
	for action:String in G.KEY_ACTIONS:
		if action != except_action and int(pending.get(action, {}).get("keycode", 0)) == keycode:
			return true
	# Non-rebindable actions (select, debug keys) still hold their keys.
	for action:String in InputMap.get_actions():
		if action in G.KEY_ACTIONS or action.begins_with("ui_"):
			continue
		for event:InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey:
				var key_event:InputEventKey = event
				var bound:int = key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
				if bound == keycode:
					return true
	return false

func _show_error(message:String) -> void:
	status_text = message
	field_label.set_text("[  ERROR  ]", ERROR_COLOR)
	status_label.set_text(status_text, ERROR_COLOR)
	status_label.visible = status_text != ""
	field_label.visible = true
	blink_timer = BLINK_SECONDS
	blink_left = 6

func _handle_confirm_key(keycode:int) -> void:
	# The arrows and START always work here; the freshly bound movement
	# and start keys work too, so the new scheme navigates at once.
	var bound_up:int = int(pending.get("up", {}).get("keycode", 0))
	var bound_down:int = int(pending.get("down", {}).get("keycode", 0))
	var bound_start:int = int(pending.get("pause_game", {}).get("keycode", 0))
	var is_up:bool = keycode == KEY_UP or keycode == bound_up
	var is_down:bool = keycode == KEY_DOWN or keycode == bound_down
	var is_start:bool = keycode == KEY_ENTER or keycode == KEY_KP_ENTER or keycode == bound_start
	if is_up:
		confirm_selection = (confirm_selection + 1) % 2
		_refresh()
	elif is_down:
		confirm_selection = (confirm_selection + 1) % 2
		_refresh()
	elif is_start:
		if confirm_selection == 0:
			_apply_changes()
		else:
			_discard_changes()

func _apply_changes() -> void:
	G.key_scheme_apply(pending)
	G.key_scheme_save(pending)
	phase = Phase.MESSAGE
	message_timer = MESSAGE_SECONDS
	message_labels[0].set_text("KEY SCHEME", Color.WHITE)
	message_labels[1].set_text("WAS CHANGED", Color.WHITE)
	message_labels[2].set_text("SUCCESSFULLY!", Color.WHITE)
	_refresh()

func _discard_changes() -> void:
	phase = Phase.MESSAGE
	message_timer = MESSAGE_SECONDS
	message_labels[0].set_text("NO CHANGES", Color.WHITE)
	message_labels[1].set_text("WERE MADE", Color.WHITE)
	message_labels[2].set_text("", Color.WHITE)
	_refresh()
