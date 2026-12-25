extends "res://Scripts/MiniCards/mini_base_card.gd"

func _ready() -> void:
	mini_card_color = "#473108eb"
	era_color = "#88692d"
	card_name = "CARD_THE_WALL_NAME"
	card_img = preload("res://Images/AcientAge/fortaleza.png")
	card_type = "UI_CARD_TYPE_BASIC"
	era_name = "CARD_ANCIENT_ERA"
	ability_name = "CARD_THE_WALL_ABILITY"
	ability_type = "CARD_ABILITY_ACTIVE_TYPE"
	max_hp = 20
	energy_cost = 2
	attack = 2
	defense = 13
	cooldown = 2
	
	# Ejecutar la inicialización de la base.
	super._ready()
