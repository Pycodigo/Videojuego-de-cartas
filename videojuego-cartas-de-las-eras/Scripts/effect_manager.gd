extends RefCounted
class_name EffectManager


# Convertir para que las cartas entiendan.
func get_era_name(era: CardEffect.EraBenefit) -> String:
	match era:
		CardEffect.EraBenefit.NONE:
			return ""
		CardEffect.EraBenefit.PREHISTORY:
			return "CARD_PREHISTORY_ERA"
		CardEffect.EraBenefit.ANCIENT:
			return "CARD_ANCIENT_ERA"
		CardEffect.EraBenefit.MEDIEVAL:
			return "CARD_MEDIEVAL_ERA"
		CardEffect.EraBenefit.INDUSTRIAL:
			return "CARD_REVOLUTION_ERA"
		CardEffect.EraBenefit.FUTURE:
			return "CARD_FUTURE_ERA"

	return ""
'''Para penalizaciones:
	NONE: Ninguna
	REST: Resto de eras excepto la indica en benefit
	PEHISTORY/Cualquier otra: era específica a penalizar'''
func get_penalize_era_name(era: CardEffect.EraPenalize) -> String:
	match era:
		CardEffect.EraPenalize.NONE, CardEffect.EraPenalize.REST:
			return ""
		CardEffect.EraPenalize.PREHISTORY:
			return "CARD_PREHISTORY_ERA"
		CardEffect.EraPenalize.ANCIENT:
			return "CARD_ANCIENT_ERA"
		CardEffect.EraPenalize.MEDIEVAL:
			return "CARD_MEDIEVAL_ERA"
		CardEffect.EraPenalize.INDUSTRIAL:
			return "CARD_REVOLUTION_ERA"
		CardEffect.EraPenalize.FUTURE:
			return "CARD_FUTURE_ERA"

	return ""

func is_valid_era(target, effect: CardEffect) -> bool:
	var benefit_name = get_era_name(effect.era_benefit)
	var penalize_name = get_penalize_era_name(effect.era_penalize)

	# Penalizar todas las eras excepto la beneficiada.
	if effect.era_penalize == CardEffect.EraPenalize.REST:
		return target.era_name != benefit_name

	# Penalizar una era concreta.
	if effect.era_penalize != CardEffect.EraPenalize.NONE:
		return target.era_name == penalize_name

	# Beneficiar una era concreta.
	if effect.era_benefit != CardEffect.EraBenefit.NONE:
		return target.era_name == benefit_name

	# Sin restricciones de era.
	return true

func _matches_effect_target(target, effect: CardEffect, source_era: String) -> bool:
	var is_ally = target.era_name == source_era
	var is_enemy = target.era_name != source_era

	if (effect.target_type & CardEffect.TargetType.ALLIES) != 0 and not is_ally:
		return false
	if (effect.target_type & CardEffect.TargetType.ENEMIES) != 0 and not is_enemy:
		return false
	return is_valid_era(target, effect)

# Actualizar visual defensa.
func _sync_defense_ui(target, value: int) -> void:
	target.defense_text.text = str(value)
	target.defense_zoom_text.text = str(value)
	target.def_num_detail.text = str(value)

func _apply_effects(effect: CardEffect, player_slots, ai_slots, source_era: String) -> void:
	var targets: Array = []

	if effect.effect_type not in CardEffect.EffectType.values():
		push_warning("Tipo de efecto no válido en carta de era.")
		return
	if effect.target_type == 0:
		push_warning("No hay ningún objetivo.")
		return
	# Comprobar que se puso número de ataque, defensa, etc.
	if effect.value == 0:
		push_warning("No hay ningún valor.")
		return

	# Conseguir objetivos.
	for slot in player_slots.get_children():
		if slot.occupied:
			targets.append(slot.current_card)
	for slot in ai_slots.get_children():
		if slot.occupied:
			targets.append(slot.current_card)

	# Diferenciar entre los que se benefician y perjudican.
	if (effect.target_type & CardEffect.TargetType.ALLIES) != 0:
		targets = targets.filter(func(target): return target.era_name == source_era)
	if (effect.target_type & CardEffect.TargetType.ENEMIES) != 0:
		targets = targets.filter(func(target): return target.era_name != source_era)
	targets = targets.filter(func(target): return is_valid_era(target, effect))

	if effect.target_count > 0 and targets.size() > effect.target_count:
		targets = targets.slice(0, effect.target_count)

	for target in targets:
		print("Carta: ", target.card_name,
			" | Era: ", target.era_name,
			" | Beneficio: ", get_era_name(effect.era_benefit),
			" | Penalización: ", effect.era_penalize)
		match effect.effect_type:
			CardEffect.EffectType.HEAL:
				pass
			CardEffect.EffectType.CHANGE_ATTACK:
				# Procurar que, en caso de resta, ataque se quede en 1.
				var target_value = maxi(1, target.actual_atk + effect.value)
				while target.actual_atk != target_value:
					if target.actual_atk < target_value:
						target.actual_atk += 1
					else:
						target.actual_atk -= 1

					target.attack_text.text = str(target.actual_atk)
					target.attack_zoom_text.text = str(target.actual_atk)
					target.atk_num_detail.text = str(target.actual_atk)
					await target.get_tree().create_timer(0.08).timeout
				target.attack_zoom_text.add_theme_color_override("font_color", Color.RED)
			CardEffect.EffectType.CHANGE_DEFENSE:
				var target_value = target.def_changed + effect.value
				while target.def_changed != target_value:
					if target.def_changed < target_value:
						target.def_changed += 1
					else:
						target.def_changed -= 1
					await target.get_tree().create_timer(0.08).timeout

				# Si ya estaba modificada la defensa (ej: la carta se había defendido).
				if target.def_used > 0:
					# Procurar que, en caso de resta, defensa se quede en 0, y no en negativo.
					var target_used = maxi(0, target.def_used + effect.value)
					while target.def_used != target_used:
						if target.def_used < target_used:
							target.def_used += 1
						else:
							target.def_used -= 1
						_sync_defense_ui(target, target.def_used)
						await target.get_tree().create_timer(0.08).timeout
				else:
					_sync_defense_ui(target, maxi(0, target.def_used))

				target.defense_zoom_text.add_theme_color_override("font_color", Color.BLUE)
			CardEffect.EffectType.CHANGE_HP:
				pass

