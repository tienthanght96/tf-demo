class_name Roster
## The Axies that can be picked, and what Fight needs to know about each.

static var _axies: Array = []
static var _cards: Dictionary = {}
static var _rules: Dictionary = {}

static func read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

static func rules() -> Dictionary:
	if _rules.is_empty():
		_rules = read("res://data/rules.json")
	return _rules

static func ids() -> Array[String]:
	if _axies.is_empty():
		_axies = read("res://data/axies.json")
	var out: Array[String] = []
	for a: Dictionary in _axies:
		out.append(a.id)
	return out

static func cls(id: String) -> String:
	var at := ids().find(id)      # first: this is what reads the list
	return _axies[at].cls

## The four cards of an Axie: back, horn, mouth, tail.
static func hand(id: String) -> Array:
	if _cards.is_empty():
		_cards = read("res://data/cards.json")
	return _cards.hands[id]

## "aquatic-back-06" is a picture and a name; what it does is the same for all of its class and part.
static func skill(card: String) -> String:
	return card.rsplit("-", true, 1)[0]

static func near(id: String) -> bool:
	return rules().classes[cls(id)].near

## Whom a skill reaches in the hands of this Axie: a key of the word lists, and what goes into the words.
static func reach(id: String, key: String) -> Array:
	var r := Fight._fit(rules().skills[key], near(id))
	if not r.has("hit"):
		return ["reach." + r.aim, {}]
	if r.way == "front":
		return ["reach.sweep" if r.sweep else "reach.front", {}]
	if r.has("lane"):
		return ["reach.lane", {}]
	if r.has("area"):
		return ["reach.group", {}]
	return ["reach." + r.aim, {n = int(r.get("count", 1))}]

static func member(id: String) -> Dictionary:
	return {id = id, cls = cls(id), skills = hand(id).map(skill)}

static func fight(team: Array, seed_: int) -> Fight:
	return Fight.new(rules(), team.map(member), seed_)
