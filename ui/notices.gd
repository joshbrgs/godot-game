class_name Notices
extends VBoxContainer
## News, one below the other under the top of the screen. Each stays as long as it takes to read, they come one at a time, and what
## doesn't fit yet waits its turn. Small things are left out when there is much to tell or when something like it was told just now;
## nothing but grave news interrupts a fight in person; and nothing at all is shown under a page or during a conversation, where nobody
## would see it. All of it but the small things can be read again in the chronicle; see [LegacySystem].

## At most so many at once.
const MOST := 3
## Seconds for anything at all, and for each letter: about fifteen a second, without hurry.
const LEAST := 2.4
const PER_LETTER := 0.065
const LONGEST := 12.0
const GRAVER := 2.0
## Between one and the next.
const BREATH := 0.9
## The same text, or a small thing about the same, isn't told again for so long.
const SAME := 45.0
const SAME_TOPIC := 60.0
## How long each weight may wait before it is old news, and how many others may be waiting when something small comes.
const WAITS: Dictionary[EventBus.Weight, float] = {EventBus.Weight.SMALL: 15.0, EventBus.Weight.NEWS: 150.0, EventBus.Weight.GRAVE: 300.0}
const CROWD := 2
## A fight in person goes on for so long after the last blow.
const FIGHT := 6.0
const FADE := 0.3
const COLORS: Dictionary[EventBus.Weight, Color] = {
	EventBus.Weight.SMALL: Color("d9d4c8"), EventBus.Weight.NEWS: Color("ffe2b0"), EventBus.Weight.GRAVE: Color("ff9d7a"),
}


class News:
	var text: String
	var weight: EventBus.Weight
	var waited := 0.0


## Says whether there is something else to look at right now.
var is_busy := func() -> bool: return false
var waiting: Array[News] = []

var _shown: Array[Label] = []
var _left: Dictionary[Label, float] = {}
var _next := 0.0
var _time := 0.0
## When each text and each topic was told last.
var _told: Dictionary[String, float] = {}
var _fighting := 0.0


func _init() -> void:
	name = "Notices"
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 5)
	EventBus.notice.connect(_on_notice)


func setup(game: Match) -> void:
	game.combat.captain_struck.connect(func(_captain: Unit, _by: Unit, _share: float, _warded: bool) -> void: _fighting = FIGHT)
	game.combat.captain_hit.connect(func(_captain: Unit, _target: Health, _head: bool) -> void: _fighting = FIGHT)


## Seconds that somebody needs for it, once they have noticed it.
static func reading_time(text: String, weight := EventBus.Weight.NEWS) -> float:
	return minf(LEAST + text.length() * PER_LETTER, LONGEST) + (GRAVER if weight == EventBus.Weight.GRAVE else 0.0)


## What is on the screen now, from the top.
func shown() -> PackedStringArray:
	return PackedStringArray(_shown.map(func(each: Label) -> String: return each.text))


func _on_notice(player_id: int, text: String) -> void:
	var weight := EventBus.weight
	if player_id != Match.LOCAL_PLAYER or weight == EventBus.Weight.REPLY or text.is_empty():
		return
	if _is_old(text, SAME) or (EventBus.topic and weight != EventBus.Weight.GRAVE and _is_old("about " + EventBus.topic, SAME_TOPIC)):
		return
	if weight == EventBus.Weight.SMALL and waiting.size() >= CROWD:
		return
	_told[text] = _time
	if EventBus.topic:
		_told["about " + EventBus.topic] = _time
	var news := News.new()
	news.text = text
	news.weight = weight
	# Before whatever matters less, after what matters as much.
	var place := waiting.size()
	while place > 0 and waiting[place - 1].weight < weight and weight == EventBus.Weight.GRAVE:
		place -= 1
	waiting.insert(place, news)


func _is_old(key: String, span: float) -> bool:
	return _told.has(key) and _time - _told[key] < span


func _process(delta: float) -> void:
	var busy: bool = is_busy.call()
	visible = not busy
	if busy: # What is up stays until somebody looks, and the rest waits without growing old.
		return
	_time += delta
	_fighting -= delta
	_next -= delta
	for label: Label in _shown.duplicate():
		_left[label] -= delta
		label.modulate.a = clampf(_left[label] / FADE, 0.0, 1.0)
		if _left[label] <= 0.0:
			_shown.erase(label)
			_left.erase(label)
			label.queue_free()
	for news: News in waiting.duplicate():
		news.waited += delta
		if news.waited > WAITS[news.weight]:
			waiting.erase(news)
	if _next > 0.0 or _shown.size() >= MOST:
		return
	for news in waiting:
		if news.weight == EventBus.Weight.GRAVE or _fighting <= 0.0:
			waiting.erase(news)
			_show(news)
			return


func _show(news: News) -> void:
	var label := Label.new()
	label.text = news.text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", 15 if news.weight == EventBus.Weight.SMALL else 18)
	label.add_theme_color_override(&"font_color", COLORS[news.weight])
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.05, 0.07, 0.66)
	back.set_corner_radius_all(6)
	back.content_margin_left = 14.0
	back.content_margin_right = 14.0
	back.content_margin_top = 4.0
	back.content_margin_bottom = 5.0
	if news.weight == EventBus.Weight.GRAVE:
		back.border_color = Color(COLORS[news.weight], 0.55)
		back.border_width_bottom = 2
	label.add_theme_stylebox_override(&"normal", back)
	add_child(label)
	_shown.append(label)
	_left[label] = reading_time(news.text, news.weight)
	_next = BREATH
	if news.weight != EventBus.Weight.SMALL:
		Audio.play(&"notice", -4.0)
