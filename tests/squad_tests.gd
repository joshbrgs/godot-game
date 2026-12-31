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
	_check(absf(first.scale.y * 1.83 - unit.squad.height_of(0)) < 0.15, "as tall as the blocks (%.2f)" % (first.scale.y * 1.83))
	var carried := first.find_children("*", "BoneAttachment3D", true, false).map(func(held: BoneAttachment3D) -> StringName: return held.bone_name)
	_check(carried.has(RiggedSquad.RIGHT_HAND) and carried.has(RiggedSquad.LEFT_FOREARM) and carried.has(RiggedSquad.HEAD),
			"a sword in the hand, a shield on the arm and a helmet on the head (%s)" % [carried])
	unit.squad.show_gear(GearData.Slot.SHIELD, load("res://data/gear/kite_shield.tres") as GearData)
	var shield := first.find_children("*", "BoneAttachment3D", true, false).filter(
			func(held: BoneAttachment3D) -> bool: return held.bone_name == RiggedSquad.LEFT_FOREARM and not held.is_queued_for_deletion())
	_check(shield.size() == 1 and ((shield[0] as Node).get_child(0) as MeshInstance3D).mesh.resource_path.ends_with("kite.res"), "and a shield they find")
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
	_check(not unit.squad.is_rigged(), "and on horseback")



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
	spearmen.squad.raise_weapons(0.5, 0)
	await _frames(1)
	_check(_player(spearman).current_animation == &"Punch_Cross" and spear.transform.is_equal_approx(RiggedSquad.THRUSTS[&"spear"]),
			"spearmen thrust, with the spear along the arm")
	await _frames(40)
	_check(spear.transform.is_equal_approx(RiggedSquad.RIGHT_GRIP), "and carry it again afterwards")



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
	var worn := func() -> Array:
		var skeleton := _first_body(unit).find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		return skeleton.get_children().filter(func(child: Node) -> bool:
				return child.name == Outfits.WORN and not child.is_queued_for_deletion())
	_check((worn.call() as Array).is_empty(), "soldiers wear no armour of their own")
	unit.squad.show_gear(GearData.Slot.ARMOR, load("res://data/gear/mail.tres") as GearData)
	var mail: Array = worn.call()
	_check(mail.size() == 1 and (mail[0] as MeshInstance3D).mesh.resource_path.ends_with("mail.res"), "mail when they are given it")
	var outfit := mail[0] as MeshInstance3D if mail else null
	_check(outfit != null and outfit.skin != null and outfit.get_node(outfit.skeleton) is Skeleton3D
			and outfit.skin.get_bind_count() > 50, "on the bones of the body, to bend with it")
	_check(outfit != null and outfit.mesh.get_surface_count() == 2 and outfit.get_surface_override_material(1) != outfit.get_surface_override_material(0),
			"with sleeves in the colour of their clothes")
	if outfit:
		# Grime in whole numbers, wear after the point: see tools/bake_outfit.gd.
		var weather: PackedVector2Array = outfit.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		var grimy := 0
		var worn_bright := 0
		for each in weather:
			grimy += int(each.y >= 128.0)
			worn_bright += int(fposmod(each.y, 1.0) > 0.5)
		_check(grimy > weather.size() / 20 and worn_bright > 0 and grimy < weather.size(),
				"dirty in places and rubbed bright on edges, %d and %d of %d" % [grimy, worn_bright, weather.size()])
	unit.squad.show_gear(GearData.Slot.ARMOR, load("res://data/gear/plate.tres") as GearData)
	var plate: Array = worn.call()
	_check(plate.size() == 1 and (plate[0] as MeshInstance3D).mesh.resource_path.ends_with("plate.res"), "plate instead, not over it")
	var corpse := unit.squad.figure(1)
	_check(corpse != null and corpse.find_child(Outfits.WORN, true, false) != null, "the dead keep it on")
	corpse.free()
	unit.squad.show_gear(GearData.Slot.ARMOR, null)
	_check((worn.call() as Array).is_empty(), "and nothing once it is taken off")
	_check(Outfits.covers_head(&"mail", &"") and not Outfits.covers_head(&"padded", &""), "mail has a hood, padding none")
	var dwarves := game.entities.spawn_unit(load("res://data/units/hammerguard.tres") as UnitData, 0, Vector3(8, 0, 0))
	dwarves.squad.rig().forced = true
	await _frames(2)
	var own := _first_body(dwarves).find_child(Outfits.WORN, true, false) as MeshInstance3D
	_check(own != null and own.mesh.resource_path.ends_with("mail_dwarf.res"), "dwarves in their own cut of the mail of their kind")
	dwarves.squad.show_gear(GearData.Slot.ARMOR, load("res://data/gear/padded.tres") as GearData)
	own = _first_body(dwarves).find_children(Outfits.WORN, "", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())[0]
	_check(own.mesh.resource_path.ends_with("padded.res"), "and in plain padding, as no dwarf has cut that")