func _apply_effect_to_card(effect: CardEffect, target, source_era: String) -> void:
	if effect.effect_type not in CardEffect.EffectType.values():
		push_warning("Tipo de efecto no válido en carta de era.")
		return
	if effect.target_type == 0:
		push_warning("No hay ningún objetivo.")
		return
	# Comprobar que se puso número de ataque, defensa, etc.
	if effect.value == 0:
		push_warning("No hay ningún valor.")
		return

	if not _matches_effect_target(target, effect, source_era):
		return

	print("Carta: ", target.card_name,
		" | Era: ", target.era_name,
		" | Beneficio: ", get_era_name(effect.era_benefit),
		" | Penalización: ", effect.era_penalize)

	match effect.effect_type:
		CardEffect.EffectType.HEAL:
			pass

		CardEffect.EffectType.CHANGE_ATTACK:
			# Procurar que, en caso de resta, ataque se quede en 1.
			var target_value = maxi(1, target.actual_atk + effect.value)

			while target.actual_atk != target_value:
				if target.actual_atk < target_value:
					target.actual_atk += 1
				else:
					target.actual_atk -= 1

				target.attack_text.text = str(target.actual_atk)
				target.attack_zoom_text.text = str(target.actual_atk)
				target.atk_num_detail.text = str(target.actual_atk)

				await target.get_tree().create_timer(0.08).timeout

			target.attack_zoom_text.add_theme_color_override("font_color", Color.RED)

		CardEffect.EffectType.CHANGE_DEFENSE:
			var target_value = target.def_changed + effect.value
			while target.def_changed != target_value:
				if target.def_changed < target_value:
					target.def_changed += 1
				else:
					target.def_changed -= 1
				await target.get_tree().create_timer(0.08).timeout

			# Si ya estaba modificada la defensa (ej: la carta se había defendido).
			if target.def_used > 0:
				# Procurar que, en caso de resta, defensa se quede en 0, y no en negativo.
				var target_used = maxi(0, target.def_used + effect.value)
				while target.def_used != target_used:
					if target.def_used < target_used:
						target.def_used += 1
					else:
						target.def_used -= 1
					_sync_defense_ui(target, target.def_used)
					await target.get_tree().create_timer(0.08).timeout
			else:
				_sync_defense_ui(target, maxi(0, target.def_used))

			target.defense_zoom_text.add_theme_color_override("font_color", Color.BLUE)

		CardEffect.EffectType.CHANGE_HP:
			pass

# Devolver valores a los originales.
func _revert_effects(effect: CardEffect, player_slots, ai_slots, source_era: String) -> void:
	var targets: Array = []

	for slot in player_slots.get_children():
		if slot.occupied:
			targets.append(slot.current_card)

	for slot in ai_slots.get_children():
		if slot.occupied:
			targets.append(slot.current_card)
	for target in targets:
		if not _matches_effect_target(target, effect, source_era):
			continue
		
		match effect.effect_type:
			CardEffect.EffectType.CHANGE_ATTACK:
				target.actual_atk = maxi(1, target.actual_atk - effect.value)
				target.attack_text.text = str(target.actual_atk)
				target.attack_zoom_text.text = str(target.actual_atk)
				target.atk_num_detail.text = str(target.actual_atk)
				target.attack_zoom_text.add_theme_color_override("font_color", Color.WHITE)

			CardEffect.EffectType.CHANGE_DEFENSE:
				var target_value = target.def_changed - effect.value
				print("Defensa objetivo al revertir: ", target_value)
				print("Defensa antes de revertir: ", target.def_changed)

				while target.def_changed != target_value:
					if target.def_changed > target_value:
						target.def_changed -= 1
					else:
						target.def_changed += 1

					await target.get_tree().create_timer(0.08).timeout
				print("Defensa después de revertir: ", target.def_changed)

				# Revertir también la defensa acumulada si ya se había defendido.
				if target.def_used > 0:
					var target_used = maxi(0, target.def_used - effect.value)

					while target.def_used != target_used:
						if target.def_used > target_used:
							target.def_used -= 1
						else:
							target.def_used += 1

						_sync_defense_ui(target, target.def_used)
						await target.get_tree().create_timer(0.08).timeout
				else:
					_sync_defense_ui(target, maxi(0, target.def_used))

				if target.def_changed == 0 and target.def_used == 0:
					target.defense_zoom_text.add_theme_color_override("font_color", Color.WHITE)
