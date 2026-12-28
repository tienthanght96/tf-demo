class_name Cards
## What the game knows about the Axie Classic cards.

static var _data: Dictionary
static var _pics := {}

static func _read() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards.json"))
	return _data

static func info(id: String) -> Dictionary:
	return _read().cards[id]

static func hand(axie: String) -> Array:
	return _read().hands[axie]

static func picture(id: String) -> Texture2D:
	if not _pics.has(id):
		_pics[id] = Fx.webp("res://art/cards/%s.webp" % id)
	return _pics[id]
