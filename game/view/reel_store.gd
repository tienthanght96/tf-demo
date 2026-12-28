class_name ReelStore extends Node
## Where the large effects of the last scene (vfx/<name>.reel) are. They are a third of the download, and nothing needs them
## before the last boss falls, so the web build leaves them out of the pack and fetches them here while the game already runs.
## Everywhere else they are inside the project.

const CLASSES := ["aquatic", "beast", "bird", "bug", "plant", "reptile"]
const HELD := "user://reels/"

static var _fetched := {}    # name -> true, once this visit has downloaded it

## The file to read, or "" while it has not arrived.
static func path(name: String) -> String:
	var own := "res://vfx/%s.reel" % name
	if FileAccess.file_exists(own):
		return own
	return HELD + name + ".reel" if _fetched.has(name) else ""

func _ready() -> void:
	if not OS.has_feature("web"):
		return
	DirAccess.make_dir_recursive_absolute(HELD)
	var from: String = JavaScriptBridge.eval("new URL('reels/', location.href).href")
	var ask := HTTPRequest.new()
	ask.accept_gzip = false      # the browser already unpacks what the server packed
	add_child(ask)
	for cls: String in CLASSES:
		var name := cls + "-fin"
		if ask.request(from + name + ".reel") != OK:
			continue
		var got: Array = await ask.request_completed
		if got[0] != HTTPRequest.RESULT_SUCCESS or got[1] != 200:
			continue
		var file := FileAccess.open(HELD + name + ".reel", FileAccess.WRITE)      # HTTPRequest.download_file wrote nothing on the web
		if file and file.store_buffer(got[3]):
			file.close()
			_fetched[name] = true
