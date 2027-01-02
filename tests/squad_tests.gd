extends MatchTest


func test_soldiers_fall_for_good() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	var each := unit.health.maximum / 6
	_check(unit.squad.alive == 6, "starts with six")
	unit.health.take_damage(each * 0.5, 0)
	_check(unit.squad.alive == 6, "a wound kills nobody")
	unit.health.take_damage(each * 2.0, 0)
	_check(unit.squad.alive == 4 and unit.squad.multimesh.visible_instance_count == 4, "two fall")
	_check(is_equal_approx(unit.attacker.damage_multiplier, 4.0 / 6.0), "the rest hit less hard")
	unit.health.heal(1000.0)
	_check(unit.squad.alive == 4 and is_equal_approx(unit.health.current, each * 4), "healing brings nobody back")
	game.research.complete(0, game.research.get_technology(&"hardened_mail"))
	_check(unit.squad.alive == 4 and is_equal_approx(unit.health.maximum, each * 4 * 1.15), "nor does research")
	unit.health.take_damage(1000.0, 0)
	_check(unit.health.is_dead(), "and the last ones can die")


func test_kills_earn_ranks() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	var health := unit.health.maximum
	for i in 5:
		var victim := game.entities.spawn_unit(game.soldier, 1, Vector3(3, 0, i))
		game.combat.hit(unit.data.attack, unit.entity_id, victim.health, 1000.0)
	_check(unit.squad.rank == 2 and unit.squad.rank_name() == "Sergeant", "five squads make a sergeant (%d)" % unit.squad.rank)
	_check(is_equal_approx(unit.health.maximum, health * 1.24), "tougher")
	_check(absf(unit.attacker.damage_multiplier - 1.16) < 0.01, "and stronger (%s)" % unit.attacker.damage_multiplier)
	_check((unit.get_node("RankBadge") as Node3D).visible, "wears a badge")
	unit.squad.learn(100000.0)
	_check(unit.squad.rank_name() == "Captain", "nothing above captain")


func test_partial_kills_count() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	var victim := game.entities.spawn_unit(game.soldier, 1, Vector3(3, 0, 0))
	game.combat.hit(unit.data.attack, unit.entity_id, victim.health, victim.health.maximum / 2 / 10.0 / game.combat.battle_share(unit, victim, unit.data.attack))
	_check(victim.squad.alive == 3 and is_equal_approx(unit.squad.experience, 30.0), "half a squad, half its worth (%s)" % unit.squad.experience)


func test_veterans_beat_recruits() -> void:
	await _clear()
	var veteran := game.entities.spawn_unit(game.soldier, 0, Vector3(0, 0, 3))
	veteran.squad.learn(300.0)
	var recruit := game.entities.spawn_unit(game.soldier, 1, Vector3(0, 0, -3))
	var id := recruit.entity_id
	veteran.issue_order(UnitOrder.attack(id))
	await _until(func() -> bool: return not _fighting(id), 150.0)
	_check(not _fighting(id) and is_instance_valid(veteran) and not veteran.nerve.routing, "experience decides an even fight")


