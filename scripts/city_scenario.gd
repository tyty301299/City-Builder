class_name CityScenario
extends RefCounted
## Stable objective/event IDs. Rewards are committed independently of presentation.

const CAMPAIGN: CityCampaign = preload("res://content/campaign.tres")
const STABLE_CYCLES: int = 3
const MEDALS := ["Đô thị 400 dân", "Phố xanh", "Thành phố thịnh vượng"]


static func challenge(map: DataMap, economy: CityEconomy) -> Dictionary:
	var stage := map.city_medals
	if stage >= MEDALS.size():
		return {"title": "Thành phố kiểu mẫu", "caption": "3/3 HUY CHƯƠNG", "status": "Đã hoàn thành mọi thử thách", "line": "Tiếp tục chỉnh trang khu phố theo ý thích.", "category": 4, "progress": 1.0}
	var goal := 400
	var value := mini(map.population, economy.target_population)
	var category := 1
	var text := "%d/400 cư dân" % value
	var hint := "Nâng cấp nhà và nối thêm đường để đón 400 cư dân."
	if stage == 0 and mini(economy.power, economy.water) < 400:
		category = 3
		hint = "Tăng công suất điện và nước lên 400 rồi mở rộng nhà ở."
	elif stage == 1:
		goal = 20
		value = economy.homes_with_park
		category = 4
		text = "%d/20 nhà gần công viên" % value
		hint = "Đưa công viên đến gần 20 nhà đã nối đường. Xem lớp Công viên để tìm khu còn thiếu."
	elif stage == 2:
		goal = 800
		category = 3 if mini(economy.power, economy.water) < goal else 1
		var healthy := economy.happiness >= 90 and economy.revenue(map.population) >= economy.upkeep
		if not healthy:
			value = mini(value, goal - 1)
		text = "%d/800 dân · %d/90%% · %s" % [map.population, economy.happiness, "đủ thu" if economy.revenue(map.population) >= economy.upkeep else "đang lỗ"]
		hint = "Đạt 800 dân, hài lòng từ 90% và thu đủ chi. Ưu tiên dịch vụ và công viên."
	return {"title": MEDALS[stage], "caption": "THỬ THÁCH %d/3" % (stage + 1), "status": text, "line": hint, "category": category, "progress": clampf(float(value) / goal, 0.0, 1.0)}


static func current(map: DataMap) -> Dictionary:
	if map.is_creative():
		return {}
	for objective: Dictionary in CAMPAIGN.objectives:
		if not map.completed_objectives.has(str(objective.id)):
			return objective
	return {}


static func next_story(map: DataMap) -> Dictionary:
	if map.is_creative():
		return {}
	for story: Dictionary in CAMPAIGN.stories:
		if map.seen_stories.has(str(story.id)):
			continue
		if str(story.after).is_empty() or map.completed_objectives.has(str(story.after)):
			return story
	return {}


static func acknowledge(map: DataMap, id: String) -> bool:
	var pending: Dictionary = next_story(map)
	if pending.is_empty() or str(pending.id) != id:
		return false
	map.seen_stories.append(id)
	return true


static func uses_stability(objective: Dictionary) -> bool:
	return str(objective.get("rule", "")) in ["neighborhood", "district", "town"]


static func conditions_met(objective: Dictionary, map: DataMap, economy: CityEconomy) -> bool:
	match str(objective.get("rule", "")):
		"roads": return economy.connected_roads.size() >= 5
		"homes": return economy.connected_houses >= 2
		"services": return economy.power >= 32 and economy.water >= 32
		"neighbors": return map.population >= 20 and economy.target_population >= map.population
		"green": return economy.homes_with_park >= 1
		"neighborhood": return _stable(map, economy, 50, 0) and economy.homes_with_park >= 1
		"commerce": return economy.commercial_income > 0 and economy.commercial_revenue(map.population) > 0
		"shared_green": return economy.homes_with_park >= 2
		"district": return _stable(map, economy, 100, 80)
		"capacity": return economy.housing_capacity >= 200 and economy.power >= 200 and economy.water >= 200
		"town": return _stable(map, economy, 200, 80)
		"square": return economy.community_squares > 0
	return false


static func validate_stability(map: DataMap, economy: CityEconomy) -> void:
	var objective: Dictionary = current(map)
	if not uses_stability(objective) or not conditions_met(objective, map, economy):
		map.stable_cycles = 0


