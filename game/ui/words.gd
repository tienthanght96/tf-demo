class_name Words
## Every word the player reads, from data/text.<code>.json. English until the player switches.

const CODES := ["en", "vi"]

static var code := ""
static var _text: Dictionary

static func use(c: String) -> void:
	code = c if c in CODES else "en"
	_text = JSON.parse_string(FileAccess.get_file_as_string("res://data/text.%s.json" % code))

static func next() -> void:
	use(CODES[(CODES.find(code) + 1) % CODES.size()])

static func has(key: String) -> bool:
	if code == "":
		use("en")
	return _text.has(key)

static func t(key: String, with := {}) -> String:
	if not has(key):
		push_error("no words for " + key)
		return key
	return String(_text[key]).format(with)
