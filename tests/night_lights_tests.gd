extends MatchTest
## Torches, fire bowls and lanterns light a town at night, and nothing is lit by day.

## Seconds into a match that are late in the evening and early in the afternoon.
const NIGHT := (23.0 - DayNight.FIRST_HOUR) / 24.0 * DayNight.DAY_LENGTH
const AFTERNOON := (14.0 - DayNight.FIRST_HOUR) / 24.0 * DayNight.DAY_LENGTH


func start_match() -> void:
	await super()
	await _clear()


## Put up and finished at once: where a house may be built isn't what this is about.
func _place(id: StringName, cell: Vector2i, owner_id := 0) -> Building:
	var data := game.get_building_data(id)
	var building := game.entities.spawn_building(data, owner_id, cell, 0)
	building.add_work(data.build_time)
	return building


func test_towns_are_lit_at_night() -> void:
	var houses: Array[Building] = []
	for i in 3:
		houses.append(_place(&"house", Vector2i(-6 + i * 4, 0)))
	await _ticks(2)
	var lights := game.night_lights
	game.time_played = AFTERNOON
	lights.refresh()
	_check(lights.lit() == 0, "nothing is lit in the afternoon (%d)" % lights.lit())
	_check(lights.posts().size() == houses.size(), "but the lantern posts stand by day too")
	game.time_played = NIGHT
	lights.refresh()
	_check(lights.lit() >= houses.size(), "a lantern at each door at night (%d)" % lights.lit())
	_check(lights.lit() <= NightLights.MOST, "but no more lights than allowed")
	_check(lights.posts().size() == houses.size(), "a lantern post by each door (%d)" % lights.posts().size())
	for house in houses:
		var door := house.door(0.3)
		var near := lights.flames().any(func(flame: Array) -> bool:
			return Vector2(flame[0].x, flame[0].z).distance_to(Vector2(door.x, door.z)) < 1.6 and flame[0].y > door.y + 1.2)
		_check(near, "its lantern lit beside the door of the house at %s" % house.cells.position)
		var post_near := lights.posts().any(func(post: Transform3D) -> bool:
			var at := Vector2(post.origin.x, post.origin.z)
			return not house.footprint.has_point(at) and at.distance_to(Vector2(door.x, door.z)) < 1.3)
		_check(post_near, "and the post stands outside the house")
	await _ticks(2)
	var shining := lights.get_children().filter(func(light: Node) -> bool: return light is OmniLight3D and light.visible)
	_check(shining.all(func(light: OmniLight3D) -> bool: return light.light_energy > 0.0), "and they shine")
	game.time_played = 0.0
