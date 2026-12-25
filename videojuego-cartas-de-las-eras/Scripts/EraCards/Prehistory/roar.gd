extends "res://Scripts/EraCards/base_era_card.gd"

func _ready() -> void:
	card_name = "CARD_ROAR_HORDE_NAME"
	era_name = "CARD_PREHISTORY_ERA"
	effect = {
		"name": "CARD_ROAR_HORDE_EFFECT",
		"benefit": "CARD_ROAR_HORDE_BENEFIT",
		"penalization": "CARD_ROAR_HORDE_PENALIZE"
	}
	var effect_atk_allies = preload("res://Resources/Effects/roar_attack_allies.tres")
	var effect_atk_enemies = preload("res://Resources/Effects/roar_attack_enemies.tres")
	var effect_def_enemies = preload("res://Resources/Effects/roar_defense_enemies.tres")
	# Añadir.
	card_effects.append(effect_atk_allies)
	card_effects.append(effect_atk_enemies)
	card_effects.append(effect_def_enemies)
	max_turns = 4
	base_turns = 4
	
	# Ejecutar la inicialización de la base.
	super._ready()
