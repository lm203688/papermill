extends Control
## Compile Errors: The Paper Mill - a calm sheet-cutting Shikaku puzzle.
## Screens: title, manual, ledger, game (campaign or daily), notes, detail, settings.
## All artwork is drawn in code; all audio is synthesized at runtime.

const E = preload("res://scripts/engine.gd")
const LEVELS_PATH := "res://data/levels.json"
const SAVE_PATH := "user://the_paper_mill_save.json"

const BG := Color("231812")
const BG2 := Color("2d2018")
const PANEL := Color("35251c")
const PANEL_HI := Color("473125")
const LINE := Color("74553e")
const CREAM := Color("f6ead0")
const PAPER := Color("f0e2c3")
const PAPER_HI := Color("fbf1d8")
const PAPER_DK := Color("d8c49c")
const PAPER_LINE := Color("bca983")
const INK := Color("273341")
const INK_SOFT := Color("59636d")
const GOLD := Color("e8ae58")
const GOLD_HI := Color("ffe0a0")
const BRASS := Color("bd8950")
const BRASS_DK := Color("77502e")
const RED := Color("a33f30")
const RED_HI := Color("e37761")
const SAGE := Color("9eb58d")
const MINT := Color("b7d2b2")
const TEXT := Color("f5ead5")
const MUTED := Color("c4ad96")
const DIM := Color("917b69")
const CUT_FILLS := [Color("7da5a4"), Color("d1a45f"), Color("b77f70"), Color("8c9d77"), Color("a08aaf"), Color("c79158"), Color("7f98b2")]

var data: Dictionary = {}
var lenses: Array = []
var lens_by_id: Dictionary = {}
var chapters: Array = []
var levels: Array = []
var daily: Array = []
var daily_by_key: Dictionary = {}

var font_display: Font
var font_bold: Font
var font_body: Font
var font_mono: Font

var screen := "title"
var level_index := 0
var level: Dictionary = {}
var chapter_view := 0
var is_daily := false
var daily_date := ""
var placements: Array = []
var selected_idx := -1
var placed_owner: Array = []
var turns_used := 0
var mistakes_used := 0
var history: Array = []
var solved := false
var failed := false
var run_rating := ""
var stored_rating := ""
var message := ""
var message_kind := "hint"
var codex_page := 0
var codex_detail := -1
var manual_from := "title"

var progress: Dictionary = {}
var today_override := ""
var buttons: Dictionary = {}
var cell_hits: Array = []
var tap_pulse_t := 0.0
var tap_pulse_rect: Array = []
var solved_pulse_t := 0.0
var reset_armed_t := 0.0
var clock_t := 0.0

var audio_player: AudioStreamPlayer
var streams: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_fonts()
	_load_levels()
	_load_save()
	_setup_audio()
	resized.connect(queue_redraw)
	set_process(true)
	_go_title()


func _load_fonts() -> void:
	font_display = ThemeDB.fallback_font
	font_bold = ThemeDB.fallback_font
	font_body = ThemeDB.fallback_font
	font_mono = ThemeDB.fallback_font
	var a = load("res://assets/fonts/Lato-Black.ttf")
	if a is Font:
		font_display = a
	var b = load("res://assets/fonts/Lato-Bold.ttf")
	if b is Font:
		font_bold = b
	var c = load("res://assets/fonts/Lato-Regular.ttf")
	if c is Font:
		font_body = c
	var d = load("res://assets/fonts/ShareTechMono-Regular.ttf")
	if d is Font:
		font_mono = d


func _load_levels() -> void:
	var f := FileAccess.open(LEVELS_PATH, FileAccess.READ)
	if f == null:
		push_error("levels.json missing")
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		data = parsed
		lenses = data.get("lenses", [])
		chapters = data.get("chapters", [])
		levels = data.get("levels", [])
		daily = data.get("daily", [])
		for l in lenses:
			lens_by_id[str((l as Dictionary).get("id", ""))] = l
		for d in daily:
			daily_by_key[str((d as Dictionary).get("key", ""))] = d


func _normalize_progress() -> void:
	if typeof(progress) != TYPE_DICTIONARY:
		progress = {}
	for k in ["solved", "ratings", "daily", "seen"]:
		if typeof(progress.get(k)) != TYPE_DICTIONARY:
			progress[k] = {}
	var st = progress.get("settings")
	if typeof(st) != TYPE_DICTIONARY:
		st = {}
		progress["settings"] = st
	if typeof(st.get("sound")) != TYPE_BOOL:
		st["sound"] = true
	if typeof(progress.get("current")) != TYPE_FLOAT and typeof(progress.get("current")) != TYPE_INT:
		progress["current"] = 0


func _load_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			progress = parsed
	_normalize_progress()


func _write_save() -> void:
	_normalize_progress()
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(progress))


func _sound_on() -> bool:
	var st: Dictionary = progress.get("settings", {})
	return bool(st.get("sound", true))


func _setup_audio() -> void:
	audio_player = AudioStreamPlayer.new()
	audio_player.name = "Tones"
	add_child(audio_player)
	streams["click"] = _make_wav([320.0, 420.0], 0.03, 0.18, "soft")
	streams["turn"] = _make_wav([392.0, 523.25], 0.055, 0.22, "paper")
	streams["success"] = _make_wav([392.0, 493.88, 587.33, 783.99, 987.77], 0.085, 0.24, "glass")
	streams["alarm"] = _make_wav([170.0, 125.0], 0.12, 0.25, "soft")