func test_every_kind_looks_like_itself_with_bones() -> void:
	await _clear()
	var legion := game.entities.spawn_unit(load("res://data/units/legionary.tres") as UnitData, 0, Vector3.ZERO)
	var berserkers := game.entities.spawn_unit(load("res://data/units/berserker.tres") as UnitData, 0, Vector3(6, 0, 0))
	var runts := game.entities.spawn_unit(load("res://data/units/runt.tres") as UnitData, 0, Vector3(-6, 0, 0))
	for unit: Unit in [legion, berserkers, runts]:
		unit.squad.rig().forced = true
	await _frames(2)
	_check(_carried(legion, RiggedSquad.LEFT_FOREARM).ends_with("tower.res"), "legionaries behind their tall shields")
	_check(_carried(berserkers, RiggedSquad.LEFT_HAND).ends_with("axe.res") and _carried(berserkers, RiggedSquad.RIGHT_HAND).ends_with("axe.res"),
			"an axe in each hand of a berserker")
	_check(_carried(runts, RiggedSquad.LEFT_FOREARM).ends_with("shield.res"), "runts with the shield of their blocks")
	var cloth := func(unit: Unit) -> Color:
		var mesh := _first_body(unit).find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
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


## The model one of them carries on that bone, or "".
func _carried(unit: Unit, bone: StringName) -> String:
	for held: BoneAttachment3D in _first_body(unit).find_children("*", "BoneAttachment3D", true, false):
		if held.bone_name == bone and not held.is_queued_for_deletion():
			return ((held.get_child(0) as MeshInstance3D).mesh as Mesh).resource_path
	return ""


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
			count += int(not Features.roll(kind, 5, i).scars.is_empty())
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
		_check(ResourceLoader.exists(Features.PARTS % ("visage_" + look.face)), "a face sculpted for %s" % look.face)
	_check(faces.size() >= 3, "faces of more than one build: %s" % [faces.keys()])
	var old := 0
	for i in 40:
		old += int(Features.roll(lord, 3, i).face == &"old")
	_check(old > 3, "some lords have lived long, and it shows: %d of 40" % old)
	var troll := data.duplicate() as UnitData
	troll.rig_folk = &"troll"
	_check(Features.roll(troll, 1, 0).face == &"", "trolls keep their own faces")
	var unit := game.entities.spawn_unit(data, 0, Vector3.ZERO)
	unit.squad.rig().forced = true
	await _frames(2)
	var names: Array[String] = []
	for attached: BoneAttachment3D in _first_body(unit).find_children("*", "BoneAttachment3D", true, false):
		var shown := attached.get_child(0) as MeshInstance3D
		if shown and shown.mesh:
			names.append(shown.mesh.resource_path.get_file().get_basename())
			if shown.mesh.resource_path.get_file().begins_with("visage_"):
				_check((shown.material_override as ShaderMaterial).shader.resource_path.ends_with("skin_part.gdshader"),
						"a face is lit as skin is")
	_check(names.any(func(name: String) -> bool: return name.begins_with("visage_"))
			and names.any(func(name: String) -> bool: return name.begins_with("brows_")), "a face from Blender on: %s" % [names])

	var squad := game.entities.spawn_unit(soldier, 0, Vector3.ZERO)
	squad.squad.rig().forced = true
	await _frames(2)
	var body := _first_body(squad)
	var look := body.get_meta(&"look") as Features
	var mesh := body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_check(mesh.get_surface_override_material(0) is ShaderMaterial and mesh.get_instance_shader_parameter(&"skin") == look.skin,
			"their body is in their own colours")
	_check(mesh.get_surface_override_material(1) == mesh.get_surface_override_material(0)
			and mesh.get_instance_shader_parameter(&"team") == squad.squad.rig()._team,
			"joints and all, with their team at the waist")
	var parts := body.find_children("*", "BoneAttachment3D", true, false).map(func(at: Node) -> String:
		var shown := at.get_child(0) as MeshInstance3D
		return shown.mesh.resource_path if shown and shown.mesh else "")
	_check(parts.any(func(path: String) -> bool: return path.ends_with("helmet.res")), "a helmet on a soldier")
	_check(not parts.any(func(path: String) -> bool: return path.contains("people/hair_") and not path.ends_with("hair_braid.res")),
			"and no hair through it")
	if look.beard:
		_check(parts.any(func(path: String) -> bool: return path.ends_with(String(look.beard) + ".res")), "but a beard below it")
	_check(parts.filter(func(path: String) -> bool: return path.ends_with("scar.res")).size() == look.scars.size(), "and their scars")