static func advance(map: DataMap, economy: CityEconomy, settled: bool) -> int:
	if map.is_creative():
		return 0
	validate_stability(map, economy)
	var objective: Dictionary = current(map)
	if settled and objective.is_empty() and map.city_medals < MEDALS.size() and challenge(map, economy).progress >= 1.0:
		map.city_medals += 1
		map.cash = mini(2000000000, map.cash + 500)
		return 500
	if settled and uses_stability(objective) and conditions_met(objective, map, economy):
		map.stable_cycles = mini(STABLE_CYCLES, map.stable_cycles + 1)
	var reward: int = 0
	while not objective.is_empty() and conditions_met(objective, map, economy):
		if uses_stability(objective) and map.stable_cycles < STABLE_CYCLES:
			break
		reward += int(objective.reward)
		map.completed_objectives.append(str(objective.id))
		map.stable_cycles = 0
		objective = current(map)
	map.cash = mini(2000000000, map.cash + reward)
	return reward


static func guidance(map: DataMap, economy: CityEconomy) -> Dictionary:
	if map.is_creative():
		return {"title": "Thành phố theo ý anh", "caption": "XÂY TỰ DO" if map.play_mode == "sandbox" else "KHÁM PHÁ BẢN MẪU", "line": "Xây miễn phí, mở tất cả công trình. Nhà vẫn cần đường, điện và nước để đón cư dân.", "status": economy.need(map), "category": 3, "progress": 0.0}
	var objective: Dictionary = current(map)
	if objective.is_empty():
		return challenge(map, economy)
	var status: String = ""
	var category: int = int(objective.category)
	var progress: float = 0.0
	match str(objective.rule):
		"roads":
			status = "%d/5 ô đường đã nối · Gồm 3 ô khởi đầu" % mini(5, economy.connected_roads.size())
			progress = minf(1.0, economy.connected_roads.size() / 5.0)
		"homes":
			status = "%d/2 căn nhà cạnh đường vào" % mini(2, economy.connected_houses)
			progress = minf(1.0, economy.connected_houses / 2.0)
		"services":
			status = "Điện %d/32 · Nước %d/32" % [mini(32, economy.power), mini(32, economy.water)]
			progress = (mini(32, economy.power) + mini(32, economy.water)) / 64.0
		"neighbors":
			status = "%d/20 cư dân · %s" % [mini(20, map.population), economy.need(map)]
			progress = minf(1.0, map.population / 20.0)
		"green", "shared_green":
			var needed: int = 1 if str(objective.rule) == "green" else 2
			status = "%d/%d nhà có khoảng xanh · Phạm vi 3 ô" % [mini(needed, economy.homes_with_park), needed]
			progress = minf(1.0, float(economy.homes_with_park) / needed)
		"commerce":
			status = "Cửa hàng cần cạnh đường · Doanh thu hiện $%d/kỳ" % economy.commercial_revenue(map.population)
		"capacity":
			status = "Nhà %d/200 · Điện %d/200 · Nước %d/200" % [mini(200, economy.housing_capacity), mini(200, economy.power), mini(200, economy.water)]
			progress = (mini(200, economy.housing_capacity) + mini(200, economy.power) + mini(200, economy.water)) / 600.0
			if economy.housing_capacity < 200 and economy.power >= 200 and economy.water >= 200:
				category = 1
		"square": status = "Đài phun nước cần cạnh đường và trong 3 ô quanh nhà."
		_:
			var goal: int = 50 if str(objective.rule) == "neighborhood" else (100 if str(objective.rule) == "district" else 200)
			status = "%d/%d dân · %d/3 kỳ cân đối" % [mini(goal, map.population), goal, map.stable_cycles]
			progress = minf(1.0, map.population / float(goal)) * 0.7 + map.stable_cycles / 3.0 * 0.3
			if goal >= 100 and economy.happiness < 80:
				status += " · Cần hài lòng 80%"
				category = 4
	if economy.target_population < economy.housing_capacity and str(objective.rule) in ["neighbors", "neighborhood", "district", "town"]:
		status = economy.need(map)
		category = 3
	if map.population > economy.target_population:
		status = economy.need(map)
		category = 3
	return {"title": str(objective.title), "caption": "CHƯƠNG %d · %d/%d" % [int(objective.chapter), map.completed_objectives.size() + 1, CAMPAIGN.objectives.size()], "line": "%s: %s" % [objective.speaker, objective.line], "status": status, "category": category, "progress": progress}


static func _stable(map: DataMap, economy: CityEconomy, population: int, happiness: int) -> bool:
	return map.population >= population and economy.target_population >= map.population and economy.happiness >= happiness and economy.revenue(map.population) >= economy.upkeep
