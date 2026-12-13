extends Resource
class_name Structure

@export_subgroup("Model")
@export var model:PackedScene # Model of the structure

@export_subgroup("Gameplay")
@export var price:int # Price of the structure when building
@export_enum("Trang trí", "Đường", "Nhà ở", "Thương mại", "Công viên", "Điện", "Nước") var kind: int = 0
@export var capacity: int = 0
@export var upkeep: int = 0
@export var income: int = 0
@export var unlock_population: int = 0
@export var upgrade_id: String = ""
