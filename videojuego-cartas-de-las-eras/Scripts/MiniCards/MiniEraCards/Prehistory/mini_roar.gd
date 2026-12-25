extends "res://Scripts/MiniCards/MiniEraCards/mini_base_era_card.gd"

func _ready() -> void:
	mini_card_color = "#402a0ed2"
	era_color = "#7a3111"
	card_name = "CARD_ROAR_HORDE_NAME"
	card_img = preload("res://Images/Prehistory/rugidito.png")
	card_type = "UI_CARD_TYPE_ERA"
	era_name = "CARD_PREHISTORY_ERA"
	effect_name = "CARD_ROAR_HORDE_EFFECT"
	benefit = "MINI_CARD_ROAR_BENEFIT"
	penalization = "MINI_CARD_ROAR_PENALIZE"
	max_turns = 4
	
	# Ejecutar la inicialización de la base.
	super._ready()