func test_rigged_people_up_close() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	var rig := unit.squad.rig()
	_check(rig != null and not unit.squad.is_rigged(), "soldiers have a rig, but no camera is near")
	rig.forced = true
	await _frames(2)
	_check(unit.squad.is_rigged() and unit.squad.layers == 0, "up close the rig is drawn instead of the blocks")
	var bodies := rig.get_children().filter(func(child: Node) -> bool: return child is Node3D)
	_check(bodies.size() == 6, "one body for each soldier (%d)" % bodies.size())
	var first := bodies[0] as Node3D
	_check(first.position.is_equal_approx(unit.squad.member(0).origin), "each stands where the squad puts him")
	_check(absf(first.scale.y * RiggedSquad.TALL - unit.squad.height_of(0)) < 0.15, "as tall as the blocks (%.2f)" % (first.scale.y * RiggedSquad.TALL))
	var carried := first.find_children("*", "BoneAttachment3D", true, false).map(func(held: BoneAttachment3D) -> StringName: return held.bone_name)
	_check(carried.has(RiggedSquad.RIGHT_HAND) and carried.has(RiggedSquad.LEFT_FOREARM) and "helmet" in _parts(first),
			"a sword in the hand, a shield on the arm and a helmet on the head (%s)" % [carried])
	unit.squad.show_gear(GearData.Slot.SHIELD, load("res://data/gear/kite_shield.tres") as GearData)
	var shield := first.find_children("*", "BoneAttachment3D", true, false).filter(
			func(held: BoneAttachment3D) -> bool: return held.bone_name == RiggedSquad.LEFT_FOREARM and not held.is_queued_for_deletion())
	_check(shield.size() == 1 and (shield[0] as Node).get_child(0).name == &"kite", "and a shield they find")
	var corpse := unit.squad.figure(2)
	_check(corpse != null and corpse.has_meta(&"falls_itself"), "the dead fall down by themselves")
	corpse.free()
	unit.health.take_damage(unit.health.maximum / 6 * 2.0, 0)
	await _frames(2)
	_check(bodies.filter(func(body: Node3D) -> bool: return body.visible).size() == 4, "the fallen are gone from the rig too")
	unit.squad.take_shape(Curse.BEAST)
	await _frames(2)
	_check(not unit.squad.is_rigged() and unit.squad.layers == 1, "blocks again in another shape")
	unit.squad.take_shape(null)
	unit.squad.set_horses(Unit.Horses.RIDDEN)
	await _frames(2)
	unit.squad.set_mounts(3, false)
	await _frames(2)
	_check(unit.squad.is_rigged() and rig.steed(0) != null and rig.steed(3) == null, "on horseback, those who have one")
	var seat := first.get_meta(&"seated") as Seated
	var hips := first.global_transform * seat.get_skeleton().get_bone_global_pose(seat.get_skeleton().find_bone(&"pelvis")).origin
	var saddle := rig.steed(0).global_transform * rig.steed(0).saddle().origin
	_check(seat.rides and hips.distance_to(saddle) < 0.1, "sit in the saddle (%s, %s)" % [hips, saddle])
	unit.squad.set_horses(Unit.Horses.LED)
	await _frames(2)
	_check(not seat.rides and rig.steed(1) != null and rig.steed(1).position.z > unit.squad.member(1).origin.z + 0.5, "or lead it behind them")



func test_archers_and_spearmen_fight_with_their_own_weapons() -> void:
	await _clear()
	var archers := game.entities.spawn_unit(load("res://data/units/archer.tres") as UnitData, 0, Vector3.ZERO)
	var spearmen := game.entities.spawn_unit(load("res://data/units/spearman.tres") as UnitData, 0, Vector3(6, 0, 0))
	archers.squad.rig().forced = true
	spearmen.squad.rig().forced = true
	await _frames(2)
	_check(archers.squad.is_rigged() and spearmen.squad.is_rigged(), "both have bodies up close")
	var archer := _first_body(archers)
	var bow := _held(archer)
	_check(bow != null and (bow.get_parent() as BoneAttachment3D).bone_name == RiggedSquad.LEFT_HAND
			and bow.transform.is_equal_approx(RiggedSquad.BOW_GRIP), "the bow in the left hand, string towards the archer")
	_check(not archer.find_children("*", "BoneAttachment3D", true, false).any(
			func(held: BoneAttachment3D) -> bool: return held.bone_name == RiggedSquad.LEFT_FOREARM), "and no shield")
	archers.squad.raise_weapons(0.5, 0)
	_check(_player(archer).current_animation == &"Pistol_Shoot", "archers shoot rather than swing")
	var spearman := _first_body(spearmen)
	var spear := _held(spearman)
	_check(spear != null and spear.transform.is_equal_approx(RiggedSquad.RIGHT_GRIP), "the spear carried upright")
	var carried := spear.global_basis.y.normalized()
	spearmen.squad.raise_weapons(0.5, 0)
	await _frames(9)
	# Towards -z, where the squad looks.
	var ahead := -spear.global_basis.y.normalized().z
	_check(_player(spearman).current_animation == &"Punch_Cross" and ahead > 0.85, "spearmen thrust, with the spear level (%.2f)" % ahead)
	await _frames(60)
	_check(spear.global_basis.y.normalized().angle_to(carried) < 0.5, "and carry it again afterwards")



