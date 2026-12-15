extends TileMapLayer
## Script given at runtime to each room's Overhead layer (lintels and arches
## drawn over the actors): cells listed in `cell_alpha` are drawn faded.
## OcclusionFader decides which cells fade.

## Cell -> alpha, only for cells that are not fully opaque.
var cell_alpha: Dictionary = {}


func _use_tile_data_runtime_update(coords: Vector2i) -> bool:
	return cell_alpha.has(coords)


func _tile_data_runtime_update(coords: Vector2i, tile_data: TileData) -> void:
	tile_data.modulate.a = float(cell_alpha.get(coords, 1.0))
