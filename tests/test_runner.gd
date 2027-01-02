extends Node
## Headless tests that run the real sandbox map:
##   godot --headless --fixed-fps 30 --path . res://tests/test_runner.tscn [-- test_name ...]
## --fixed-fps runs the simulation as fast as the CPU allows. Exit code is the failure count.

const SUITES: Array[GDScript] = [
	preload("res://tests/building_tests.gd"),
	preload("res://tests/formation_tests.gd"),
	preload("res://tests/free_hands_tests.gd"),
	preload("res://tests/jobs_tests.gd"),
	preload("res://tests/quest_tests.gd"),
	preload("res://tests/army_orders_tests.gd"),
	preload("res://tests/section_tests.gd"),
	preload("res://tests/company_tests.gd"),
	preload("res://tests/feats_tests.gd"),
	preload("res://tests/beast_tests.gd"),
	preload("res://tests/kraken_tests.gd"),
	preload("res://tests/scar_tests.gd"),
	preload("res://tests/drill_tests.gd"),
	preload("res://tests/folk_tests.gd"),
	preload("res://tests/layout_tests.gd"),
	preload("res://tests/camp_tests.gd"),
	preload("res://tests/care_tests.gd"),
	preload("res://tests/combat_tests.gd"),
	preload("res://tests/faction_tests.gd"),
	preload("res://tests/tome_tests.gd"),
	preload("res://tests/spell_effects_tests.gd"),
	preload("res://tests/dig_tests.gd"),
	preload("res://tests/book_tests.gd"),
	preload("res://tests/cargo_tests.gd"),
	preload("res://tests/gear_tests.gd"),
	preload("res://tests/burial_tests.gd"),
	preload("res://tests/dark_tests.gd"),
	preload("res://tests/court_tests.gd"),
	preload("res://tests/character_tests.gd"),
	preload("res://tests/interior_tests.gd"),
	preload("res://tests/ability_tests.gd"),
	preload("res://tests/economy_tests.gd"),
	preload("res://tests/gather_tests.gd"),
	preload("res://tests/progression_tests.gd"),
	preload("res://tests/realm_tests.gd"),
	preload("res://tests/save_tests.gd"),
	preload("res://tests/siege_tests.gd"),
	preload("res://tests/squad_tests.gd"),
	preload("res://tests/victory_tests.gd"),
	preload("res://tests/founding_tests.gd"),
	preload("res://tests/rest_tests.gd"),
	preload("res://tests/captain_tests.gd"),
	preload("res://tests/bow_tests.gd"),
	preload("res://tests/companion_tests.gd"),
	preload("res://tests/hitbox_tests.gd"),
	preload("res://tests/duel_tests.gd"),
	preload("res://tests/relic_tests.gd"),
	preload("res://tests/stamina_tests.gd"),
	preload("res://tests/footwork_tests.gd"),
	preload("res://tests/ranks_tests.gd"),
	preload("res://tests/battle_pace_tests.gd"),
	preload("res://tests/fog_tests.gd"),
	preload("res://tests/look_tests.gd"),
	preload("res://tests/road_tests.gd"),
	preload("res://tests/night_tests.gd"),
	preload("res://tests/stalker_tests.gd"),
	preload("res://tests/swamp_tests.gd"),
	preload("res://tests/proving_tests.gd"),
	preload("res://tests/watch_tests.gd"),
	preload("res://tests/monster_tests.gd"),
	preload("res://tests/compass_tests.gd"),
	preload("res://tests/beast_bones_tests.gd"),
	preload("res://tests/garrison_tests.gd"),
	preload("res://tests/lord_tests.gd"),
	preload("res://tests/boat_tests.gd"),
	preload("res://tests/rampart_tests.gd"),
	preload("res://tests/wall_dressing_tests.gd"),
	preload("res://tests/night_lights_tests.gd"),
	preload("res://tests/ai_wall_tests.gd"),
	preload("res://tests/settlement_tests.gd"),
	preload("res://tests/delve_tests.gd"),
	preload("res://tests/curse_tests.gd"),
	preload("res://tests/spoils_tests.gd"),
	preload("res://tests/plunder_tests.gd"),
	preload("res://tests/legacy_tests.gd"),
	preload("res://tests/siege_days_tests.gd"),
	preload("res://tests/wanderer_tests.gd"),
	preload("res://tests/loot_tests.gd"),
	preload("res://tests/feel_tests.gd"),
	preload("res://tests/mount_tests.gd"),
	preload("res://tests/ladder_tests.gd"),
	preload("res://tests/goblin_tests.gd"),
	preload("res://tests/orc_elf_tests.gd"),
	preload("res://tests/dwarf_tests.gd"),
	preload("res://tests/vikingr_tests.gd"),
	preload("res://tests/empire_tests.gd"),
	preload("res://tests/collapse_tests.gd"),
	preload("res://tests/outlaw_tests.gd"),
	preload("res://tests/third_person_tests.gd"),
	preload("res://tests/wear_tests.gd"),
	preload("res://tests/sound_tests.gd"),
	preload("res://tests/ai_tests.gd"),
]


func _ready() -> void:
	var only := OS.get_cmdline_user_args()
	var failures := 0
	for script in SUITES:
		var suite: MatchTest = script.new()
		add_child(suite)
		for method in suite.get_method_list():
			var test_name: String = method.name
			if not test_name.begins_with("test_") or (only and test_name not in only):
				continue
			MatchSettings.settled = suite.settled
			# Suites that start their own map (isles, a seed, a size) set this, and every test after them would
			# otherwise inherit it: the AI economy test failed on isles left over from the boat tests.
			MatchSettings.current = MatchSettings.new()
			await suite.start_match()
			var before := suite.failures
			await suite.call(test_name)
			print("%s %s" % ["PASS" if suite.failures == before else "FAIL", test_name])
			await suite.end_match()
		failures += suite.failures
	print("%d failure(s)" % failures)
	get_tree().quit(failures)