func test_workers_with_bones_chop_with_an_axe() -> void:
	await _clear()
	var grove := Vector3(6, 0, 41)
	var worker := game.entities.spawn_unit(game.get_unit_data(&"worker"), 0, grove + Vector3(0, 0, -6))
	worker.squad.rig().forced = true
	game.commands.submit(GatherCommand.new(0, [worker.entity_id], Account.Kind.WOOD, grove))
	await _until(func() -> bool: return worker.is_working(), 30.0)
	await _frames(3)
	var body := _first_body(worker)
	var axe := body.find_children("*", "BoneAttachment3D", true, false).filter(func(held: BoneAttachment3D) -> bool:
			return held.bone_name == RiggedSquad.RIGHT_HAND and not held.is_queued_for_deletion())
	_check(worker.squad.is_rigged() and axe.size() == 1 and (axe[0] as Node).find_child("Axe", true, false) != null, "an axe in the hand")
	_check(_player(body).current_animation == RiggedSquad.CHOP, "swung at the tree (%s)" % _player(body).current_animation)
	_check(_player(body).get_animation(RiggedSquad.STRIKE).loop_mode == Animation.LOOP_NONE, "while a blow is still a single one")



func test_armour_they_wear_shows_on_their_bodies() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	unit.squad.rig().forced = true
	await _frames(2)
	_check("body_cloth" in _parts(_first_body(unit)), "soldiers wear no armour of their own")
	unit.squad.show_gear(GearData.Slot.ARMOR, load("res://data/gear/mail.tres") as GearData)
	var worn := _parts(_first_body(unit))
	_check("body_mail" in worn and not "body_cloth" in worn, "mail when they are given it, instead of what they wore")
	var mail := _part(_first_body(unit), "body_mail")
	_check(mail.skin != null and mail.get_node(mail.skeleton) is Skeleton3D and mail.skin.get_bind_count() > 50, "on the bones of the body, to bend with it")
	unit.squad.show_gear(GearData.Slot.ARMOR, load("res://data/gear/plate.tres") as GearData)
	worn = _parts(_first_body(unit))
	_check("body_plate" in worn and not "body_mail" in worn, "plate instead, not over it")
	var corpse := unit.squad.figure(1)
	_check(corpse != null and "body_plate" in _parts(corpse), "the dead keep it on")
	var lids := _part(corpse, "face_" + String((unit.squad.rig()._look_of(1) as Features).face))
	_check(lids.get_blend_shape_value(lids.find_blend_shape_by_name(&"blink")) > 0.9, "and their eyes are closed")
	corpse.free()
	unit.squad.show_gear(GearData.Slot.ARMOR, null)
	_check("body_cloth" in _parts(_first_body(unit)), "and their own clothes once it is taken off")
	for file in DirAccess.get_files_at("res://data/gear"):
		var piece := load("res://data/gear/" + file) as GearData
		_check(piece.slot != GearData.Slot.ARMOR or Outfits.has(piece.id), "there is a body for %s" % piece.id)