func _make_wav(freqs: Array, step: float, vol: float, timbre: String = "soft") -> AudioStreamWAV:
	var rate := 22050
	var total := int(float(freqs.size()) * step * rate)
	var bytes := PackedByteArray()
	bytes.resize(total * 2)
	for i in range(total):
		var t := float(i) / float(rate)
		var idx: int = min(int(t / step), freqs.size() - 1)
		var f := float(freqs[idx])
		var local := fmod(t, step) / step
		var env := (1.0 - local) * 0.8 + 0.06
		var s := sin(TAU * f * t)
		if timbre == "glass":
			s = s * 0.70 + sin(TAU * f * 2.0 * t) * 0.20 + sin(TAU * f * 3.0 * t) * 0.08
		elif timbre == "paper":
			s = s * 0.82 + sin(TAU * f * 2.0 * t) * 0.12 + sin(TAU * f * 4.0 * t) * 0.04
		else:
			s = s * 0.85 + sin(TAU * f * 2.0 * t) * 0.1
		var v := int(clamp(s * vol * env, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav


func _play(kind: String) -> void:
	if not _sound_on() or audio_player == null:
		return
	var s = streams.get(kind)
	if s is AudioStreamWAV:
		audio_player.stream = s
		audio_player.play()


func _today() -> String:
	if today_override != "":
		return today_override
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]


func _today_md() -> String:
	var t := _today()
	if t.length() >= 5:
		return t.substr(t.length() - 5)
	return "12-30"


func _today_pretty() -> String:
	var t := _today()
	if t.length() < 10:
		return t
	var months := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
	var mi: int = int(t.substr(5, 2)) - 1
	if mi < 0 or mi > 11:
		mi = 0
	return "%s %s" % [t.substr(8, 2), months[mi]]


func _process(delta: float) -> void:
	clock_t += delta
	tap_pulse_t = maxf(0.0, tap_pulse_t - delta)
	solved_pulse_t = maxf(0.0, solved_pulse_t - delta)
	if reset_armed_t > 0.0:
		reset_armed_t = maxf(0.0, reset_armed_t - delta)
	queue_redraw()


# ------------------------------------------------------------------ navigation
func _go_title() -> void:
	screen = "title"
	level = {}
	is_daily = false
	reset_armed_t = 0.0
	message = ""
	queue_redraw()


func _go_manual(from_screen: String = "title") -> void:
	manual_from = from_screen
	screen = "manual"
	queue_redraw()


func _go_ledger(chapter: int = -1) -> void:
	screen = "ledger"
	is_daily = false
	if chapter >= 0:
		chapter_view = clampi(chapter, 0, chapters.size() - 1)
	elif not level.is_empty() and level.has("chapter"):
		chapter_view = clampi(int(level.get("chapter", 0)), 0, chapters.size() - 1)
	else:
		var first_i: int = E.first_unsolved(levels, progress["solved"])
		if first_i >= 0 and first_i < levels.size():
			chapter_view = clampi(int((levels[first_i] as Dictionary).get("chapter", 0)), 0, chapters.size() - 1)
		chapter_view = clampi(chapter_view, 0, chapters.size() - 1)
	queue_redraw()


func _go_codex(page: int = 0) -> void:
	screen = "codex"
	codex_detail = -1
	codex_page = clampi(page, 0, 1)
	queue_redraw()


func _go_detail(idx: int) -> void:
	if idx < 0 or idx >= lenses.size():
		return
	codex_detail = idx
	screen = "detail"
	_play("click")
	queue_redraw()


func _go_settings() -> void:
	screen = "settings"
	reset_armed_t = 0.0
	queue_redraw()


func _lens_for(lv: Dictionary) -> Dictionary:
	var lid := str(lv.get("lens", "first"))
	var l = lens_by_id.get(lid)
	if l is Dictionary:
		return l
	return lenses[0]


func _solution_placements(lv: Dictionary) -> Array:
	var out: Array = []
	for p in lv.get("solution", []):
		var a: Array = p
		out.append([int(a[0]), int(a[1]), int(a[2]), int(a[3])])
	return out


func _refresh_owner() -> void:
	placed_owner = E.owner_grid(level, placements)


func _set_fresh() -> void:
	placements = []
	selected_idx = -1
	turns_used = 0
	mistakes_used = 0
	history = []
	solved = false
	failed = false
	run_rating = ""
	message = ""
	message_kind = "hint"
	tap_pulse_t = 0.0
	tap_pulse_rect = []
	solved_pulse_t = 0.0
	_refresh_owner()


func _load_solved_view() -> void:
	placements = _solution_placements(level)
	selected_idx = -1
	history = []
	var par: int = int(level.get("par", 1))
	if stored_rating == E.RATING_CLEAN:
		turns_used = par
	elif stored_rating == E.RATING_STEADY:
		turns_used = par + 2
	elif stored_rating == E.RATING_LATE:
		turns_used = par + 5
	else:
		turns_used = par
	solved = true
	failed = false
	mistakes_used = 0
	run_rating = stored_rating
	message = ""
	message_kind = "hint"
	tap_pulse_t = 0.0
	tap_pulse_rect = []
	solved_pulse_t = 0.8
	_refresh_owner()


func _start_level(idx: int, fresh: bool = false) -> void:
	if idx < 0 or idx >= levels.size():
		return
	level_index = idx
	level = levels[idx]
	is_daily = false
	stored_rating = str(progress["ratings"].get(str(int(level.get("id", idx))), ""))
	var already: bool = bool(progress["solved"].get(str(int(level.get("id", idx))), false))
	if already and not fresh:
		_load_solved_view()
	else:
		_set_fresh()
	screen = "game"
	chapter_view = clampi(int(level.get("chapter", 0)), 0, chapters.size() - 1)
	progress["current"] = idx
	_write_save()
	_play("click")
	queue_redraw()


func _start_daily() -> void:
	daily_date = _today()
	var key := _today_md()
	var lv = daily_by_key.get(key)
	if lv == null and daily.size() > 0:
		lv = daily[0]
	if lv == null:
		return
	level = lv
	is_daily = true
	var done := str(progress["daily"].get(daily_date, ""))
	stored_rating = done
	if done == E.RATING_CLEAN or done == E.RATING_STEADY or done == E.RATING_LATE:
		_load_solved_view()
	else:
		_set_fresh()
	run_rating = stored_rating
	screen = "game"
	_play("click")
	queue_redraw()


# ------------------------------------------------------------------ gameplay
func _lens() -> Dictionary:
	return _lens_for(level)


func _cell_rc(idx: int) -> Array:
	var n := int(level.get("size", 4))
	return [idx / n, idx % n]


func _tap_at(idx: int) -> void:
	if level.is_empty() or solved or failed:
		return
	var n := int(level.get("size", 4))
	var rc := _cell_rc(idx)
	var r: int = int(rc[0])
	var c: int = int(rc[1])
	if selected_idx < 0:
		selected_idx = idx
		message = "CORNER SET. TAP THE OPPOSITE CORNER OF THE PANEL."
		message_kind = "info"
		_play("click")
		queue_redraw()
		return
	if selected_idx == idx:
		var own_here: int = int(placed_owner[idx]) if placed_owner.size() == n * n else -1
		if E.stamp_at(level, r, c) == 1 and own_here < 0:
			# A one-square panel is cut by tapping its lone stamp twice.
			pass
		else:
			selected_idx = -1
			message = "CORNER CLEARED."
			message_kind = "hint"
			_play("click")
			queue_redraw()
			return
	var src := _cell_rc(selected_idx)
	var check: Dictionary = E.validate_rect(level, placements, int(src[0]), int(src[1]), r, c)
	var budget: int = int(level.get("budget", int(level.get("par", 1)) + 8))
	turns_used += 1
	if not bool(check["ok"]):
		mistakes_used += 1
		_refresh_owner()
		if turns_used >= budget:
			failed = true
			message = "CUTS SPENT. UNDO A PANEL OR RESTART."
			message_kind = "warn"
		else:
			message = "NO CUT: %s. CUT %d OF %d USED." % [str(check["reason"]), turns_used, budget]
			message_kind = "warn"
		_play("alarm")
		queue_redraw()
		return
	history.append({"placements": placements.duplicate(true), "turns": turns_used - 1})
	var rect: Array = check["rect"]
	placements.append(rect)
	selected_idx = -1
	tap_pulse_t = 0.36
	tap_pulse_rect = rect.duplicate()
	_refresh_owner()
	if E.is_complete(level, placements):
		_on_solved()
		return
	var par: int = int(level.get("par", 1))
	if turns_used >= budget:
		failed = true
		message = "CUTS SPENT. UNDO A PANEL OR RESTART."
		message_kind = "warn"
		_play("alarm")
	else:
		message = "CUT %d: %d OF %d PANELS PLACED. PAR %d." % [turns_used, placements.size(), par, par]
		message_kind = "info"
		_play("turn")
	queue_redraw()


func _on_solved() -> void:
	solved = true
	failed = false
	selected_idx = -1
	var par: int = int(level.get("par", 1))
	var r: String = E.rating_for(turns_used, par)
	run_rating = r
	var lid := str(level.get("lens", "first"))
	progress["seen"][lid] = true
	if is_daily:
		var old_d := str(progress["daily"].get(daily_date, ""))
		if E.rating_rank(r) >= E.rating_rank(old_d):
			progress["daily"][daily_date] = r
			stored_rating = r
		else:
			stored_rating = old_d
	else:
		var key := str(int(level.get("id", level_index)))
		progress["solved"][key] = true
		var old := str(progress["ratings"].get(key, ""))
		if E.rating_rank(r) >= E.rating_rank(old):
			progress["ratings"][key] = r
			stored_rating = r
		else:
			stored_rating = old
	_write_save()
	solved_pulse_t = 0.9
	_play("success")
	queue_redraw()


func _undo() -> void:
	if level.is_empty() or solved:
		return
	if history.is_empty():
		message = "NOTHING TO UNDO."
		message_kind = "hint"
		_play("alarm")
		queue_redraw()
		return
	var snap: Dictionary = history.pop_back()
	placements = snap["placements"]
	turns_used = maxi(0, turns_used - 1)
	selected_idx = -1
	failed = false
	run_rating = ""
	message = "LAST CUT LIFTED."
	message_kind = "hint"
	tap_pulse_t = 0.0
	tap_pulse_rect = []
	_refresh_owner()
	_play("click")
	queue_redraw()


func _restart() -> void:
	if level.is_empty():
		return
	_set_fresh()
	message = "FRESH SHEET."
	message_kind = "hint"
	_play("click")
	queue_redraw()


func _on_button(id: String) -> void:
	if id == "begin":
		_start_level(E.first_unsolved(levels, progress["solved"]))
	elif id == "continue":
		_start_level(E.first_unsolved_in_chapter(levels, progress["solved"], chapter_view))
	elif id == "manual":
		_go_manual("title")
	elif id == "manual_ledger":
		_go_manual("ledger")
	elif id == "manual_game":
		_go_manual("game")
	elif id == "manual_back":
		if manual_from == "ledger":
			_go_ledger()
		elif manual_from == "game":
			screen = "game"
			queue_redraw()
		else:
			_go_title()
	elif id == "manual_start":
		_start_level(E.first_unsolved(levels, progress["solved"]))
	elif id == "title" or id == "to_title":
		_go_title()
	elif id == "ledger" or id == "to_ledger":
		_go_ledger()
	elif id == "daily":
		_start_daily()
	elif id == "codex":
		_go_codex(0)
	elif id == "settings":
		_go_settings()
	elif id == "ch_prev":
		chapter_view = clampi(chapter_view - 1, 0, chapters.size() - 1)
		_play("click")
	elif id == "ch_next":
		chapter_view = clampi(chapter_view + 1, 0, chapters.size() - 1)
		_play("click")
	elif id.begins_with("lvl:"):
		_start_level(int(id.substr(4)))
	elif id == "undo":
		_undo()
	elif id == "restart":
		_restart()
	elif id == "replay":
		_restart()
	elif id == "next":
		if is_daily:
			_go_title()
		elif level_index + 1 < levels.size():
			_start_level(level_index + 1)
		else:
			_go_ledger()
	elif id == "codex_prev":
		codex_page = clampi(codex_page - 1, 0, 1)
		_play("click")
	elif id == "codex_next":
		codex_page = clampi(codex_page + 1, 0, 1)
		_play("click")
	elif id.begins_with("lens:"):
		var si := int(id.substr(5))
		if si >= 0 and si < lenses.size():
			var lid := str((lenses[si] as Dictionary).get("id", ""))
			if bool(progress["seen"].get(lid, false)):
				_go_detail(si)
	elif id == "detail_back" or id == "detail_back2":
		_go_codex(codex_page)
	elif id == "back_settings":
		_go_title()
	elif id == "pass_done":
		if is_daily:
			_go_title()
		else:
			_go_ledger()
	elif id == "sound":
		progress["settings"]["sound"] = not _sound_on()
		_write_save()
		if _sound_on():
			_play("click")
	elif id == "erase":
		if reset_armed_t > 0.0:
			progress = {"solved": {}, "ratings": {}, "daily": {}, "seen": {},
				"settings": {"sound": true}, "current": 0}
			_write_save()
			reset_armed_t = 0.0
			_go_title()
		else:
			reset_armed_t = 3.0
			_play("alarm")
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer_down(event.position)
		accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		_pointer_down(event.position)
		accept_event()


func _pointer_down(pos: Vector2) -> void:
	for id in buttons.keys():
		var r: Rect2 = buttons[id]
		if r.has_point(pos):
			_on_button(str(id))
			return
	if screen == "game" and not level.is_empty() and not solved and not failed:
		for hit in cell_hits:
			var cr: Rect2 = hit["rect"]
			if cr.has_point(pos):
				_tap_at(int(hit["idx"]))
				return


# ------------------------------------------------------------------ drawing helpers
func _panel(rect: Rect2, fill: Color = PANEL, border: Color = LINE, border_w: float = 1.0) -> void:
	draw_rect(rect, fill, true)
	if border_w > 0.0:
		draw_rect(rect, border, false, border_w)


func _button(id: String, rect: Rect2, label: String, style: String = "secondary", fsize: int = 11, mono: bool = true) -> void:
	buttons[id] = rect
	var f: Font = font_mono if mono else font_bold
	var fill := PANEL_HI
	var border := LINE
	var fg := CREAM
	if style == "primary":
		fill = GOLD
		border = GOLD_HI
		fg = Color("28190c")
	elif style == "copper":
		fill = Color("8a5a33")
		border = BRASS
		fg = CREAM
	elif style == "ghost":
		fill = Color(PANEL, 0.55)
		border = Color(LINE, 0.7)
		fg = MUTED
	elif style == "danger":
		fill = RED
		border = RED_HI
		fg = CREAM
	elif style == "small":
		fill = PANEL_HI
		border = LINE
		fg = MINT
	draw_rect(Rect2(rect.position.x + 1.5, rect.position.y + 2.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.32), true)
	draw_rect(rect, fill, true)
	if style != "primary" and style != "danger":
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 1.0), Color(border, 0.9), true)
		draw_rect(Rect2(rect.position.x, rect.position.y + rect.size.y - 1.0, rect.size.x, 1.0), Color(border, 0.55), true)
	draw_rect(rect, border, false, 1.0)
	if rect.size.x >= 120.0 and style != "ghost":
		draw_circle(Vector2(rect.position.x + 8.0, rect.position.y + rect.size.y * 0.5), 1.6, Color(border, 0.9))
		draw_circle(Vector2(rect.position.x + rect.size.x - 8.0, rect.position.y + rect.size.y * 0.5), 1.6, Color(border, 0.9))
	var baseline := rect.position.y + rect.size.y * 0.5 + float(fsize) * 0.34
	draw_string(f, Vector2(rect.position.x, baseline), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fsize, fg)


