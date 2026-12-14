extends Node

## Bounded one-shot audio. Disabled/backgrounded requests are dropped, not replayed.

const MAX_QUEUE: int = 24
const CUES: Dictionary = {
	"arrivals": {"path": "sounds/placement-c.ogg", "volume": -24.0, "pitch": 1.2},
	"objective": {"path": "sounds/placement-d.ogg", "volume": -21.0, "pitch": 1.15},
	"project": {"path": "sounds/placement-b.ogg", "volume": -20.0, "pitch": 1.3},
}

var num_players: int = 12
var bus: StringName = &"Master"
var enabled: bool = true:
	set(value):
		enabled = value
		if not value:
			clear()
var suspended: bool = false
var available: Array[AudioStreamPlayer] = []
var queue: Array[Dictionary] = []
var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary[String, AudioStream] = {}


func _ready() -> void:
	for i: int in range(num_players):
		var player := AudioStreamPlayer.new()
		player.bus = bus
		player.finished.connect(_on_stream_finished.bind(player))
		add_child(player)
		_players.append(player)
		available.append(player)


func _on_stream_finished(player: AudioStreamPlayer) -> void:
	if not available.has(player):
		available.append(player)


func play(sound_path: String, volume_db: float = -10.0, pitch: float = 0.0) -> void:
	if not enabled or suspended or DisplayServer.get_name() == "headless" or queue.size() >= MAX_QUEUE:
		return
	var sounds: PackedStringArray = sound_path.split(",")
	var chosen: String = "res://" + sounds[randi() % sounds.size()].strip_edges()
	if not ResourceLoader.exists(chosen):
		return
	queue.append({"path": chosen, "volume": volume_db, "pitch": pitch if pitch > 0.0 else randf_range(0.9, 1.1)})


func cue(event: String) -> void:
	if CUES.has(event):
		var sound: Dictionary = CUES[event]
		play(str(sound.path), float(sound.volume), float(sound.pitch))


func set_suspended(value: bool) -> void:
	suspended = value
	if value:
		clear()


func clear() -> void:
	queue.clear()
	available.clear()
	for player: AudioStreamPlayer in _players:
		player.stop()
		available.append(player)


func _process(_delta: float) -> void:
	if not enabled or suspended:
		return
	while not queue.is_empty() and not available.is_empty():
		var item: Dictionary = queue.pop_front()
		var path: String = item.path
		if not _streams.has(path):
			_streams[path] = load(path) as AudioStream
		if _streams[path] == null:
			continue
		var player: AudioStreamPlayer = available.pop_front()
		player.stream = _streams[path]
		player.volume_db = float(item.volume)
		player.pitch_scale = float(item.pitch)
		player.play()
