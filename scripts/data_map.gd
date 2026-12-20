extends Resource
class_name DataMap

@export var play_mode: String = "campaign"
@export var plot_tier: int = 2
@export var cash:int = 10000
@export var structures:Array[DataStructure]
@export var population: int = 0
@export var peak_population: int = 0
@export var cycle_seconds: int = 0
@export var completed_objectives: Array[String] = []
@export var seen_stories: Array[String] = []
@export var stable_cycles: int = 0
@export var city_medals: int = 0
@export var shortage_seconds: int = 0
## Sculpted land (CityTerrain samples, metres). Empty means flat, as in old saves.
@export var terrain_heights: PackedFloat32Array = PackedFloat32Array()
@export var water_level: float = -0.3
## Painted trees and gardens (CityDecorations records). Empty in saves before v6.
@export var decorations: PackedByteArray = PackedByteArray()
## Stats samples, oldest first: population, cash, happiness (CityStats). Empty before v6.
@export var history: PackedInt32Array = PackedInt32Array()


func copy_progress_to(target: DataMap) -> void:
	target.play_mode = play_mode
	target.plot_tier = plot_tier
	target.cash = cash
	target.population = population
	target.peak_population = peak_population
	target.cycle_seconds = cycle_seconds
	target.completed_objectives = completed_objectives.duplicate()
	target.seen_stories = seen_stories.duplicate()
	target.stable_cycles = stable_cycles
	target.city_medals = city_medals
	target.shortage_seconds = shortage_seconds
	target.decorations = decorations.duplicate()
	target.history = history.duplicate()


func is_creative() -> bool:
	return play_mode in ["sandbox", "showcase"]
