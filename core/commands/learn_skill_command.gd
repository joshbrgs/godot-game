class_name LearnSkillCommand
extends Command
## Spends one of the hero's points.

var skill_id: StringName


func _init(p_player_id: int, p_skill_id: StringName) -> void:
	super(p_player_id)
	skill_id = p_skill_id


func execute(game: Match) -> void:
	var hero := game.heroes.of(player_id)
	var skill := hero.kind().skill(skill_id) if hero else null
	if skill and hero.called and hero.can_learn(skill):
		game.heroes.learn(hero, skill)
