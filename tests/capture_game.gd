extends Node
## Rendered app evidence, not an iOS device or Simulator test.


func _ready() -> void:
	var game := preload("res://scenes/main.tscn").instantiate()
	add_child(game)
	var builder: Node3D = game.get_node("Builder")
	builder.save_path = "res://build/capture/city.json"
	builder.load_sample()
	builder._dirty = false
	game._start()
	for i: int in range(15):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build/evidence")
	get_viewport().get_texture().get_image().save_png("res://build/evidence/city-landscape.png")
	game.queue_free()
	await get_tree().process_frame
	get_tree().quit()