func _draw_bg(w: float, h: float) -> void:
	draw_rect(Rect2(0, 0, w, h), BG, true)
	draw_circle(Vector2(w * 0.86, h * 0.08), minf(w, h) * 0.62, Color(BRASS, 0.065))
	draw_circle(Vector2(w * 0.10, h * 0.90), minf(w, h) * 0.55, Color(RED, 0.050))
	# Ledger columns on a dark work desk.
	var cols := 12
	for i in range(cols + 1):
		var xx := w * float(i) / float(cols)
		draw_line(Vector2(xx, 0), Vector2(xx, h), Color(BRASS, 0.028 if i % 2 == 0 else 0.015), 1.0)
	var rows := 20
	for i in range(rows + 1):
		var yy := h * float(i) / float(rows)
		draw_line(Vector2(0, yy), Vector2(w, yy), Color(BRASS, 0.026 if i % 2 == 0 else 0.013), 1.0)
	# Faint warm window light across the desk.
	draw_line(Vector2(w * 0.82, 0), Vector2(w * 0.36, h * 0.64), Color(GOLD_HI, 0.020), 38.0, true)
	draw_line(Vector2(w * 0.96, 0), Vector2(w * 0.50, h * 0.60), Color(GOLD_HI, 0.016), 18.0, true)
	draw_rect(Rect2(0, 0, w, 8), Color(0, 0, 0, 0.30), true)
	draw_rect(Rect2(0, h - 10, w, 10), Color(0, 0, 0, 0.34), true)


func _wrap_lines(text: String, font: Font, fsize: int, max_w: float) -> Array:
	var words := text.split(" ", false)
	var lines: Array = []
	var cur := ""
	for wd in words:
		var word := str(wd)
		var trial := word if cur == "" else cur + " " + word
		if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_w and cur != "":
			lines.append(cur)
			cur = word
		else:
			cur = trial
	if cur != "":
		lines.append(cur)
	if lines.is_empty():
		lines.append("")
	return lines