func test_every_kind_looks_like_itself_with_bones() -> void:
	await _clear()
	var legion := game.entities.spawn_unit(load("res://data/units/legionary.tres") as UnitData, 0, Vector3.ZERO)
	var berserkers := game.entities.spawn_unit(load("res://data/units/berserker.tres") as UnitData, 0, Vector3(6, 0, 0))
	var runts := game.entities.spawn_unit(load("res://data/units/runt.tres") as UnitData, 0, Vector3(-6, 0, 0))
	for unit: Unit in [legion, berserkers, runts]:
		unit.squad.rig().forced = true
	await _frames(2)
	_check(_carried(legion, RiggedSquad.LEFT_FOREARM)== "tower", "legionaries behind their tall shields")
	_check(_carried(berserkers, RiggedSquad.LEFT_HAND)== "axe" and _carried(berserkers, RiggedSquad.RIGHT_HAND)== "axe",
			"an axe in each hand of a berserker")
	_check(_carried(runts, RiggedSquad.LEFT_FOREARM) == "shield", "runts with the shield of their blocks")
	var cloth := func(unit: Unit) -> Color:
		var mesh := _first_body(unit).find_children("body_*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		return mesh.get_instance_shader_parameter(&"trousers")
	_check(cloth.call(legion) != cloth.call(berserkers), "and each in their own clothes")
	berserkers.squad.raise_weapons(0.5, 0)
	var first := _player(_first_body(berserkers)).current_animation
	berserkers.squad.raise_weapons(-0.1, 0)
	await _frames(60)
	berserkers.squad.raise_weapons(0.5, 0)
	_check(first == RiggedSquad.STRIKE and _player(_first_body(berserkers)).current_animation == RiggedSquad.LEFT_STRIKE,
			"berserkers strike with one axe and then the other")


func test_orcs_are_tall_and_dwarves_and_goblins_short() -> void:
	await _clear()
	var heights: Dictionary[StringName, float] = {}
	var x := -12.0
	for id: StringName in [&"soldier", &"ravager", &"hammerguard", &"runt"]:
		var unit := game.entities.spawn_unit(load("res://data/units/%s.tres" % id) as UnitData, 0, Vector3(x, 0, 0))
		unit.squad.rig().forced = true
		x += 8.0
		await _frames(2)
		var body := _first_body(unit)
		heights[id] = body.basis.y.length()
		if id == &"hammerguard":
			_check(body.basis.x.length() / body.basis.y.length() > 1.3, "dwarves broad for their height")
	_check(heights[&"ravager"] > heights[&"soldier"] * 1.15, "orcs taller than men (%s)" % heights)
	_check(heights[&"hammerguard"] < heights[&"soldier"] * 0.8 and heights[&"runt"] < heights[&"soldier"] * 0.7,
			"dwarves and goblins shorter")


func test_a_blow_with_the_left_is_the_mirror_of_one_with_the_right() -> void:
	var rig := load("res://art/people/animations/ual/UAL1_Standard.glb") as PackedScene
	RiggedSquad._prepare(rig)
	var right := rig.instantiate() as Node3D
	var left := rig.instantiate() as Node3D
	add_child(right)
	add_child(left)
	var skeleton := right.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var mirror := left.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var worst := 0.0
	var swung := 0.0
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone(&"hand_r")).origin
	for share: float in [0.2, 0.45, 0.7]:
		for pair: Array in [[right, RiggedSquad.STRIKE], [left, RiggedSquad.LEFT_STRIKE]]:
			var player := _player(pair[0])
			player.play(pair[1])
			player.seek(player.current_animation_length * share, true)
		for names: Array in [[&"hand_r", &"hand_l"], [&"foot_l", &"foot_r"], [&"Head", &"Head"]]:
			var at := skeleton.get_bone_global_pose(skeleton.find_bone(names[0])).origin
			var other := mirror.get_bone_global_pose(mirror.find_bone(names[1])).origin
			worst = maxf(worst, Vector3(-at.x, at.y, at.z).distance_to(other))
		swung = maxf(swung, skeleton.get_bone_global_pose(skeleton.find_bone(&"hand_r")).origin.distance_to(rest))
	_check(swung > 0.3, "the blow moves the hand (%.2f)" % swung)
	_check(worst < 0.03, "the left hand goes where the right one went, on the other side (%.3f)" % worst)
	right.free()
	left.free()


## What one of them carries on that bone, or "".
func _carried(unit: Unit, bone: StringName) -> String:
	for held: BoneAttachment3D in _first_body(unit).find_children("*", "BoneAttachment3D", true, false):
		if held.bone_name == bone and not held.is_queued_for_deletion():
			return held.get_child(0).name
	return ""


## The names of everything that somebody is made of.
func _parts(body: Node3D) -> Array[String]:
	var names: Array[String] = []
	for shown in body.find_children("*", "MeshInstance3D", true, false):
		if not shown.is_queued_for_deletion() and not shown.get_parent().is_queued_for_deletion():
			names.append(String(shown.name))
	return names


func _part(body: Node3D, part: String) -> MeshInstance3D:
	for shown: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if shown.name == part and not shown.is_queued_for_deletion() and not shown.get_parent().is_queued_for_deletion():
			return shown
	return null


