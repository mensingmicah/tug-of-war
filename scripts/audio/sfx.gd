extends Node
## Plays every sound (autoload `Sfx`). Sfx.play("rifle", world_position) from anywhere: sounds fade
## with distance from what the camera is looking at, repeats of one sound are thinned out so a big
## fight doesn't turn to mush, and voices are capped. The files in audio/ come from
## tools/make_sounds.py. Sound never affects gameplay.

const VOICES := 20
## Seconds before the same sound may start again.
const GAP_S := {"unit_rifle": 0.06, "rifle": 0.05, "explosion": 0.07, "hit": 0.05, "death": 0.08, "hurt": 0.15, "denied": 0.2}
## Full volume within this many metres of the camera's focus, silent past FAR.
const NEAR := 12.0
const FAR := 62.0

## Ground point the listener is at. The camera keeps it up to date.
var focus := Vector3.ZERO
var volume := 1.0:
	set(value):
		volume = clampf(value, 0.0, 1.0)
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
		AudioServer.set_bus_mute(0, volume <= 0.0)

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _last := {}
var _music: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -14.0
	add_child(_music)


## Loudness from 0 to 1 of a sound `distance` metres from the listener.
static func loudness(distance: float) -> float:
	return pow(1.0 - clampf((distance - NEAR) / (FAR - NEAR), 0.0, 1.0), 1.5)


## Plays `sound` at `at` (null: everywhere, for interface sounds). Returns false when it was too far,
## too soon after the last one, or no voice was free.
func play(sound: String, at: Variant = null, gain := 1.0) -> bool:
	var loud := gain
	if at != null:
		loud *= loudness(Vector2(at.x - focus.x, at.z - focus.z).length())
	if loud < 0.02:
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(sound, -10.0)) < float(GAP_S.get(sound, 0.0)):
		return false
	var voice := _free_voice()
	var stream := _stream(sound)
	if voice == null or stream == null:
		return false
	_last[sound] = now
	voice.stream = stream
	voice.volume_db = linear_to_db(loud)
	voice.pitch_scale = randf_range(0.93, 1.07) if at != null else 1.0
	voice.play()
	return true


## Starts the looping background track; does nothing if it is already on.
func start_ambience() -> void:
	if _music.playing:
		return
	var stream := _stream("ambience") as AudioStreamWAV
	if stream == null:
		return
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	_music.stream = stream
	_music.play()


func _free_voice() -> AudioStreamPlayer:
	for p in _players:
		if not p.playing:
			return p
	return null


func _stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		_streams[sound] = load("res://audio/%s.wav" % sound)
	return _streams[sound]
