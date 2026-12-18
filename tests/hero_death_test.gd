# Run with: godot --headless --path . --script res://tests/hero_death_test.gd
extends SceneTree

var failures:int = 0

func check(condition:bool, message:String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	var game:Game_class = Game_class.new()
	var hero:Hero_class = Hero_class.new()
	var bot:Bot_class = Bot_class.new()
	hero.position = Vector2(40, 40)
	game.Player_link = hero
	game.BOTS_ARR.append(bot)
	for direction:Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		bot.position = hero.position + direction * 16
		check(not game.hero_hits_bot(hero, bot), "Touching edges must not kill the hero")
		bot.position = hero.position + direction * 14
		check(not game.hero_hits_bot(hero, bot), "Two pixels of margin must not kill")
		bot.position = hero.position + direction * 13
		check(game.hero_hits_bot(hero, bot), "A real overlap must kill from every side")
	bot.position = hero.position + Vector2(10, 10)
	check(not game.hero_hits_bot(hero, bot), "Diagonal collisions must use circle distance")
	bot.position = hero.position + Vector2(9, 9)
	check(game.hero_hits_bot(hero, bot), "Close diagonal overlap must be detected")
	bot.position = hero.position + Vector2.RIGHT * 12
	bot.state = bot.STATE_TRAPPED
	bot.escape_phase = Bot_class.EscapePhase.WAIT
	check(not game.hero_hits_bot(hero, bot), "A bot shaking inside its hole must not kill")
	bot.escape_phase = Bot_class.EscapePhase.CLIMB
	check(game.hero_hits_bot(hero, bot), "A climbing bot must still kill on overlap")
	bot.escape_phase = Bot_class.EscapePhase.WAIT
	bot.state = bot.STATE_IDLE
	bot.state = bot.STATE_DIE
	check(not game.hero_hits_bot(hero, bot), "A dying bot must not kill the hero")
	bot.state = bot.STATE_RESPAWN
	check(not game.hero_hits_bot(hero, bot), "A respawning bot must not kill the hero")
	bot.state = bot.STATE_IDLE
	game.pixel_font = PixelFont.new()
	game.LIVES = 2
	check(game.check_hero_bot_collision(), "A living bot should trigger death")
	check(hero.state == hero.STATE_DIE and game.LIVES == 1 and game.flow_busy and not game.gameplay_active, "Death must freeze gameplay and consume one life")
	game.begin_hero_death()
	check(game.LIVES == 1, "Repeated hits must not consume more lives")
	game.pixel_font.free()
	hero.ANIM.free()
	bot.ANIM.free()
	hero.free()
	bot.free()
	game.free()
	if failures == 0:
		print("Hero death tests passed")
	quit(1 if failures else 0)
