extends Node
## Central tuning data. Loads data/tuning.json once; every gameplay number is read from it.
## Autoloaded as `Tuning`. Look values up with a dotted path, e.g. Tuning.get_value("hero.dash_cooldown_s").

const DEFAULT_PATH := "res://data/tuning.json"

var data: Dictionary = {}


func _init() -> void:
	load_file(DEFAULT_PATH)


## Replaces the loaded data with the JSON file at `path`. Returns false (and keeps old data) on failure.
func load_file(path: String) -> bool:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("Tuning: cannot read %s" % path)
		return false
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Tuning: %s is not a JSON object" % path)
		return false
	data = parsed
	return true


## True if the dotted path names a value.
func has_value(path: String) -> bool:
	return _lookup(path) != null


## Returns the value at a dotted path. A missing path is a bug in the caller, so it errors loudly.
func get_value(path: String) -> Variant:
	var value: Variant = _lookup(path)
	if value == null:
		push_error("Tuning: no value at '%s'" % path)
	return value


func _lookup(path: String) -> Variant:
	var node: Variant = data
	for part in path.split("."):
		if typeof(node) != TYPE_DICTIONARY or not node.has(part):
			return null
		node = node[part]
	return node
