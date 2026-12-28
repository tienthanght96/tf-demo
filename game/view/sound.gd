class_name Sound extends Node
## Everything that is heard: only what "heard" in data/sounds.json names, now the shots of the ranged Axies. The rest of the game asks for its
## sounds all the same and stays silent; to hear one again, add its name there. There is no music.
## The files come from tools/sound.sh: every one equally loud, its echo inside, because a web page has no effects on its buses.
## How loud each is, how much it varies and how close together it may come stands in data/sounds.json.

const AT := "res://sound/"
const VOICES := 22

static var me: Sound
static var asked := {}       # name -> how often; what tests look at
static var deaf := false     # a film running unseen to its next cut
static var silent := false   # the player wants none of it
static var rate := 1.0       # how fast the battle runs: a blow twice as close needs its sound twice as early

var _mix: Dictionary
var _index: Dictionary       # name -> [seconds until its blow, how many versions]
var _streams := {}
var _voices: Array[AudioStreamPlayer2D] = []
var _clock := 0.0
var _last := {}              # name -> [when, version]
var _plan: Array[Dictionary] = []
var _samples: Array[AudioStream] = []

## `at`: where on the screen; `lead`: seconds until the blow it belongs to, the sound then starts so that its own blow falls there.
static func play(name: String, at := Vector2.INF, lead := -1.0, gain := 0.0) -> void:
	asked[name] = int(asked.get(name, 0)) + 1
	if me and not deaf:
		me._play(name, at, lead / rate if lead > 0.0 else lead, gain)

static func hush() -> void:
	silent = not silent
	_mute()

static func _mute() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), silent)

func _enter_tree() -> void:
	me = self

func _exit_tree() -> void:
	if me == self:
		me = null

func _ready() -> void:
	_mix = Arena.read("res://data/sounds.json")
	_index = Arena.read(AT + "index.json")
	for name: String in _mix.heard:
		var n := int(_index[name][1])
		_streams[name] = range(1, n + 1).map(func(i: int) -> AudioStream: return load(AT + (name if n == 1 else "%s_%d" % [name, i]) + ".ogg"))
		_samples.append_array(_streams[name])
	for i in VOICES:
		var v := AudioStreamPlayer2D.new()
		v.attenuation = 0.0001      # only left and right; the island is small
		v.max_distance = 100000.0
		v.panning_strength = float(_mix.pan)
		add_child(v)
		_voices.append(v)
	_mute()

func _rule(name: String, key: String) -> float:
	return float((_mix.sounds.get(name, {}) as Dictionary).get(key, _mix.each[key]))

func _play(name: String, at: Vector2, lead: float, gain: float) -> void:
	if not _index.has(name):
		push_error("no sound called " + name)
		return
	if not _streams.has(name):
		return
	var wait := lead - float(_index[name][0])
	if wait > 0.02:
		_plan.append({at = _clock + wait, name = name, place = at, gain = gain})
		return
	var last: Array = _last.get(name, [-9.0, -1])
	if _clock - float(last[0]) < _rule(name, "gap"):
		return      # ten blows in one moment are one blow
	var v: AudioStreamPlayer2D = null
	for w in _voices:
		if not w.playing:
			v = w
			break
	if v == null:
		return
	var many: Array = _streams[name]
	var which := randi() % many.size()
	if many.size() > 1 and which == int(last[1]):
		which = (which + 1) % many.size()
	_last[name] = [_clock, which]
	v.stream = many[which]
	v.bus = &"Ui" if _mix.ui.has(name) else &"Sfx"
	v.volume_db = _rule(name, "gain") + gain
	v.pitch_scale = pow(2.0, randf_range(-1.0, 1.0) * _rule(name, "vary") / 12.0)
	v.position = at if at != Vector2.INF else get_viewport().get_visible_rect().get_center()
	v.play(maxf(0.0, -wait) if lead >= 0.0 else 0.0)

func _process(dt: float) -> void:
	_clock += dt
	if not _samples.is_empty() and OS.has_feature("web"):      # unpacked one a picture, so the first blow does not stop the game
		AudioServer.register_stream_as_sample(_samples.pop_back())
	for p in _plan.duplicate():
		if _clock >= p.at:
			_plan.erase(p)
			_play(p.name, p.place, -1.0, p.gain)