func test_a_captain_with_bones_holds_what_the_player_gave_them() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(load("res://data/units/soldier.tres") as UnitData, 0, Vector3.ZERO)
	unit.stance = Unit.Stance.HOLD
	unit.squad.rig().forced = true
	await _frames(4)
	_check(_carried(unit, RiggedSquad.RIGHT_HAND).ends_with("sword.res")
			and _carried(unit, RiggedSquad.LEFT_FOREARM).ends_with("shield.res"), "a soldier's own sword and shield")
	game.commands.submit(LeadCommand.new(0, unit.entity_id, true))
	game.characters.of(0).pack.append_array([&"greatsword", &"sword"])
	game.characters.hold(0, 0, false, &"greatsword")
	await _frames(12)
	_check(_carried(unit, RiggedSquad.RIGHT_HAND).ends_with("greatsword.res") and _carried(unit, RiggedSquad.LEFT_FOREARM) == "",
			"the captain takes up a greatsword, which leaves no hand for the shield")
	game.characters.hold(0, 0, false, &"sword")
	game.characters.hold(0, 0, true, &"torch")
	await _frames(12)
	_check(_carried(unit, RiggedSquad.LEFT_HAND).ends_with("torch.res"), "a torch in the left")
	game.commands.submit(LeadCommand.new(0, unit.entity_id, false))
	await _frames(12)
	_check(_carried(unit, RiggedSquad.LEFT_FOREARM).ends_with("shield.res") and _carried(unit, RiggedSquad.LEFT_HAND) == "",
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
		helmets[id] = _carried(unit, RiggedSquad.HEAD).get_file()
	_check(helmets[&"soldier"] == "helmet.res" and helmets[&"spearman"] == "helmet_kettle.res"
			and helmets[&"ironguard"] == "helmet_great.res" and helmets[&"hammerguard"] == "helmet_dwarf.res"
			and helmets[&"shieldmaiden"] == "helmet_spectacle.res", "helmets by kind and folk: %s" % helmets)


func test_wights_with_bones_are_pale_light_that_floats() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(load("res://data/units/wight.tres") as UnitData, 0, Vector3.ZERO)
	unit.squad.rig().forced = true
	await _frames(3)
	var body := _first_body(unit)
	var meshes := body.find_children("*", "GeometryInstance3D", true, false)
	var ghostly := meshes.all(func(mesh: GeometryInstance3D) -> bool:
		var shader := mesh.material_override as ShaderMaterial
		var shining := mesh.material_override is BaseMaterial3D and (mesh.material_override as BaseMaterial3D).emission_enabled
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
		var names: Array[String] = []
		for attached: BoneAttachment3D in _first_body(unit).find_children("*", "BoneAttachment3D", true, false):
			var shown := attached.get_child(0) as MeshInstance3D
			if shown and shown.mesh:
				names.append(shown.mesh.resource_path.get_file().get_basename())
		parts[id] = names
		held[id] = _carried(unit, RiggedSquad.RIGHT_HAND).get_file()
	_check((parts[&"vampire"] as Array).any(func(name: String) -> bool: return name.begins_with("fangs")) and &"cape" in parts[&"vampire"]
			and (parts[&"vampire"] as Array).any(func(name: String) -> bool: return name.begins_with("eyes_")), "a vampire: %s" % [parts[&"vampire"]])
	_check(&"wolf_head" in parts[&"werewolf"] and not &"face" in parts[&"werewolf"] and held[&"werewolf"] == ""
			and &"mane" in parts[&"werewolf"] and &"tail" in parts[&"werewolf"] and parts[&"werewolf"].count(&"claw") == 8,
			"a werewolf: %s, %s" % [parts[&"werewolf"], held[&"werewolf"]])
	_check(&"tusks" in parts[&"troll"] and &"troll_brow" in parts[&"troll"] and &"troll_lumps" in parts[&"troll"]
			and held[&"troll"] == "club.res", "a troll: %s, %s" % [parts[&"troll"], held[&"troll"]])
	_check(&"circlet" in parts[&"barrow_king"], "a barrow king is crowned: %s" % [parts[&"barrow_king"]])
	_check(&"hood" in parts[&"witch"], "a witch is hooded: %s" % [parts[&"witch"]])


func test_bodies_remember_where_they_stood_and_where_their_hems_are() -> void:
	var rig := (load("res://art/people/animations/ual/UAL1_Standard.glb") as PackedScene).instantiate()
	var mesh := rig.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var copy := RiggedSquad._regioned_of(mesh.mesh, mesh.skin)
	var arrays := copy.surface_get_arrays(0)
	var format: int = copy.surface_get_format(0)
	var hems := (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
	var hemmed := 0
	for color in hems:
		if color.g > 0.5:
			hemmed += 1
	_check(format & Mesh.ARRAY_FORMAT_CUSTOM0 and format & Mesh.ARRAY_FORMAT_CUSTOM1, "rest position and facing ride with the body")
	_check(hemmed > 50 and hemmed < hems.size() / 2, "some of the body is hem: %d of %d" % [hemmed, hems.size()])
	rig.free()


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
		glowing += int(look.eyes_glow.a > 0.0)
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