func test_everyone_with_bones_has_a_face_of_their_own() -> void:
	await _clear()
	var soldier := load("res://data/units/soldier.tres") as UnitData
	var data := load("res://data/units/militia.tres") as UnitData
	var looks: Array[Features] = []
	for i in 40:
		looks.append(Features.roll(data, 17, i))
	_check(Features.roll(data, 17, 3).skin == looks[3].skin and Features.roll(data, 17, 3).hair == looks[3].hair,
			"each always looks the same")
	var skins := {}
	var hair := {}
	for look in looks:
		skins[look.skin] = true
		hair[look.hair] = true
	_check(skins.size() >= 4 and hair.size() >= 3, "but they are not all alike")
	var lord := soldier.duplicate() as UnitData
	lord.is_lord = true
	_check(Features.roll(lord, 1, 0).circlet and not Features.roll(soldier, 1, 0).circlet, "lords wear circlets")
	var scarred := func(kind: UnitData) -> int:
		var count := 0
		for i in 200:
			count += int(Features.roll(kind, 5, i).scarred)
		return count
	_check(scarred.call(data) < scarred.call(soldier) and scarred.call(soldier) < scarred.call(lord),
			"soldiers more scarred than villagers, lords most of all")
	var dwarves := load("res://data/units/hammerguard.tres") as UnitData
	var bearded := 0
	for i in 20:
		bearded += int(Features.roll(dwarves, 9, i).beard != &"")
	_check(bearded == 20, "every dwarf has a beard")
	var faces := {}
	for look in looks:
		faces[look.face] = true
		for part: String in ["head_", "face_"]:
			_check(StorybookModels.exists(Features.PARTS % (part + look.face)), "a %s for %s" % [part, look.face])
	_check(faces.size() >= 3, "heads of more than one build: %s" % [faces.keys()])
	var unit := game.entities.spawn_unit(data, 0, Vector3.ZERO)
	unit.squad.rig().forced = true
	await _frames(2)
	var names := _parts(_first_body(unit))
	_check(names.any(func(name: String) -> bool: return name.begins_with("head_")) and names.any(func(name: String) -> bool: return name.begins_with("face_"))
			and "mouth" in names, "a head with a face on: %s" % [names])

	var squad := game.entities.spawn_unit(soldier, 0, Vector3.ZERO)
	squad.squad.rig().forced = true
	await _frames(2)
	var body := _first_body(squad)
	var look := body.get_meta(&"look") as Features
	var mesh := body.find_children("body_*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_check(mesh.material_override is ShaderMaterial and mesh.get_instance_shader_parameter(&"skin") == look.skin, "their body is in their own colours")
	_check(mesh.get_instance_shader_parameter(&"team") == squad.squad.rig()._team, "with a scarf in their team's")
	var parts := _parts(body)
	_check("helmet" in parts, "a helmet on a soldier")
	_check(not parts.any(func(part: String) -> bool: return part.begins_with("hair_") and part != "hair_braid"), "and no hair through it")
	_check(not look.beard or String(look.beard) in parts, "but a beard below it")
	_check(("scar" in parts) == look.scarred, "and their scars")


func test_faces_show_how_people_feel() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(load("res://data/units/militia.tres") as UnitData, 0, Vector3.ZERO)
	var rig := unit.squad.rig()
	rig.forced = true
	await _frames(40)
	var mood := rig.mood_of(0)
	_check(mood.feeling == FaceMood.Feeling.CALM and mood.share(&"angry") < 0.5, "nobody is angry at nothing")
	unit.nerve.value = 0.1
	unit.nerve.routing = true
	await _frames(40)
	_check(mood.feeling == FaceMood.Feeling.AFRAID and mood.share(&"wide") > 0.5 and mood.share(&"sad") > 0.5, "those who run are afraid")
	var face := _part(_first_body(unit), "face_" + String(rig._look_of(0).face))
	_check(face.get_blend_shape_value(face.find_blend_shape_by_name(&"wide")) > 0.5, "and it shows on their faces")
	unit.nerve.routing = false
	unit.squad.show_flinch(0, 1.0, Vector3.BACK)
	await _frames(8)
	_check(mood.feeling == FaceMood.Feeling.HURT and mood.share(&"open") > 0.4, "a blow hurts")
	unit.squad.show_flinch(0, 0.0, Vector3.BACK)
	await _frames(60)
	rig.speak(1, "What I'd give for a warm tavern.")
	var widest := 0.0
	var least := 1.0
	for i in 50:
		await _frames(1)
		widest = maxf(widest, rig.mood_of(1).share(&"open"))
		least = minf(least, rig.mood_of(1).share(&"open"))
	_check(widest > 0.35 and least < 0.2, "a mouth opens and closes while it talks, %.2f to %.2f" % [least, widest])
	var blinks := 0
	for i in 400:
		await _frames(1)
		blinks += int(mood.share(&"blink") > 0.95)
	_check(blinks > 0, "everyone blinks")


func test_a_captain_with_bones_holds_what_the_player_gave_them() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(load("res://data/units/soldier.tres") as UnitData, 0, Vector3.ZERO)
	unit.stance = Unit.Stance.HOLD
	unit.squad.rig().forced = true
	await _frames(4)
	_check(_carried(unit, RiggedSquad.RIGHT_HAND)== "sword"
			and _carried(unit, RiggedSquad.LEFT_FOREARM) == "shield", "a soldier's own sword and shield")
	game.commands.submit(LeadCommand.new(0, unit.entity_id, true))
	game.characters.of(0).pack.append_array([&"greatsword", &"sword"])
	game.characters.hold(0, 0, false, &"greatsword")
	await _frames(12)
	_check(_carried(unit, RiggedSquad.RIGHT_HAND)== "greatsword" and _carried(unit, RiggedSquad.LEFT_FOREARM) == "",
			"the captain takes up a greatsword, which leaves no hand for the shield")
	game.characters.hold(0, 0, false, &"sword")
	game.characters.hold(0, 0, true, &"torch")
	await _frames(12)
	_check(_carried(unit, RiggedSquad.LEFT_HAND)== "torch", "a torch in the left")
	game.commands.submit(LeadCommand.new(0, unit.entity_id, false))
	await _frames(12)
	_check(_carried(unit, RiggedSquad.LEFT_FOREARM) == "shield" and _carried(unit, RiggedSquad.LEFT_HAND) == "",
			"and their shield again when nobody plays them")


func test_each_folk_has_a_helmet_of_its_own() -> void:
	await _clear()
	var at := 0.0
	var helmets := {}
	for id: StringName in [&"soldier", &"spearman", &"ironguard", &"hammerguard", &"shieldmaiden"]:
		var unit := game.entities.spawn_unit(load("res://data/units/%s.tres" % id) as UnitData, 0, Vector3(at, 0, 0))
		unit.squad.rig().forced = true
		at += 6.0
		await _frames(2)
		helmets[id] = _parts(_first_body(unit)).filter(func(part: String) -> bool: return part.begins_with("helmet"))[0]
	_check(helmets[&"soldier"] == "helmet" and helmets[&"spearman"] == "helmet_kettle"
			and helmets[&"ironguard"] == "helmet_great" and helmets[&"hammerguard"] == "helmet_dwarf"
			and helmets[&"shieldmaiden"] == "helmet_spectacle", "helmets by kind and folk: %s" % helmets)


func test_wights_with_bones_are_pale_light_that_floats() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(load("res://data/units/wight.tres") as UnitData, 0, Vector3.ZERO)
	unit.squad.rig().forced = true
	await _frames(3)
	var body := _first_body(unit)
	var meshes := body.find_children("*", "GeometryInstance3D", true, false)
	var ghostly := meshes.all(func(mesh: GeometryInstance3D) -> bool:
		var shader := mesh.material_override as ShaderMaterial
		var shining: bool = mesh.name.begins_with("face_") and mesh.get_instance_shader_parameter(&"shining") > 0.0
		return mesh is GPUParticles3D or shining or (shader != null and shader.shader.resource_path.ends_with("spirit.gdshader")))
	_check(ghostly, "everything on a wight is a spirit, or eyes that shine")
	_check(body.find_child("Wisps", true, false) != null, "mist comes off a wight")
	_check(body.position.y > unit.global_position.y + 0.1, "a wight floats: %.2f over %.2f" % [body.position.y, unit.global_position.y])


func test_monsters_look_like_what_they_are() -> void:
	await _clear()
	var at := 0.0
	var parts := {}
	var held := {}
	for id: StringName in [&"vampire", &"werewolf", &"troll", &"barrow_king", &"witch"]:
		var unit := game.entities.spawn_unit(load("res://data/units/%s.tres" % id) as UnitData, 0, Vector3(at, 0, 0))
		unit.squad.rig().forced = true
		at += 6.0
		await _frames(2)
		parts[id] = _parts(_first_body(unit))
		held[id] = _carried(unit, RiggedSquad.RIGHT_HAND)
	_check("fangs" in parts[&"vampire"] and "cape" in parts[&"vampire"] and "collar" in parts[&"vampire"], "a vampire: %s" % [parts[&"vampire"]])
	_check("head_wolf" in parts[&"werewolf"] and "body_fur" in parts[&"werewolf"] and held[&"werewolf"] == "", "a werewolf: %s, %s" % [parts[&"werewolf"], held[&"werewolf"]])
	_check("head_brute" in parts[&"troll"] and "lumps" in parts[&"troll"] and held[&"troll"] == "club", "a troll: %s, %s" % [parts[&"troll"], held[&"troll"]])
	_check("circlet" in parts[&"barrow_king"], "a barrow king is crowned: %s" % [parts[&"barrow_king"]])
	_check("hat_witch" in parts[&"witch"] and "body_robe" in parts[&"witch"], "a witch has a robe and a hat: %s" % [parts[&"witch"]])


func test_blows_come_from_all_sides_and_arms_follow() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(load("res://data/units/soldier.tres") as UnitData, 0, Vector3.ZERO)
	var rig := unit.squad.rig()
	rig.forced = true
	await _frames(3)
	var sides := {}
	for i in 30:
		rig._fights[1].begin(&"sword", false)
		sides[rig._fights[1].side] = true
	_check(sides.size() == 4, "a sword cuts from both sides and above, and thrusts: %s" % [sides.keys()])
	var body := rig._bodies[1]
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var hand := skeleton.find_bone(RiggedSquad.RIGHT_HAND)
	var path: Array[float] = []
	rig._play_strike(1)
	rig._fights[1].begin(&"sword", false)
	rig._fights[1].side = Swing.Side.RIGHT
	for i in 16:
		await _frames(1)
		path.append(skeleton.get_bone_global_pose(hand).origin.x)
	# Its right is at -x.
	_check(path.min() < -0.25 and path.max() > 0.0, "the hand goes right across: %.2f to %.2f" % [path.min(), path.max()])
	# Seen through one's own eyes: wherever the hand goes, the arm comes from one's own side, below.
	var arm := ViewArm.new()
	for kind: StringName in Strokes.POSES:
		for way: Array in Strokes.POSES[kind]:
			var wrist := Strokes.pose(way) * ViewArm.WRIST
			arm.reach(wrist)
			var fore := arm.parts()[0].transform
			_check(fore.origin.is_equal_approx(wrist) and (fore * Vector3(0, -ViewArm.LENGTH, 0)).y < maxf(wrist.y + 0.1, -0.1) and fore.basis.determinant() > 0.9,
					"%s: no elbow up in the air (%s)" % [kind, fore * Vector3(0, -ViewArm.LENGTH, 0)])
	arm.free()


func test_figures_from_afar_are_as_tall_as_people_up_close() -> void:
	for file in DirAccess.get_files_at("res://data/units"):
		var data := load("res://data/units/" + file) as UnitData
		if data.rig == null or data.is_cavalry(): # Whose figures sit on horses.
			continue
		var mesh := data.body_mesh
		_check(mesh.resource_path.get_file().get_basename() == file.get_basename(), "%s has a figure of its own" % file)
		_check(absf(mesh.get_aabb().end.y - data.rig_height) < data.rig_height * 0.3 and mesh.surface_get_array_len(0) / 3 < 1000,
				"%s: %.2f m tall for %.2f, with %d triangles" % [file, mesh.get_aabb().end.y, data.rig_height, mesh.surface_get_array_len(0) / 3])


func test_villagers_carry_pouches_and_bags_and_lords_wear_cloaks() -> void:
	var worker := load("res://data/units/worker.tres") as UnitData
	var carried := {}
	for i in 60:
		for part in Features.roll(worker, i, i % 7).gear:
			carried[part] = carried.get(part, 0) + 1
	_check(carried.get(&"pouch", 0) > 15 and carried.get(&"satchel", 0) > 5 and carried.get(&"knife", 0) > 5,
			"villagers carry things: %s" % carried)
	var lord := worker.duplicate() as UnitData
	lord.is_lord = true
	var cloaked := 0
	for i in 20:
		cloaked += int(&"cape" in Features.roll(lord, i, 0).gear)
	_check(cloaked > 8, "most lords wear a cloak: %d of 20" % cloaked)
	var wolf := worker.duplicate() as UnitData
	wolf.rig_folk = &"werewolf"
	_check(Features.roll(wolf, 3, 0).gear.is_empty(), "werewolves carry nothing")


func test_weapons_from_blender_are_in_the_hands_that_hold_them() -> void:
	for id: String in ["sword", "dagger", "greatsword", "axe", "great_axe", "hammer", "maul", "spear", "staff", "club", "torch"]:
		var weapon := load("res://art/models/weapons/%s.res" % id) as Mesh
		var held := load("res://art/models/hands/%s.res" % id) as Mesh
		_check(weapon.surface_get_array_len(0) > 300, "%s is shaped with care: %d" % [id, weapon.surface_get_array_len(0)])
		var reach := weapon.get_aabb()
		_check(held.get_aabb().grow(0.01).encloses(reach), "the hand holds all of the %s" % id)
		_check(reach.has_point(Vector3(0, 0.01, 0)) or reach.grow(0.03).has_point(Vector3.ZERO), "the %s's grip is at the origin" % id)
	_check(load("res://art/models/hands/draw.res") is Mesh, "a hand to draw the string with")
	for id: String in ["sword", "shield", "kite", "spell", "draw"]:
		var normals: PackedVector3Array = (load("res://art/models/hands/%s.res" % id) as Mesh).surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		var broken := 0
		for normal in normals:
			broken += int(absf(normal.length() - 1.0) > 0.05)
		_check(broken == 0, "the %s hand is shaded smooth with sound normals: %d broken" % [id, broken])


func test_ones_own_hands_are_in_ones_own_skin() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(load("res://data/units/militia.tres") as UnitData, 0, Vector3.ZERO)
	var skin := Captain.own_skin(unit)
	_check(skin.a == 1.0 and Color(skin, 1.0).is_equal_approx(Color(Features.roll(unit.data, unit.entity_id, 0).skin, 1.0)),
			"the hands of the one led are in their skin: %s" % skin)
	var ram := game.entities.spawn_unit(load("res://data/units/ram.tres") as UnitData, 0, Vector3(8, 0, 0))
	_check(Captain.own_skin(ram).a == 0.0, "nobody's own skin for those without bones")


func test_new_folks_have_looks_of_their_own() -> void:
	var data := load("res://data/units/militia.tres") as UnitData
	var furred := 0
	var glowing := 0
	var hatted := 0
	for folk: StringName in [&"werewolf", &"vampire", &"wight", &"undead", &"troll"]:
		var monster := data.duplicate() as UnitData
		monster.rig_folk = folk
		var look := Features.roll(monster, 7, 1)
		furred += int(look.furred)
		glowing += int(look.shining)
	var worker := load("res://data/units/worker.tres") as UnitData
	for i in 40:
		hatted += int(Features.roll(worker, i, i % 7).headwear != &"")
	_check(furred == 1 and glowing == 5, "only werewolves are furred, %d; all of them shine, %d" % [furred, glowing])
	_check(hatted > 5 and hatted < 35, "some villagers wear something on their heads: %d of 40" % hatted)


func _first_body(unit: Unit) -> Node3D:
	return unit.squad.rig().get_children().filter(func(child: Node) -> bool: return child is Node3D)[0]


func _held(body: Node3D) -> Node3D:
	return (body.get_meta(&"held") if body.has_meta(&"held") else null) as Node3D


func _player(body: Node3D) -> AnimationPlayer:
	return body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
