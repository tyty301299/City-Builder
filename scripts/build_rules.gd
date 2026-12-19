class_name BuildRules
extends RefCounted

const MIN_CELL: int = -16
const MAX_CELL: int = 15
## Land refusals (see CityGroundworks.pad_plan); roads never refuse, they bridge.
const WATER_ERROR := "Ô này là mặt nước. Hãy chọn ô đất khô."
const CLIFF_ERROR := "Chênh quá cao so với công trình bên cạnh. Hãy chọn ô khác."


static func contains(cell: Vector2i) -> bool:
	return cell.x >= MIN_CELL and cell.x <= MAX_CELL and cell.y >= MIN_CELL and cell.y <= MAX_CELL


static func placement_error(cell: Vector2i, occupied: bool, cash: int, price: int) -> String:
	if not contains(cell):
		return "Vị trí nằm ngoài khu đất."
	if occupied:
		return "Ô này đã có công trình. Hãy chọn ô khác."
	if price < 0:
		return "Không thể xây công trình này."
	if cash < price:
		return "Chưa đủ tiền để xây."
	return ""


static func refund(price: int) -> int:
	return maxi(0, int(price / 2.0))