func _draw_wrapped(text: String, pos: Vector2, font: Font, fsize: int, color: Color, max_w: float, line_h: float) -> float:
	var lines: Array = _wrap_lines(text, font, fsize, max_w)
	for i in range(lines.size()):
		draw_string(font, Vector2(pos.x, pos.y + float(i) * line_h), str(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, max_w, fsize, color)
	return float(lines.size()) * line_h


func _draw_header(w: float, title: String, sub: String = "", size: int = 22) -> void:
	draw_string(font_display, Vector2(0, 44.0), title, HORIZONTAL_ALIGNMENT_CENTER, w, size, GOLD)
	if sub != "":
		draw_string(font_mono, Vector2(0, 61.0), sub, HORIZONTAL_ALIGNMENT_CENTER, w, 8, MUTED)


func _draw_small_back(id: String, label: String, x: float, y: float) -> void:
	_button(id, Rect2(x, y, 78.0, 28.0), label, "small", 9, true)


func _rot(center: Vector2, x: float, y: float, ang: float) -> Vector2:
	return center + Vector2(x * cos(ang) - y * sin(ang), x * sin(ang) + y * cos(ang))


func _draw_stamp(cx: float, cy: float, s: float, number: int, color: Color, ring_only: bool = false) -> void:
	draw_arc(Vector2(cx, cy), s * 0.46, 0.0, TAU, 24, color, maxf(1.0, s * 0.055), true)
	draw_arc(Vector2(cx, cy), s * 0.37, 0.0, TAU, 20, Color(color, 0.55), maxf(0.7, s * 0.025), true)
	if not ring_only:
		var txt := str(number)
		var fs: int = int(s * (0.58 if txt.length() == 1 else 0.48))
		draw_string(font_bold, Vector2(cx - s * 0.5, cy + float(fs) * 0.35), txt, HORIZONTAL_ALIGNMENT_CENTER, s, fs, color)


func _draw_note_emblem(l: Dictionary, r: Rect2, seen: bool) -> void:
	draw_rect(r, Color("20150f") if seen else Color("1a120e"), true)
	draw_rect(r, Color(LINE, 0.8) if seen else Color(LINE, 0.42), false, 1.0)
	if not seen:
		var cc := r.get_center()
		draw_arc(cc, minf(r.size.x, r.size.y) * 0.25, 0.0, TAU, 20, Color(DIM, 0.55), 1.3, true)
		draw_line(cc + Vector2(-9, 9), cc + Vector2(9, -9), Color(DIM, 0.5), 1.8, true)
		return
	var pad: float = minf(r.size.x, r.size.y) * 0.16
	var sheet := Rect2(r.position.x + pad, r.position.y + pad, r.size.x - pad * 2.0, r.size.y - pad * 2.0)
	draw_rect(Rect2(sheet.position.x + 2.0, sheet.position.y + 2.5, sheet.size.x, sheet.size.y), Color(0, 0, 0, 0.35), true)
	draw_rect(sheet, PAPER, true)
	draw_rect(sheet, Color(INK, 0.75), false, 1.0)
	var tag := str(l.get("tag", ""))
	var inner := Rect2(sheet.position.x + 4.0, sheet.position.y + 4.0, sheet.size.x - 8.0, sheet.size.y - 8.0)
	# Small schematic cuts vary by note tag.
	var cw := inner.size.x
	var chh := inner.size.y
	var rects: Array = [
		[0.0, 0.0, 0.42, 1.0],
		[0.42, 0.0, 0.58, 0.48],
		[0.42, 0.48, 0.34, 0.52],
		[0.76, 0.48, 0.24, 0.52],
	]
	if tag == "PAIR":
		rects = [[0.0, 0.0, 0.5, 0.55], [0.5, 0.0, 0.5, 0.55], [0.0, 0.55, 1.0, 0.45]]
	elif tag == "LINE":
		rects = [[0.0, 0.0, 1.0, 0.32], [0.0, 0.32, 0.48, 0.68], [0.48, 0.32, 0.52, 0.68]]
	elif tag == "EDGE":
		rects = [[0.0, 0.0, 0.38, 0.5], [0.38, 0.0, 0.62, 0.5], [0.0, 0.5, 0.38, 0.5], [0.38, 0.5, 0.62, 0.5]]
	elif tag == "RIDGE":
		rects = [[0.0, 0.0, 0.5, 0.36], [0.5, 0.0, 0.5, 0.62], [0.0, 0.36, 0.5, 0.64], [0.5, 0.62, 0.5, 0.38]]
	elif tag == "RETURN":
		rects = [[0.0, 0.0, 0.34, 1.0], [0.34, 0.0, 0.66, 0.46], [0.34, 0.46, 0.36, 0.54], [0.70, 0.46, 0.30, 0.54]]
	elif tag == "EVENING":
		rects = [[0.0, 0.0, 1.0, 0.42], [0.0, 0.42, 0.55, 0.58], [0.55, 0.42, 0.45, 0.58]]
	elif tag == "CROWN":
		rects = [[0.0, 0.0, 0.34, 0.34], [0.34, 0.0, 0.33, 0.34], [0.67, 0.0, 0.33, 0.34],
			[0.0, 0.34, 0.5, 0.66], [0.5, 0.34, 0.5, 0.32], [0.5, 0.66, 0.5, 0.34]]
	for i in range(rects.size()):
		var rr: Array = rects[i]
		var q := Rect2(inner.position.x + cw * float(rr[0]) + 0.7, inner.position.y + chh * float(rr[1]) + 0.7,
			cw * float(rr[2]) - 1.4, chh * float(rr[3]) - 1.4)
		var col: Color = CUT_FILLS[i % CUT_FILLS.size()]
		draw_rect(q, Color(col, 0.55), true)
		draw_rect(q, Color(INK, 0.72), false, 0.9)
		if i % 2 == 0:
			draw_circle(q.get_center(), maxf(1.2, q.size.x * 0.11), Color(RED, 0.80))
	draw_circle(Vector2(sheet.end.x - 4.0, sheet.end.y - 4.0), minf(sheet.size.x, sheet.size.y) * 0.15, Color(RED, 0.88))


# ------------------------------------------------------------------ main draw
func _draw() -> void:
	buttons.clear()
	cell_hits.clear()
	var w := size.x
	var h := size.y
	if screen == "title":
		_draw_title(w, h)
	elif screen == "manual":
		_draw_manual(w, h)
	elif screen == "ledger":
		_draw_ledger(w, h)
	elif screen == "game":
		_draw_game(w, h)
	elif screen == "codex":
		_draw_codex(w, h)
	elif screen == "detail":
		_draw_detail(w, h)
	elif screen == "settings":
		_draw_settings(w, h)


# ------------------------------------------------------------------ title
func _draw_mill_illustration(cx: float, cy: float, radius: float) -> void:
	draw_circle(Vector2(cx + 3.0, cy + 5.0), radius + 7.0, Color(0, 0, 0, 0.40))
	draw_circle(Vector2(cx, cy), radius + 6.0, BRASS_DK)
	draw_circle(Vector2(cx, cy), radius + 2.0, BRASS)
	draw_arc(Vector2(cx, cy), radius + 4.5, 0.0, TAU, 48, GOLD_HI, 1.2, true)
	draw_circle(Vector2(cx, cy), radius - 3.0, Color("261810"))
	draw_circle(Vector2(cx - radius * 0.18, cy - radius * 0.20), radius * 0.92, Color("312117"))
	var ang := -0.12
	var sheet_w := radius * 1.14
	var sheet_h := radius * 1.34
	var ctr := Vector2(cx - radius * 0.04, cy + radius * 0.02)
	var corners: Array = [
		_rot(ctr, -sheet_w * 0.5, -sheet_h * 0.5, ang),
		_rot(ctr, sheet_w * 0.40, -sheet_h * 0.5, ang),
		_rot(ctr, sheet_w * 0.5, -sheet_h * 0.40, ang),
		_rot(ctr, sheet_w * 0.5, sheet_h * 0.5, ang),
		_rot(ctr, -sheet_w * 0.5, sheet_h * 0.5, ang),
	]
	var shadow: Array = []
	for q in corners:
		var v: Vector2 = q
		shadow.append(v + Vector2(4.0, 5.0))
	draw_colored_polygon(PackedVector2Array(shadow), Color(0, 0, 0, 0.38))
	draw_colored_polygon(PackedVector2Array(corners), PAPER)
	# Folded top-right corner.
	var fold := PackedVector2Array([
		_rot(ctr, sheet_w * 0.40, -sheet_h * 0.5, ang),
		_rot(ctr, sheet_w * 0.40, -sheet_h * 0.40, ang),
		_rot(ctr, sheet_w * 0.5, -sheet_h * 0.40, ang),
	])
	draw_colored_polygon(fold, PAPER_DK)
	draw_line(fold[0], fold[1], Color(INK, 0.50), 1.0, true)
	draw_line(fold[1], fold[2], Color(INK, 0.50), 1.0, true)
	# Grid and cut panels on the sheet.
	var gx0 := -sheet_w * 0.40
	var gy0 := -sheet_h * 0.42
	var gw := sheet_w * 0.80
	var gh := sheet_h * 0.84
	for k in range(5):
		var t := float(k) / 4.0
		draw_line(_rot(ctr, gx0 + gw * t, gy0, ang), _rot(ctr, gx0 + gw * t, gy0 + gh, ang), Color(INK, 0.28), 1.0, true)
		draw_line(_rot(ctr, gx0, gy0 + gh * t, ang), _rot(ctr, gx0 + gw, gy0 + gh * t, ang), Color(INK, 0.28), 1.0, true)
	var panels: Array = [
		[0.0, 0.0, 0.34, 0.52, Color("7da5a4")],
		[0.34, 0.0, 0.66, 0.26, Color("d1a45f")],
		[0.34, 0.26, 0.38, 0.48, Color("b77f70")],
		[0.72, 0.26, 0.28, 0.74, Color("8c9d77")],
		[0.0, 0.52, 0.34, 0.48, Color("a08aaf")],
		[0.34, 0.74, 0.38, 0.26, Color("c79158")],
	]
	for i in range(panels.size()):
		var pp: Array = panels[i]
		var a := _rot(ctr, gx0 + gw * float(pp[0]) + 1.5, gy0 + gh * float(pp[1]) + 1.5, ang)
		var b := _rot(ctr, gx0 + gw * (float(pp[0]) + float(pp[2])) - 1.5, gy0 + gh * float(pp[1]) + 1.5, ang)
		var c := _rot(ctr, gx0 + gw * (float(pp[0]) + float(pp[2])) - 1.5, gy0 + gh * (float(pp[1]) + float(pp[3])) - 1.5, ang)
		var d := _rot(ctr, gx0 + gw * float(pp[0]) + 1.5, gy0 + gh * (float(pp[1]) + float(pp[3])) - 1.5, ang)
		draw_colored_polygon(PackedVector2Array([a, b, c, d]), Color(pp[4], 0.62))
		draw_polyline(PackedVector2Array([a, b, c, d, a]), Color(INK, 0.75), 1.5, true)
		var mc := _rot(ctr, gx0 + gw * (float(pp[0]) + float(pp[2]) * 0.5), gy0 + gh * (float(pp[1]) + float(pp[3]) * 0.5), ang)
		_draw_stamp(mc.x, mc.y, radius * 0.25, [4, 4, 2, 6, 3, 2][i], Color(RED, 0.88))
	# Wax seal near the lower right.
	var seal := Vector2(cx + radius * 0.46, cy + radius * 0.46)
	draw_circle(seal + Vector2(1.5, 2.0), radius * 0.20, Color(0, 0, 0, 0.30))
	draw_circle(seal, radius * 0.19, RED)
	draw_arc(seal, radius * 0.13, 0.0, TAU, 20, Color(GOLD_HI, 0.70), 1.2, true)
	draw_circle(seal, radius * 0.035, Color(GOLD_HI, 0.90))
	for k in range(20):
		var aa := float(k) * TAU / 20.0
		draw_circle(Vector2(cx, cy) + Vector2(cos(aa), sin(aa)) * (radius + 3.0), 1.6, Color(GOLD_HI, 0.80 if k % 5 == 0 else 0.32))


func _draw_title(w: float, h: float) -> void:
	_draw_bg(w, h)
	var oy := maxf(0.0, (h - 640.0) * 0.22)
	draw_string(font_mono, Vector2(0, 30.0 + oy), "COMPILE ERRORS  /  VOLUME II", HORIZONTAL_ALIGNMENT_CENTER, w, 9, MINT)
	draw_string(font_display, Vector2(0, 80.0 + oy), "THE PAPER MILL", HORIZONTAL_ALIGNMENT_CENTER, w, 32, GOLD)
	draw_string(font_mono, Vector2(0, 102.0 + oy), "NINETY SHEETS. ONE STAMP PER PANEL.", HORIZONTAL_ALIGNMENT_CENTER, w, 9, MUTED)
	draw_string(font_body, Vector2(24.0, 120.0 + oy), "Cut every sheet into exact panels.", HORIZONTAL_ALIGNMENT_CENTER, w - 48.0, 10, Color(CREAM, 0.86))
	draw_string(font_body, Vector2(24.0, 134.0 + oy), "One stamp inside each. No gaps, no overlaps.", HORIZONTAL_ALIGNMENT_CENTER, w - 48.0, 10, Color(CREAM, 0.86))
	_draw_mill_illustration(w * 0.5, 224.0 + oy, minf(82.0, w * 0.235))
	var solved_n: int = E.count_solved(levels, progress["solved"])
	var seen_n := 0
	for l in lenses:
		if bool(progress["seen"].get(str((l as Dictionary).get("id", "")), false)):
			seen_n += 1
	draw_string(font_mono, Vector2(0, 336.0 + oy), "SHEETS %d / 90    NOTES %d / 8" % [solved_n, seen_n], HORIZONTAL_ALIGNMENT_CENTER, w, 10, GOLD_HI)
	var bw := minf(w - 72.0, 280.0)
	var bx := (w - bw) * 0.5
	var begin_label := "BEGIN" if solved_n == 0 else "CONTINUE"
	_button("begin", Rect2(bx, 352.0 + oy, bw, 42.0), begin_label, "primary", 14, true)
	_button("daily", Rect2(bx, 402.0 + oy, bw, 34.0), "DAILY SHEET  /  " + _today_pretty(), "copper", 10, true)
	_button("codex", Rect2(bx, 442.0 + oy, bw, 32.0), "MILL NOTES", "secondary", 10, true)
	_button("manual", Rect2(bx, 480.0 + oy, bw, 32.0), "HOW TO PLAY", "secondary", 10, true)
	_button("settings", Rect2(bx, 518.0 + oy, bw, 32.0), "SETTINGS", "secondary", 10, true)
	draw_string(font_mono, Vector2(0, h - 22.0), "OFFLINE  /  NO ADS  /  NO ACCOUNTS  /  NO IAP", HORIZONTAL_ALIGNMENT_CENTER, w, 8, DIM)


# ------------------------------------------------------------------ manual
func _draw_legend_chip(pos: Vector2, kind: String, label: String, fsize: int = 8) -> void:
	var sz := 16.0
	var r := Rect2(pos.x, pos.y - 13.0, sz, sz)
	if kind == "stamp":
		draw_rect(r, PAPER, true)
		draw_rect(r, Color(INK, 0.65), false, 0.8)
		_draw_stamp(r.get_center().x, r.get_center().y, sz * 0.90, 4, RED)
	elif kind == "panel":
		draw_rect(r, PAPER, true)
		draw_rect(Rect2(r.position.x + 1.5, r.position.y + 1.5, sz - 3.0, sz - 3.0), Color(CUT_FILLS[0], 0.62), true)
		draw_rect(Rect2(r.position.x + 1.5, r.position.y + 1.5, sz - 3.0, sz - 3.0), Color(INK, 0.9), false, 1.2)
	elif kind == "sheet":
		draw_rect(r, PAPER, true)
		draw_rect(r, Color(INK, 0.75), false, 1.0)
		draw_line(Vector2(r.position.x + sz * 0.5, r.position.y + 2.0), Vector2(r.position.x + sz * 0.5, r.position.y + sz - 2.0), Color(INK, 0.35), 0.8, true)
	elif kind == "refused":
		draw_rect(r, PAPER, true)
		draw_rect(r, RED_HI, false, 1.7)
		draw_line(Vector2(r.position.x + 3.0, r.position.y + 3.0), Vector2(r.position.x + sz - 3.0, r.position.y + sz - 3.0), RED_HI, 1.8, true)
	else:
		draw_rect(r, PAPER, true)
		draw_rect(r, Color(LINE, 0.9), false, 1.0)
	draw_string(font_mono, Vector2(pos.x + sz + 5.0, pos.y), label, HORIZONTAL_ALIGNMENT_LEFT, 120.0, fsize, MUTED)


func _draw_manual(w: float, h: float) -> void:
	_draw_bg(w, h)
	_draw_small_back("manual_back", "< BACK", 10.0, 12.0)
	draw_string(font_display, Vector2(88.0, 34.0), "HOW TO PLAY", HORIZONTAL_ALIGNMENT_LEFT, w - 98.0, 20, GOLD)
	draw_string(font_mono, Vector2(88.0, 50.0), "FIVE RULES AT THE CUTTING TABLE", HORIZONTAL_ALIGNMENT_LEFT, w - 98.0, 8, MUTED)
	var card := Rect2(12.0, 66.0, w - 24.0, h - 146.0)
	_panel(card, Color(PANEL, 0.92), LINE, 1.0)
	draw_rect(Rect2(card.position.x + 1, card.position.y + 1, card.size.x - 2, 3), Color(BRASS, 0.52), true)
	var x0 := card.position.x + 14.0
	var y := card.position.y + 26.0
	var tw := card.size.x - 28.0
	draw_string(font_mono, Vector2(x0, y), "01", HORIZONTAL_ALIGNMENT_LEFT, 24, 10, BRASS)
	y = _draw_wrapped("A SHEET IS A GRID OF SQUARES WITH A FEW STAMPED NUMBERS. YOUR TASK IS TO CUT THE WHOLE SHEET INTO RECTANGULAR PANELS.", Vector2(x0 + 26.0, y), font_bold, 9, TEXT, tw - 26.0, 13.0) + y + 2.0
	y += 6.0
	_draw_legend_chip(Vector2(x0, y), "stamp", "STAMP", 8)
	_draw_legend_chip(Vector2(x0 + tw * 0.25, y), "panel", "PANEL", 8)
	_draw_legend_chip(Vector2(x0 + tw * 0.50, y), "sheet", "SHEET", 8)
	_draw_legend_chip(Vector2(x0 + tw * 0.74, y), "refused", "REFUSED", 8)
	y += 22.0
	draw_string(font_mono, Vector2(x0, y), "02", HORIZONTAL_ALIGNMENT_LEFT, 24, 10, BRASS)
	y = _draw_wrapped("EACH PANEL CONTAINS EXACTLY ONE STAMP. THE NUMBER IS THE PANEL'S AREA: WIDTH TIMES HEIGHT. A PANEL MAY NOT COVER TWO STAMPS, AND EVERY PANEL IS A RECTANGLE.", Vector2(x0 + 26.0, y), font_bold, 9, TEXT, tw - 26.0, 13.0) + y + 2.0
	y += 8.0
	draw_string(font_mono, Vector2(x0, y), "03", HORIZONTAL_ALIGNMENT_LEFT, 24, 10, BRASS)
	y = _draw_wrapped("TO CUT A PANEL, TAP ONE CORNER CELL AND THEN THE OPPOSITE CORNER. FOR A ONE-SQUARE PANEL, TAP ITS LONE STAMP TWICE. TAP ANOTHER SELECTED CELL AGAIN TO CLEAR A CORNER.", Vector2(x0 + 26.0, y), font_bold, 9, TEXT, tw - 26.0, 13.0) + y + 2.0
	y += 8.0
	draw_string(font_mono, Vector2(x0, y), "04", HORIZONTAL_ALIGNMENT_LEFT, 24, 10, BRASS)
	y = _draw_wrapped("THE SHEET IS FINISHED WHEN EVERY SQUARE IS COVERED BY LEGAL PANELS, WITH NO GAPS AND NO OVERLAPS. EVERY SHEET HAS EXACTLY ONE COMPLETE PARTITION.", Vector2(x0 + 26.0, y), font_bold, 9, TEXT, tw - 26.0, 13.0) + y + 2.0
	y += 8.0
	draw_string(font_mono, Vector2(x0, y), "05", HORIZONTAL_ALIGNMENT_LEFT, 24, 10, BRASS)
	y = _draw_wrapped("EACH ATTEMPTED CUT COSTS ONE TURN. PLACE EVERY PANEL AT PAR FOR A CLEAN CUT; UP TO FOUR EXTRA TURNS STILL EARN A STEADY CUT. UNDO LIFTS THE LAST PANEL AND ITS TURN, BUT A REFUSED CUT STILL COUNTS. THE BUDGET IS PAR PLUS EIGHT.", Vector2(x0 + 26.0, y), font_bold, 9, TEXT, tw - 26.0, 13.0) + y + 2.0
	draw_string(font_mono, Vector2(x0, card.position.y + card.size.y - 32.0), "UNDO LIFTS THE LAST CUT. RESTART RETURNS TO THE FRESH SHEET.", HORIZONTAL_ALIGNMENT_LEFT, tw, 8, MINT)
	var bw := minf(w - 72.0, 260.0)
	var bx := (w - bw) * 0.5
	_button("manual_start", Rect2(bx, h - 68.0, bw, 38.0), "ENTER THE MILL", "primary", 12, true)


# ------------------------------------------------------------------ ledger
func _draw_ledger(w: float, h: float) -> void:
	_draw_bg(w, h)
	_draw_header(w, "THE SHEET LEDGER", "SIX GALLERIES  /  NINETY SHEETS", 22)
	var ch: Dictionary = chapters[chapter_view]
	var top := 78.0
	var panel_rect := Rect2(12.0, top, w - 24.0, 86.0)
	_panel(panel_rect, PANEL, LINE, 1.0)
	_button("ch_prev", Rect2(18.0, top + 29.0, 34.0, 28.0), "<", "small", 13, true)
	_button("ch_next", Rect2(w - 52.0, top + 29.0, 34.0, 28.0), ">", "small", 13, true)
	var ch_title := str(ch.get("name", ""))
	draw_string(font_bold, Vector2(56.0, top + 28.0), ch_title, HORIZONTAL_ALIGNMENT_CENTER, w - 112.0, 13, GOLD)
	draw_string(font_mono, Vector2(56.0, top + 44.0), "GALLERY %s  /  %d OF 15" % [_roman(chapter_view + 1), _chapter_solved(chapter_view)], HORIZONTAL_ALIGNMENT_CENTER, w - 112.0, 8, MUTED)
	var ln: Dictionary = lens_by_id.get(str(ch.get("lens", "first")), lenses[0])
	draw_string(font_body, Vector2(20.0, top + 66.0), str(ch.get("subtitle", "")), HORIZONTAL_ALIGNMENT_CENTER, w - 40.0, 9, TEXT)
	draw_string(font_mono, Vector2(20.0, top + 80.0), "NOTE: " + str(ln.get("name", "")), HORIZONTAL_ALIGNMENT_CENTER, w - 40.0, 8, MINT)
	var gx := 16.0
	var gy := top + 100.0
	var cols := 5
	var gap := 8.0
	var tw := (w - gx * 2.0 - gap * float(cols - 1)) / float(cols)
	var th := minf(64.0, (h - gy - 130.0) / 3.0 - 8.0)
	for k in range(15):
		var lid := chapter_view * 15 + k
		var rr := k / 5
		var cc := k % 5
		var r := Rect2(gx + float(cc) * (tw + gap), gy + float(rr) * (th + gap), tw, th)
		var is_s: bool = bool(progress["solved"].get(str(lid), false))
		var rating := str(progress["ratings"].get(str(lid), ""))
		var fill := Color(PANEL_HI)
		var border := LINE
		if is_s:
			if rating == E.RATING_CLEAN:
				fill = Color("5a421d")
				border = GOLD
			elif rating == E.RATING_STEADY:
				fill = Color("563a26")
				border = BRASS
			else:
				fill = Color("3d4d55")
				border = MINT
		_button("lvl:%d" % lid, r, "", "small", 8, true)
		draw_rect(r, fill, true)
		draw_rect(r, border, false, 1.5 if is_s else 1.0)
		draw_string(font_mono, Vector2(r.position.x, r.position.y + 22.0), "%02d" % (lid + 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, GOLD if is_s else TEXT)
		var tag := "OPEN"
		if is_s:
			if rating == E.RATING_CLEAN:
				tag = "CLEAN"
			elif rating == E.RATING_STEADY:
				tag = "STEADY"
			else:
				tag = "LATE"
		draw_string(font_mono, Vector2(r.position.x, r.position.y + r.size.y - 11.0), tag, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 7, border if is_s else DIM)
		if is_s:
			draw_circle(Vector2(r.position.x + r.size.x - 9.0, r.position.y + 9.0), 2.2, border)
	var bw := minf(w - 60.0, 280.0)
	var bx := (w - bw) * 0.5
	var by := h - 118.0
	_button("continue", Rect2(bx, by, bw, 34.0), "CONTINUE GALLERY", "primary", 11, true)
	_button("manual_ledger", Rect2(bx, by + 40.0, bw, 28.0), "HOW TO PLAY", "secondary", 9, true)
	_button("to_title", Rect2(bx, by + 72.0, bw, 28.0), "TITLE", "secondary", 9, true)


func _chapter_solved(chapter: int) -> int:
	var n := 0
	for k in range(15):
		if bool(progress["solved"].get(str(chapter * 15 + k), false)):
			n += 1
	return n


func _roman(n: int) -> String:
	var rom := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
	if n >= 0 and n < rom.size():
		return rom[n]
	return str(n)


# ------------------------------------------------------------------ game
func _draw_paper_cell_grid(bx: float, by: float, cell: float, n: int) -> void:
	for i in range(n + 1):
		var p := bx + float(i) * cell
		var q := by + float(i) * cell
		draw_line(Vector2(p, by), Vector2(p, by + cell * float(n)), Color(INK_SOFT, 0.30), 1.0)
		draw_line(Vector2(bx, q), Vector2(bx + cell * float(n), q), Color(INK_SOFT, 0.30), 1.0)


func _draw_game(w: float, h: float) -> void:
	_draw_bg(w, h)
	var lv: Dictionary = level
	if lv.is_empty():
		return
	var n: int = int(lv.get("size", 4))
	var lens: Dictionary = _lens()
	var back_id := "to_title" if is_daily else "to_ledger"
	var back_label := "TITLE" if is_daily else "< LEDGER"
	_draw_small_back(back_id, back_label, 10.0, 12.0)
	var title := "DAILY SHEET  /  " + _today_pretty() if is_daily else "SHEET %02d / 90" % (level_index + 1)
	draw_string(font_bold, Vector2(92.0, 30.0), title, HORIZONTAL_ALIGNMENT_CENTER, w - 102.0, 16, GOLD)
	var sub := ""
	if is_daily:
		sub = "ONE FRESH SHEET  /  " + str(lens.get("tag", ""))
	else:
		var ch: Dictionary = chapters[clampi(int(lv.get("chapter", 0)), 0, chapters.size() - 1)]
		sub = "GALLERY %s  /  %s" % [_roman(int(lv.get("chapter", 0)) + 1), str(ch.get("name", ""))]
	draw_string(font_mono, Vector2(92.0, 46.0), sub, HORIZONTAL_ALIGNMENT_CENTER, w - 102.0, 8, MUTED)
	var par: int = int(lv.get("par", 1))
	var budget: int = int(lv.get("budget", par + 8))
	var badge_y := 58.0
	draw_string(font_mono, Vector2(12.0, badge_y + 13.0), "CUTS %d / %d" % [turns_used, budget], HORIZONTAL_ALIGNMENT_LEFT, 120.0, 9, CREAM if not failed else RED_HI)
	draw_string(font_mono, Vector2(w * 0.5 - 40.0, badge_y + 13.0), "PAR %d" % par, HORIZONTAL_ALIGNMENT_CENTER, 80.0, 9, GOLD_HI)
	var tag_txt := str(lens.get("tag", "PAPER"))
	draw_string(font_mono, Vector2(w - 118.0, badge_y + 13.0), tag_txt, HORIZONTAL_ALIGNMENT_RIGHT, 106.0, 9, MINT)
	var extra := maxf(0.0, (h - 640.0) * 0.16)
	var board_px := minf(w - 78.0, maxf(210.0, h - 82.0 - 220.0))
	var bx := (w - board_px) * 0.5
	var by := 104.0 + extra
	# Dark walnut cutting board behind the bright paper sheet.
	draw_rect(Rect2(bx - 14.0, by - 14.0, board_px + 28.0, board_px + 28.0), Color(PANEL, 0.98), true)
	draw_rect(Rect2(bx - 14.0, by - 14.0, board_px + 28.0, board_px + 28.0), Color(BRASS_DK, 0.95), false, 1.4)
	for bpx in [Vector2(bx - 9.0, by - 9.0), Vector2(bx + board_px + 9.0, by - 9.0), Vector2(bx - 9.0, by + board_px + 9.0), Vector2(bx + board_px + 9.0, by + board_px + 9.0)]:
		draw_circle(bpx, 1.8, BRASS)
	var cell: float = board_px / float(n)
	# Drop shadow and warm paper face.
	draw_rect(Rect2(bx + 3.0, by + 4.0, board_px, board_px), Color(0, 0, 0, 0.35), true)
	draw_rect(Rect2(bx, by, board_px, board_px), PAPER, true)
	draw_rect(Rect2(bx, by, board_px, board_px), Color(INK, 0.70), false, 1.4)
	# Subtle horizontal paper fibres.
	for k in range(1, 12):
		var fy := by + board_px * float(k) / 12.0
		draw_line(Vector2(bx + 1.0, fy), Vector2(bx + board_px - 1.0, fy), Color(PAPER_HI, 0.28), 1.0)
	_draw_paper_cell_grid(bx, by, cell, n)
	# Placed panels.
	for pi in range(placements.size()):
		var p: Array = placements[pi]
		var r0 := int(p[0])
		var c0 := int(p[1])
		var pw := int(p[2])
		var ph := int(p[3])
		var pr := Rect2(bx + float(c0) * cell, by + float(r0) * cell, float(pw) * cell, float(ph) * cell)
		var base: Color = CUT_FILLS[pi % CUT_FILLS.size()]
		draw_rect(pr, Color(base, 0.48), true)
		draw_rect(pr, Color(INK, 0.92), false, 2.0)
		var inner := pr.grow(-maxf(2.6, cell * 0.08))
		if inner.size.x > 8.0 and inner.size.y > 8.0:
			draw_rect(inner, Color(base.darkened(0.25), 0.55), false, 1.0)
		# Tiny cut-corner tick marks identify placed panels even without colour.
		var tick: float = maxf(4.0, cell * 0.16)
		draw_line(pr.position + Vector2(2.5, 2.5), pr.position + Vector2(2.5 + tick, 2.5), Color(INK, 0.9), 1.5, true)
		draw_line(pr.position + Vector2(2.5, 2.5), pr.position + Vector2(2.5, 2.5 + tick), Color(INK, 0.9), 1.5, true)
	# Stamps, drawn above panels so the area can always be checked.
	for s in lv.get("clues", []):
		var a: Array = s
		var sr := int(a[0])
		var sc := int(a[1])
		var sn := int(a[2])
		var cc := Vector2(bx + (float(sc) + 0.5) * cell, by + (float(sr) + 0.5) * cell)
		var covered: bool = placed_owner.size() == n * n and int(placed_owner[sr * n + sc]) >= 0
		if covered:
			draw_circle(cc, cell * 0.38, Color(PAPER_HI, 0.92))
			_draw_stamp(cc.x, cc.y, cell * 0.84, sn, Color(INK, 0.92))
		else:
			_draw_stamp(cc.x, cc.y, cell * 0.84, sn, Color(RED, 0.92))
	# Selected corner marker.
	if selected_idx >= 0 and selected_idx < n * n:
		var sr2: int = selected_idx / n
		var sc2: int = selected_idx % n
		var sel := Rect2(bx + float(sc2) * cell + 1.5, by + float(sr2) * cell + 1.5, cell - 3.0, cell - 3.0)
		draw_rect(sel, Color(GOLD, 0.30), true)
		draw_rect(sel, GOLD, false, 2.6)
		var tl := sel.position
		var br := sel.position + sel.size
		draw_line(tl, tl + Vector2(cell * 0.22, 0), GOLD_HI, 2.4, true)
		draw_line(tl, tl + Vector2(0, cell * 0.22), GOLD_HI, 2.4, true)
		draw_line(br, br - Vector2(cell * 0.22, 0), GOLD_HI, 2.4, true)
		draw_line(br, br - Vector2(0, cell * 0.22), GOLD_HI, 2.4, true)
	# Flash outline on the panel just placed.
	if tap_pulse_t > 0.0 and tap_pulse_rect.size() == 4:
		var a2 := tap_pulse_t / 0.36
		var pr2 := Rect2(bx + float(int(tap_pulse_rect[1])) * cell, by + float(int(tap_pulse_rect[0])) * cell,
			float(int(tap_pulse_rect[2])) * cell, float(int(tap_pulse_rect[3])) * cell)
		draw_rect(pr2, Color(GOLD_HI, 0.86 * clampf(a2, 0.0, 1.0)), false, 2.6)
	# Full-cell hit areas.
	for r in range(n):
		for c in range(n):
			var hit := Rect2(bx + float(c) * cell, by + float(r) * cell, cell, cell)
			cell_hits.append({"rect": hit, "idx": r * n + c})
	var sy := by + board_px + 42.0
	var mcolor := MUTED
	if message_kind == "warn":
		mcolor = RED_HI
	elif message_kind == "info":
		mcolor = MINT
	var shown := message
	if shown == "":
		shown = "TAP ONE CORNER CELL, THEN THE OPPOSITE CORNER."
	draw_string(font_mono, Vector2(10.0, sy), shown, HORIZONTAL_ALIGNMENT_CENTER, w - 20.0, 8, mcolor)
	if solved:
		var ov := Rect2(bx - 4.0, by + board_px * 0.24, board_px + 8.0, board_px * 0.52)
		draw_rect(ov, Color(35.0 / 255.0, 25.0 / 255.0, 18.0 / 255.0, 0.94), true)
		draw_rect(ov, GOLD_HI if run_rating == E.RATING_CLEAN else LINE, false, 2.0)
		var rcolor := GOLD if run_rating == E.RATING_CLEAN else (GOLD_HI if run_rating == E.RATING_STEADY else MINT)
		draw_string(font_display, Vector2(ov.position.x, ov.position.y + 30.0), run_rating, HORIZONTAL_ALIGNMENT_CENTER, ov.size.x, 20, rcolor)
		draw_string(font_mono, Vector2(ov.position.x, ov.position.y + 48.0), "%d CUTS  /  PAR %d" % [turns_used, par], HORIZONTAL_ALIGNMENT_CENTER, ov.size.x, 9, CREAM)
		var sub2 := "EVERY PANEL TRUE AT PAR." if run_rating == E.RATING_CLEAN else "SHEET COMPLETE. TRY FOR PAR NEXT TIME."
		draw_string(font_body, Vector2(ov.position.x + 8.0, ov.position.y + 66.0), sub2, HORIZONTAL_ALIGNMENT_CENTER, ov.size.x - 16.0, 8, MUTED)
		if stored_rating != "" and stored_rating != run_rating:
			draw_string(font_mono, Vector2(ov.position.x, ov.position.y + 82.0), "BEST: " + stored_rating, HORIZONTAL_ALIGNMENT_CENTER, ov.size.x, 8, DIM)
	elif failed:
		var fov := Rect2(bx - 4.0, by + board_px * 0.29, board_px + 8.0, board_px * 0.42)
		draw_rect(fov, Color(48.0 / 255.0, 22.0 / 255.0, 18.0 / 255.0, 0.95), true)
		draw_rect(fov, RED_HI, false, 2.0)
		draw_string(font_display, Vector2(fov.position.x, fov.position.y + 30.0), "CUTS SPENT", HORIZONTAL_ALIGNMENT_CENTER, fov.size.x, 20, RED_HI)
		draw_string(font_mono, Vector2(fov.position.x, fov.position.y + 50.0), "NO TURNS LEFT BEFORE THE SHEET CLOSED.", HORIZONTAL_ALIGNMENT_CENTER, fov.size.x, 8, CREAM)
		draw_string(font_body, Vector2(fov.position.x + 8.0, fov.position.y + 68.0), "Lift the last cut or open a fresh sheet.", HORIZONTAL_ALIGNMENT_CENTER, fov.size.x - 16.0, 8, MUTED)
	var card_y := by + board_px + 50.0
	var card_h := maxf(72.0, h - card_y - 54.0)
	var card := Rect2(12.0, card_y, w - 24.0, card_h)
	_panel(card, Color(PANEL, 0.94), LINE, 1.0)
	draw_string(font_mono, Vector2(card.position.x + 12.0, card.position.y + 16.0), "MILL NOTE", HORIZONTAL_ALIGNMENT_LEFT, 150.0, 8, MUTED)
	draw_string(font_bold, Vector2(card.position.x + 12.0, card.position.y + 32.0), str(lens.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 86.0, 12, MINT)
	var note_w := card.size.x - 84.0
	_draw_wrapped(str(lens.get("note", "")), Vector2(card.position.x + 12.0, card.position.y + 47.0), font_body, 8, Color(TEXT, 0.86), note_w, 11.0)
	var eside := minf(56.0, card_h - 14.0)
	var er := Rect2(card.position.x + card.size.x - eside - 10.0, card.position.y + 8.0, eside, eside)
	_draw_note_emblem(lens, er, true)
	if card_h >= 172.0:
		var ly := card.position.y + card_h * 0.5 + 8.0
		draw_string(font_mono, Vector2(card.position.x + 12.0, ly), "HOW A CUT WORKS", HORIZONTAL_ALIGNMENT_LEFT, 180.0, 8, MUTED)
		_draw_legend_chip(Vector2(card.position.x + 12.0, ly + 22.0), "stamp", "STAMP", 8)
		_draw_legend_chip(Vector2(card.position.x + 100.0, ly + 22.0), "panel", "PANEL", 8)
		_draw_legend_chip(Vector2(card.position.x + 190.0, ly + 22.0), "refused", "REFUSED", 8)
		_draw_wrapped("Tap one corner cell, then the opposite corner. A panel must contain exactly one stamp whose number equals its area.", Vector2(card.position.x + 12.0, ly + 44.0), font_body, 8, Color(TEXT, 0.74), card.size.x - 24.0, 11.0)
	if card_h >= 112.0:
		draw_string(font_mono, Vector2(card.position.x + 12.0, card.position.y + card_h - 26.0), str(lens.get("lab", "")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 24.0, 7, DIM)
		draw_string(font_mono, Vector2(card.position.x + 12.0, card.position.y + card_h - 12.0), "ONE STAMP  /  EXACT AREA  /  WHOLE SHEET", HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 24.0, 7, GOLD_HI)
	var bw := (w - 36.0) / 3.0
	var by2 := h - 42.0
	if solved:
		_button("next", Rect2(12.0, by2, bw, 32.0), "NEXT SHEET" if not is_daily else "TITLE", "primary", 9, true)
		_button("replay", Rect2(18.0 + bw, by2, bw, 32.0), "REPLAY", "secondary", 9, true)
		_button("pass_done", Rect2(24.0 + bw * 2.0, by2, bw, 32.0), "LEDGER" if not is_daily else "TITLE", "secondary", 9, true)
	else:
		_button("undo", Rect2(12.0, by2, bw, 32.0), "UNDO", "secondary", 9, true)
		_button("restart", Rect2(18.0 + bw, by2, bw, 32.0), "RESTART", "copper", 9, true)
		_button("manual_game" if not is_daily else "manual", Rect2(24.0 + bw * 2.0, by2, bw, 32.0), "HOW TO PLAY", "secondary", 8, true)


# ------------------------------------------------------------------ notes codex
func _draw_mini_card(l: Dictionary, r: Rect2, seen: bool) -> void:
	var fill := PANEL if seen else Color(PANEL, 0.55)
	var border := LINE if seen else Color(LINE, 0.5)
	draw_rect(r, fill, true)
	draw_rect(r, border, false, 1.0)
	var eside := minf(r.size.x - 18.0, r.size.y - 58.0)
	var er := Rect2(r.position.x + (r.size.x - eside) * 0.5, r.position.y + 7.0, eside, eside)
	_draw_note_emblem(l, er, seen)
	var name_txt := str(l.get("name", ""))
	draw_string(font_bold, Vector2(r.position.x + 4.0, r.position.y + r.size.y - 27.0), name_txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, 9, MINT if seen else DIM)
	draw_string(font_mono, Vector2(r.position.x + 4.0, r.position.y + r.size.y - 12.0), "IN THE NOTES" if seen else "NOT YET FILED", HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, 7, GOLD_HI if seen else DIM)


func _draw_codex(w: float, h: float) -> void:
	_draw_bg(w, h)
	_draw_header(w, "MILL NOTES", "EIGHT MILL NOTES  /  PAGE %d OF 2" % (codex_page + 1), 22)
	var gx := 14.0
	var gy := 78.0
	var gap := 10.0
	var cw := (w - gx * 2.0 - gap) * 0.5
	var chh := minf(170.0, (h - gy - 130.0) * 0.5 - gap * 0.5)
	for k in range(4):
		var si := codex_page * 4 + k
		if si >= lenses.size():
			continue
		var l: Dictionary = lenses[si]
		var lid := str(l.get("id", ""))
		var seen := bool(progress["seen"].get(lid, false))
		var rr := k / 2
		var cc := k % 2
		var r := Rect2(gx + float(cc) * (cw + gap), gy + float(rr) * (chh + gap), cw, chh)
		_draw_mini_card(l, r, seen)
		if seen:
			buttons["lens:%d" % si] = r
	var by := h - 104.0
	_button("codex_prev", Rect2(w * 0.5 - 110.0, by, 70.0, 30.0), "< PREV", "secondary", 9, true)
	_button("codex_next", Rect2(w * 0.5 + 40.0, by, 70.0, 30.0), "NEXT >", "secondary", 9, true)
	_button("to_title", Rect2(w * 0.5 - 80.0, by + 38.0, 160.0, 30.0), "TITLE", "secondary", 9, true)
	draw_string(font_mono, Vector2(0, by - 12.0), "FINISH A SHEET TO FILE ITS NOTE IN THE LEDGER.", HORIZONTAL_ALIGNMENT_CENTER, w, 8, DIM)


func _draw_detail(w: float, h: float) -> void:
	_draw_bg(w, h)
	_draw_small_back("detail_back", "< NOTES", 10.0, 12.0)
	draw_string(font_display, Vector2(102.0, 34.0), "MILL NOTE", HORIZONTAL_ALIGNMENT_LEFT, w - 112.0, 20, GOLD)
	draw_string(font_mono, Vector2(102.0, 50.0), "FIELD NOTE  /  %d OF 8" % (codex_detail + 1), HORIZONTAL_ALIGNMENT_LEFT, w - 112.0, 8, MUTED)
	if codex_detail < 0 or codex_detail >= lenses.size():
		return
	var l: Dictionary = lenses[codex_detail]
	var seen := bool(progress["seen"].get(str(l.get("id", "")), false))
	var top := 72.0
	_panel(Rect2(12.0, top, w - 24.0, h - 160.0), Color(PANEL, 0.94), LINE, 1.0)
	var dside := minf(170.0, w - 110.0)
	var dr := Rect2((w - dside) * 0.5, top + 14.0, dside, dside)
	_draw_note_emblem(l, dr, seen)
	var name_txt := str(l.get("name", ""))
	var name_size := 20 if name_txt.length() <= 18 else 17
	draw_string(font_display, Vector2(16.0, dr.position.y + dside + 28.0), name_txt, HORIZONTAL_ALIGNMENT_CENTER, w - 32.0, name_size, GOLD)
	draw_string(font_mono, Vector2(16.0, dr.position.y + dside + 45.0), str(l.get("lab", "")).to_upper() + "  /  " + ("IN THE NOTES" if seen else "NOT YET FILED"), HORIZONTAL_ALIGNMENT_CENTER, w - 32.0, 8, MINT if seen else DIM)
	var note := str(l.get("note", ""))
	var body := str(l.get("body", ""))
	var ny := dr.position.y + dside + 66.0
	var used := _draw_wrapped(note, Vector2(26.0, ny), font_body, 10, TEXT, w - 52.0, 14.0)
	_draw_wrapped(body, Vector2(26.0, ny + used + 10.0), font_body, 9, Color(TEXT, 0.84), w - 52.0, 13.0)
	draw_string(font_mono, Vector2(26.0, h - 108.0), "ONE STAMP. EXACT AREA. WHOLE SHEET.", HORIZONTAL_ALIGNMENT_LEFT, w - 52.0, 8, GOLD_HI)
	draw_string(font_mono, Vector2(26.0, h - 92.0), "FINISH A SHEET TO FILE A MILL NOTE.", HORIZONTAL_ALIGNMENT_LEFT, w - 52.0, 8, MUTED)
	var bw := minf(w - 72.0, 260.0)
	var bx := (w - bw) * 0.5
	_button("detail_back2", Rect2(bx, h - 68.0, bw, 36.0), "BACK TO NOTES", "primary", 11, true)


# ------------------------------------------------------------------ settings
func _draw_settings(w: float, h: float) -> void:
	_draw_bg(w, h)
	_draw_header(w, "SETTINGS", "QUIET BY DESIGN", 22)
	var top := 84.0
	var pw := w - 32.0
	var x := 16.0
	_panel(Rect2(x, top, pw, 62.0), PANEL, LINE, 1.0)
	draw_string(font_bold, Vector2(x + 14.0, top + 26.0), "SOUND", HORIZONTAL_ALIGNMENT_LEFT, 120.0, 12, TEXT)
	draw_string(font_body, Vector2(x + 14.0, top + 44.0), "Runtime tones for paper, stamps and clean sheets.", HORIZONTAL_ALIGNMENT_LEFT, pw - 110.0, 8, MUTED)
	_button("sound", Rect2(x + pw - 86.0, top + 16.0, 72.0, 28.0), "ON" if _sound_on() else "OFF", "primary" if _sound_on() else "secondary", 10, true)
	var top2 := top + 74.0
	_panel(Rect2(x, top2, pw, 62.0), PANEL, LINE, 1.0)
	draw_string(font_bold, Vector2(x + 14.0, top2 + 26.0), "ERASE PROGRESS", HORIZONTAL_ALIGNMENT_LEFT, 150.0, 12, TEXT)
	draw_string(font_body, Vector2(x + 14.0, top2 + 44.0), "Two taps within three seconds. Gone for good.", HORIZONTAL_ALIGNMENT_LEFT, pw - 110.0, 8, MUTED)
	_button("erase", Rect2(x + pw - 86.0, top2 + 16.0, 72.0, 28.0), "CONFIRM" if reset_armed_t > 0.0 else "ERASE", "danger" if reset_armed_t > 0.0 else "secondary", 9, true)
	var top3 := top2 + 82.0
	_panel(Rect2(x, top3, pw, minf(170.0, h - top3 - 92.0)), PANEL, LINE, 1.0)
	var tx := x + 14.0
	var ty := top3 + 22.0
	draw_string(font_mono, Vector2(tx, ty), "LOCAL SAVE", HORIZONTAL_ALIGNMENT_LEFT, pw - 28.0, 9, MINT)
	ty += 15.0
	ty = ty + _draw_wrapped("Progress lives in one local file on this device. No account, no network, no analytics, no ads and no in-app purchases.", Vector2(tx, ty), font_body, 9, Color(TEXT, 0.86), pw - 28.0, 13.0) + 12.0
	draw_string(font_mono, Vector2(tx, ty), "FICTION", HORIZONTAL_ALIGNMENT_LEFT, pw - 28.0, 9, MINT)
	ty += 15.0
	_draw_wrapped("Every sheet, stamp, panel, note and rule here is original fiction. The Paper Mill is a puzzle, not advice about papermaking, cutting machinery or workshop safety.", Vector2(tx, ty), font_body, 9, Color(TEXT, 0.86), pw - 28.0, 13.0)
	draw_string(font_mono, Vector2(0, h - 96.0), "COMPILE ERRORS: THE PAPER MILL  /  VERSION 1.0", HORIZONTAL_ALIGNMENT_CENTER, w, 8, DIM)
	var bw := minf(w - 80.0, 240.0)
	_button("back_settings", Rect2((w - bw) * 0.5, h - 68.0, bw, 38.0), "TITLE", "primary", 13, true)