extends Control

# Nodos del jugador.
@onready var player = $Player
@onready var player_hand = $Player/Hand
@onready var player_deck = $Player/Deck
@onready var player_slots = $Player/Slots
@onready var player_discard_slot = $Player/Slots/SlotDiscard
@onready var player_energy_bar = $Player/EnergyBatteryBar
@onready var player_core = $Player/HpCore

# Nodos de la IA.
@onready var ai = $AI
@onready var ai_hand = $AI/Hand
@onready var ai_slots = $AI/Slots
@onready var ai_discard_slot = $AI/Slots/SlotDiscard
@onready var ai_energy_bar = $AI/EnergyBatteryBar
@onready var ai_core = $AI/HpCore
# Baraja de IA.
var ai_deck

# Slot de era.
@onready var era_slot = $SlotEra

# Otros nodos.
@onready var reset_btn = $ResetBtn
@onready var finish_turn_btn = $FinishTurnBtn
@onready var turn_lbl = $Label
@onready var actions_border = $ActionsBorder
@onready var actions_lbl = $ActionsBorder/ActionsLabel
@onready var actions_num = $ActionsBorder/ActionsNumber
@onready var atk_indicator = $Player/AtkIndicator

# Cartas a robar al inicio.
var start_draw: int = 7

# Ruta baraja IA.
var ai_complete_path
var ai_complete_paths: Array = []

# Evita que se haga zoom en las cartas cuando se arrastra.
var card_is_dragging: bool = false
var last_total_angle: float = 0.0
# Pausar las acciones del jugador mientras esté en zoom.
var pause_while_zoom: bool = false

# Mandar si es jugador o bot.
var is_player: bool
# Turno del jugador o bot.
var is_ai_turn: bool = false
# Carta del jugador que ataca.
var attacking_card = null
var pause_while_deciding: bool = false

# Cartas que se defienden.
var defending_cards: Array = []

# Contadores.
var turn_cnt: int = 0
var max_actions: int = 3
var current_actions: int

var stats_show: bool = false

# Comprobar si se jugó una carta de era en el turno del respectivo jugador.
var era_card_played_this_turn: bool = true
# Guardar la carta de era activa.
var active_era_card = null


func _ready() -> void:
	# Decir el turno actual.
	turn_lbl.text = "Turno " + str(turn_cnt)
	finish_turn_btn.disabled = true
	# Poner el botón de reiniciar.
	var tween = create_tween()
	tween.tween_property(reset_btn, "position:x", 0, 0.3)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(finish_turn_btn, "position:x", 0, 0.3)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	
	# Esperar un frame para asegurar que todo esté cargado.
	await get_tree().process_frame
	# Ruta de las barajas IA.
	var ai_path = "res://Scenes/AIDecks/"
	var dir = DirAccess.open(ai_path)
	if not dir:
		print("Error: La carpeta de la barajas no existe.")
		return
	# Pillar los archivos.
	var ai_deck_files = dir.get_files()
	
	for ai_deck_name in ai_deck_files:
		# Comprobar si no termina en .tscn.
		if not ai_deck_name.ends_with(".tscn"):
			continue
	
		ai_complete_path = ai_path + ai_deck_name
		ai_complete_paths.append(ai_complete_path)
	
	
	# Elegir (al azar) la baraja de IA.
	var pick_ai_random = ai_complete_paths[randi_range(0, ai_complete_paths.size() - 1)]
	print("Pick_AI_random: ", pick_ai_random)
	var ai_random = load(pick_ai_random)
	ai_deck = ai_random.instantiate()
	# Poner la posición correctamente.
	ai_deck.position = Vector2(40, 30)
	# Añadir como hijo.
	ai.add_child(ai_deck)
	print("Baraja IA: ", ai_deck)
	
	# Mandar si robar cartas con una baraja u otra (para que no se confunda).
	if player_deck:
		draw_starting_hand(start_draw, player_deck, player_hand)
		is_player = true
	if ai_deck:
		await draw_starting_hand(start_draw, ai_deck, ai_hand)
		is_player = false
		await _AI_fill_slots()
		finish_turn_btn.disabled = false
		
	#Inicialmente, al no tener cartas en slots, el botón de finalizar turno está deshabilitado.
	'''update_finish_turn_btn()
	turn_label.visible = false
	turn_owner.visible = false
	deployment_phase = true'''
	
	# Mostrar botón de reset solo si hay cartas en los slots y estamos en preparación.
	#reset_btn.visible = turn == 1 and not first_player_turn_done and has_cards_in_slots()
	
	# Solo en el primer turno: decidir al azar quién empieza.
	#is_player_turn = randi() % 2 == 0
	#cnt_actions = 1
	
	#era_slot.occupied = false
	#era_slot.current_era = null
	
	var viewport_size = get_viewport().get_visible_rect().size
	print(viewport_size)  # Vector2(ancho, alto)


# Repartir n cartas desde la baraja.
func draw_starting_hand(n: int, deck, hand):
	for i in range(n):
		var card = deck.draw_card()
		# Guardar posición global de la baraja.
		var start_pos = deck.global_position
		hand.add_child(card)
		print(card.get_parent())
		card.global_position = start_pos  # Colocar sobre la baraja.
		card.original_position_global = card.global_position # Guardar posición.
			
		# Poner la mano en abanico.
		organize_hand()
		organize_hand_AI()
		
		# Pausa entre robos para efecto visual.
		await get_tree().create_timer(0.15).timeout


# Organiza la mano del jugador en abanico.
func organize_hand() -> void:
	if pause_while_deciding:
		return
	
	# Pillar todas las cartas de la mano.
	var player_total = player_hand.get_child_count()
	# Cartas que quedan en la mano.
	var valid_total: int = 0
	# Índices de las cartas (para reorganizar).
	var j: int = 0
	
	if player_total == 0:
		print("La mano del jugador está vacía.")
		return
		
	# Altura máxima del 'abanico'.
	var curve_hand_height: float = 25.0
	# Ángulo máximo de una carta.
	var max_angle: float = 15.0
	# Ancho de la mano.
	var hand_width = player_hand.size.x
	print("Hand width:", player_hand.size.x)
	print("Cartas:", player_hand.get_child_count())
	# Espacio entre cartas (base).
	var base_spacing_cards: float = 120.0
	# Por si no cambia.
	var spacing_cards = base_spacing_cards
	
	# Primero averiguar cuántas cartas hay realmente.
	for card in player_hand.get_children():
		if card.in_hand and not card.is_dragging:
			valid_total += 1
	
	# Recalcular el espacio entre cartas en caso de que se pase del ancho disponible.
	if (valid_total - 1) * base_spacing_cards > hand_width and valid_total > 1:
		spacing_cards = hand_width / (valid_total - 1)
	
	for i in range(player_total):
		# Obtener una carta.
		var card = player_hand.get_child(i)
		if not card.in_hand or card.is_dragging or card.is_in_slot:
			print("If not: In hand ", card.in_hand, " Is dragging ", card.is_dragging)
			continue # Solo ajustar cartas que siguen en la mano.
		
		print("If: In hand ", card.in_hand, " Is dragging ", card.is_dragging)
		print("Steal: ", card.in_hand)
		
		# Rotación de la carta en la mano. Va de 0 a 1, por lo que la primera iría, en un principio, en 0.5
		var hand_ratio: float = 0.5
		# Altura variable.
		var y := -curve_hand_height
		# Sumamos la mitad del ancho de la mano (para que no se vaya tanto).
		var center_x: float = hand_width / 2.0
		# Posición horizontal.
		var x := center_x
		# Rotación del 'abanico'.
		var rot: float = 0.0
		
		if valid_total > 1:
			# Recalculamos la rotación de cada carta dependiendo de cuántas hayan.
			hand_ratio = float(j) / (float(valid_total) - 1.0)
			# Calcular posición.
			x = center_x + (j - (valid_total-1)/2.0) * spacing_cards
			print(j, " -> ", hand_ratio)
			# Calcular altura.
			y = -sin(hand_ratio * PI) * curve_hand_height
			print("Card height: ", y)
			# Calcular sus rotaciones.
			rot = (hand_ratio - 0.5) * 2 * max_angle
			print("hand_width: ", hand_width, " | spacing_cards: ", spacing_cards, " | player_total: ", player_total)
		
		var local_pos = Vector2(x, y)
		print(local_pos)
		print(card.card_name, " actual: ", card.position)
		print(card.card_name, " destino: ", local_pos)
		# Mover las cartas a la mano de forma fluida.
		var tween = create_tween()
		tween.tween_property(card, "position", local_pos, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.set_parallel().tween_property(card, "rotation_degrees", rot, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		
		card.hand_index = j
		j += 1
		
		card.hand_position = local_pos
		# Al final, guarda la posición y rotación.
		tween.tween_callback(func():
			card.original_position_global = card.global_position
			card.hand_rotation = rot
		)


# Organiza la mano de la IA en abanico.
func organize_hand_AI() -> void:
	# Pillar todas las cartas de la mano.
	var ai_total = ai_hand.get_child_count()
	# Cartas que quedan en la mano.
	var valid_total: int = 0
	# Índices de las cartas (para reorganizar).
	var j: int = 0
	
	if ai_total == 0:
		print("La mano de la IA está vacía.")
		return
		
	# Altura máxima del 'abanico'.
	var curve_hand_height: float = 25.0
	# Ángulo máximo de una carta.
	var max_angle: float = 15.0
	# Ancho de la mano.
	var hand_width = ai_hand.size.x
	print("Hand width:", ai_hand.size.x)
	print("Cartas:", ai_hand.get_child_count())
	# Espacio entre cartas (base).
	var base_spacing_cards: float = 120.0
	# Por si no cambia.
	var spacing_cards = base_spacing_cards
	# Recalcular el espacio entre cartas en caso de que se pase del ancho disponible.
	if (ai_total - 1) * base_spacing_cards > hand_width and ai_total > 1:
		spacing_cards = hand_width / (ai_total - 1)
	
	# Primero averiguar cuántas cartas hay realmente.
	for card in ai_hand.get_children():
		if card.in_hand and not card.is_dragging:
			valid_total += 1
	
	for i in range(ai_total):
		# Obtener una carta.
		var card = ai_hand.get_child(i)
		if not card.in_hand or card.is_dragging or card.is_in_slot:
			print("AI: If not: In hand ", card.in_hand, " Is dragging ", card.is_dragging)
			continue # Solo ajustar cartas que siguen en la mano.
		
		print("AI If: In hand ", card.in_hand, " Is dragging ", card.is_dragging)
		print("AI Steal: ", card.in_hand)
		
		# Rotación de la carta en la mano. Va de 0 a 1, por lo que la primera iría, en un principio, en 0.5
		var hand_ratio: float = 0.5
		# Altura variable.
		var y := -curve_hand_height
		# Sumamos la mitad del ancho de la mano (para que no se vaya tanto).
		var center_x: float = hand_width / 2.0
		# Posición horizontal.
		var x := center_x
		# Rotación del 'abanico'.
		var rot: float = 0.0
		
		if valid_total > 1:
			# Recalculamos la rotación de cada carta dependiendo de cuántas hayan.
			hand_ratio = float(j) / (float(valid_total) - 1.0)
			# Calcular posición.
			x = center_x + (j - (valid_total-1)/2.0) * spacing_cards
			print(j, " -> ", hand_ratio)
			# Calcular altura.
			y = sin(hand_ratio * PI) * curve_hand_height
			print("Card height: ", y)
			# Calcular sus rotaciones.
			rot = (hand_ratio - 0.5) * 2 * max_angle
			print("hand_width: ", hand_width, " | spacing_cards: ", spacing_cards, " | ai_total: ", ai_total)
		
		var local_pos = Vector2(x, y - 200)
		print(local_pos)
		print(card.card_name, " IA actual: ", card.position)
		print(card.card_name, " IA destino: ", local_pos)
		print("ORGANIZE: ", card.card_name, " | Destino: ", rot)
		# Mover las cartas a la mano de forma fluida.
		var tween = create_tween()
		tween.tween_property(card, "position", local_pos, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.set_parallel().tween_property(card, "rotation_degrees", rot, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		
		card.hand_index = j
		j += 1
		
		card.hand_position = local_pos
		# Al final, guarda la posición y rotación.
		tween.tween_callback(func():
			card.original_position_global = card.global_position
			card.hand_rotation = rot
		)

# Poner las cartas de los slots del jugador en mano.
func _on_reset_btn_pressed() -> void:
	# Pillar las cartas del jugador en juego.
	var player_cards_slots: Array = []
	for slot in player_slots.get_children():
		if slot == player_discard_slot:
			continue
		if slot.occupied:
			player_cards_slots.append(slot.current_card)
	
	# LLamar a la función para cada carta.
	for player_card in player_cards_slots:
		player_card._return_to_hand()

# Elegir la mejor carta.
func choose_card_to_play() -> Control:
	var best_card = null
	var best_value = -INF
	
	# Comprobar que la IA tiene cartas en la mano.
	var ai_total = ai_hand.get_child_count()
	if ai_total == 0:
		print("La mano de la IA está vacía.")
		return best_card
	
	var valid_cards: Array = []
	
	# Solo mira las cartas válidas que SEAN normales (están en la mano).
	for card in ai_hand.get_children():
		if card.is_era_type:
			continue
		if not card.in_hand or card.is_in_slot:
			continue
		
		valid_cards.append(card)
	
	for card in valid_cards:
		# Comprobar que el coste no es mayor que la energía restante a usar en un solo turno.
		if card.energy_cost > ai_energy_bar.energy:
			continue
		
		# Evitar dividir entre 0.
		var cost_div: float = card.energy_cost
		if cost_div <= 0:
			cost_div = 1
		# Fórmula en turno de preparación (recordar poner un match para cada era después).
		var score = (card.base_attack * 2 + (card.max_hp + card.base_defense)) / cost_div
		
		if score > best_value:
			best_value = score
			best_card = card
	
	if best_card != null:
		print("Mejor carta: ", best_card.card_name)
	return best_card

func _AI_fill_slots() -> void:
	while true:
		# Si no hay cartas en mano, no efectuar.
		if ai_hand.get_child_count() == 0:
			break
		var card = choose_card_to_play()
		if card == null:
			break
		if not await _AI_place_card_in_slot(card):
			break

# Colocar la mejor carta de la IA en un slot.
func _AI_place_card_in_slot(ai_best_card) -> bool:
	if ai_best_card == null:
		return false
	# Buscar todos los slots de IA disponibles.
	for slot in ai_slots.get_children():
		if slot.slot_owner == slot.SlotOwner.AI and not slot.occupied and slot.try_place_card(ai_best_card):
			ai_best_card.is_in_slot = true
			ai_best_card.in_hand = false
			ai_best_card.current_slot = slot
			
			organize_hand_AI()
			await _AI_setup_cards(ai_best_card, slot)
			if active_era_card != null:
				for effect in active_era_card.card_effects:
					await active_era_card.effect_manager._apply_effect_to_card(
						effect,
						ai_best_card,
						active_era_card.era_name
					)
			return true
		print("Padre de la carta: ", ai_best_card.get_parent().name)
		print("Rotación inicial: ", ai_best_card.rotation_degrees)
	
	# Todos los slots estaban ocupados.
	print("Ningún slot está libre.")
	return false

# Colocar la mejor carta de era en slot.
func _AI_place_era_card_in_slot(ai_era_card) -> bool:
	print("IA intenta jugar era: ", ai_era_card.card_name)
	print("Era jugada este turno: ", era_card_played_this_turn)
	
	if ai_era_card == null:
		return false
	
	print("Slot ocupado: ", era_slot.occupied)
	print("Carta actual del slot: ", era_slot.current_card)
	# Si había carta de era, se descarta.
	if active_era_card != null and not era_card_played_this_turn:
		active_era_card._discard_era_card()
		active_era_card = null
	# Comprobar que pueda meter la carta.
	if era_slot.try_place_card(ai_era_card):
		# Declarar que la carta de era es la que usamos.
		ai_era_card.is_in_slot = true
		ai_era_card.in_hand = false
		ai_era_card.current_slot = era_slot
		era_card_played_this_turn = true
		active_era_card = ai_era_card
		
		await _AI_setup_era_card(ai_era_card, era_slot)
		# Aplicar efectos.
		if ai_era_card.card_effects:
			for effect in ai_era_card.card_effects:
				print("Aplicando efectos...")
				ai_era_card.effect_manager._apply_effects(effect, player_slots, ai_slots, ai_era_card.era_name)
		return true
	
	# No hubo éxito.
	print("No se pudo colocar carta de era.")
	return false

# Comprobar que los slots de la IA contienen cartas.
func AI_slots_have_cards() -> bool:
	for ai_slot in ai_slots.get_children():
		if ai_slot == ai_discard_slot:
			continue
		
		# Hay al menos una carta en juego.
		if ai_slot.occupied:
			return true

	return false

# Comprobar que los slots del jugador contienen cartas.
func player_slots_have_cards() -> bool:
	for player_slot in player_slots.get_children():
		if player_slot == player_discard_slot:
			continue
		
		# Hay al menos una carta en juego.
		if player_slot.occupied:
			return true

	return false

# Evaluar qué acción usa la IA.
func AI_evaluate_action() -> void:
	# Pillar las cartas del jugador y la IA en juego.
	var player_cards_slots: Array = []
	var ai_cards_slots: Array = []
	await _AI_fill_slots()

	for slot in player_slots.get_children():
		if slot == player_discard_slot:
			continue
		if slot.occupied:
			print(slot.current_card.card_name, " HP: ", slot.current_card.current_hp)
			player_cards_slots.append(slot.current_card)

	for ai_slot in ai_slots.get_children():
		if ai_slot == ai_discard_slot:
			continue

		if ai_slot.occupied:
			ai_cards_slots.append(ai_slot.current_card)
	
	# Generar todas las interacciones entre cartas.
	for ai_card in ai_cards_slots:
		# No tener en cuenta cartas que cuesten más de la energía disponible.
		if ai_card.energy_cost > ai_energy_bar.energy:
			continue
		# Comprobar que quedan acciones.
		if current_actions <= 0:
			return
		
		var best_target = null
		var best_value_atk = -INF
		# Calcular amenaza del jugador a nivel defensivo.
		var max_threat: float = 0.0
		var threat: float = 0.0
		var defense_score: float = 0.0
		# Calcular si vale la pena hacer daño al núcleo.
		var core_atk_score: float = 0.0

		for player_card in player_cards_slots:
			# Evitar meter cartas descartadas.
			if player_card.current_hp <= 0:
				continue
			
			print("Carta bot: ", ai_card.card_name, " / Carta jugador: ", player_card.card_name)
			
			# Daño que haría la IA contra la carta rival.
			var damage = max(0, ai_card.actual_atk - player_card.def_used)

			# Daño que recibiría la IA.
			var resistance = max(0, player_card.actual_atk - ai_card.base_defense)
			var damage_taken = player_card.actual_atk

			# Ver si puede la IA destruir la carta rival.
			var can_kill = damage >= player_card.current_hp

			# Guardar la mayor amenaza encontrada.
			max_threat = max(max_threat, resistance)
			threat = max(threat, player_card.actual_atk)

			var attack_score: float = 0.0

			if can_kill:
				attack_score = 10 + (damage * 2.0 - ai_card.energy_cost)
			else:
				attack_score = damage * 2.0 - ai_card.energy_cost

			print(
				"Carta bot: ", ai_card.card_name,
				" / Carta jugador: ", player_card.card_name,
				" / Daño: ", damage,
				" / Puede matar: ", can_kill
			)

			print("Puntuación ataque: ", attack_score)
			
			# Guardar la mejor carta para atacar según la puntuación.
			if attack_score > best_value_atk:
				best_value_atk = attack_score
				best_target = player_card

		# Comprobar si la carta moriría sin defender y defendiendo sobrevive.
		var avoid_lose_card = threat >= ai_card.current_hp and max_threat < ai_card.current_hp

		if avoid_lose_card:
			defense_score = 10 + ((threat - max_threat) * 2.0 - ai_card.energy_cost)
		else:
			defense_score = (threat - max_threat) * 2.0 - ai_card.energy_cost

		print(
			"Carta bot: ", ai_card.card_name,
			" / Amenaza máxima: ", max_threat,
			" / Puntuación defensa: ", defense_score
		)
		
		if best_target != null:
			if best_value_atk > defense_score:
				ai_card.action_clicked = 1

				await ai_card._activate_action()

				# Atacar al objetivo.
				await best_target.receive_damage(ai_card.actual_atk)
				print("Carta rival: ", ai_card.card_name, " ataca a ", best_target.card_name, ".")
				print("Después del ataque: ", best_target.card_name, " HP: ", best_target.current_hp)
				await ai_card._cannot_use_card()
			else:
				ai_card.action_clicked = 2
				await ai_card._activate_action()
				
				ai_card.temporary_def = maxi(0, ai_card.base_defense + ai_card.def_changed)
				var target_defense = maxi(0, ai_card.def_used + ai_card.temporary_def)
				while ai_card.def_used != target_defense:
					if ai_card.def_used < target_defense:
						ai_card.def_used += 1
					else:
						ai_card.def_used -= 1
					ai_card.defense_text.text = str(ai_card.def_used)
					ai_card.defense_zoom_text.text = str(ai_card.def_used)
					ai_card.def_num_detail.text = str(ai_card.def_used)
					await get_tree().create_timer(0.08).timeout
				
				# Cambiar color.
				ai_card.defense_zoom_text.add_theme_color_override("font_color", Color.BLUE)
				defending_cards.append(ai_card)
				print("Carta rival: ", ai_card.card_name, " se defiende.")
		else:
			# Ver si el jugador tiene cartas.
			var player_total = player_hand.get_child_count()
			# Decidir si atacar o no al núcleo.
			core_atk_score = (ai_card.actual_atk * 10.0) - ai_card.energy_cost - (player_total * 5.0)
			defense_score  = 180 - ai_core.current_hp   # Sube cuando current_hp baja.
			
			if defense_score > core_atk_score:
				ai_card.action_clicked = 2
				await ai_card._activate_action()
				
				ai_card.temporary_def = maxi(0, ai_card.base_defense + ai_card.def_changed)
				var target_defense = maxi(0, ai_card.def_used + ai_card.temporary_def)
				while ai_card.def_used != target_defense:
					if ai_card.def_used < target_defense:
						ai_card.def_used += 1
					else:
						ai_card.def_used -= 1
					ai_card.defense_text.text = str(ai_card.def_used)
					ai_card.defense_zoom_text.text = str(ai_card.def_used)
					ai_card.def_num_detail.text = str(ai_card.def_used)
					await get_tree().create_timer(0.08).timeout
				
				# Cambiar color.
				ai_card.defense_zoom_text.add_theme_color_override("font_color", Color.BLUE)
				defending_cards.append(ai_card)
				print("Carta rival: ", ai_card.card_name, " se defiende.")
			else:
				ai_card.action_clicked = 1
				# Esperar a que termine la animación.
				await ai_card._activate_action()

				# Atacar al núcleo.
				await player_core.receive_damage(ai_card.actual_atk)
				player_core.update_fragments()
				print("Carta rival: ", ai_card.card_name, " ataca al núcleo del jugador.")
				print("Vida después del ataque: ", player_core.current_hp)
				await ai_card._cannot_use_card()
		
		current_actions -= 1
		ai_energy_bar.spend_energy(ai_card.energy_cost)
		
		# Actualizar lo visual.
		actions_num.text = str(current_actions)
		await get_tree().create_timer(0.08).timeout
		if current_actions == 0:
			# Poner texto a rojo.
			actions_lbl.add_theme_color_override("font_color", Color.RED)
			actions_num.add_theme_color_override("font_color", Color.RED)
			await _pass_turn()
			return
	# No puede hacer nada más.
	await _pass_turn()

func AI_evaluate_era() -> void:
	print("Evaluando cartas de era...")
	# Si se jugó una carta de era en ese turno, no hace nada.
	if era_card_played_this_turn:
		return

	# Guardar mejor carta de era.
	var best_score: float = 0.0
	var best_era_card = null
	# Pillar las cartas del jugador, IA, y el slot de era en juego.
	var player_cards_slots: Array = []
	var ai_cards_slots: Array = []

	for slot in player_slots.get_children():
		if slot == player_discard_slot:
			continue
		if slot.occupied:
			player_cards_slots.append(slot.current_card)

	for ai_slot in ai_slots.get_children():
		if ai_slot == ai_discard_slot:
			continue

		if ai_slot.occupied:
			ai_cards_slots.append(ai_slot.current_card)

	# Obtener carta de era activa.
	var active_era = null
	if era_slot.occupied:
		active_era = era_slot.current_card

	# Conseguir las cartas de era que tenga la IA en mano.
	var ai_era_cards: Array = []
	for card in ai_hand.get_children():
		if not card.in_hand or card.is_in_slot:
			continue

		if card.is_era_type:
			ai_era_cards.append(card)

	# Si no hay cartas de era en mano, no hace nada con esto.
	if ai_era_cards.is_empty():
		return

	# Recorrer las cartas de era.
	for era_card in ai_era_cards:

		# Comprobar si la era ya existe en cualquier carta del tablero.
		var era_already_exists: bool = false

		if active_era != null and active_era.era_name == era_card.era_name:
			era_already_exists = true

		for player_card in player_cards_slots:
			if player_card.is_era_type and player_card.era_name == era_card.era_name:
				era_already_exists = true
				break

		if not era_already_exists:
			for ai_card in ai_cards_slots:
				if ai_card.is_era_type and ai_card.era_name == era_card.era_name:
					era_already_exists = true
					break
		if era_already_exists:
			print("La era ", era_card.era_name, " ya existe en el tablero. La IA no la juega.")
			continue

		var score: int = 0
		'''Puntuación según cuánto beneficie y penalize a la IA y al jugador.
		La idea: mirar si a la IA le beneficia más que al jugador.
		Fórmula a usar: score = (beneficio IA - penalización IA) - (benficio jugador - penalización jugador)'''
		var ai_benefit: int = 0
		var ai_penalize: int = 0
		var player_benefit: int = 0
		var player_penalize: int = 0

		for ai_card in ai_cards_slots:
			# Comprobar que la era de cada carta coincide con la carta de era.
			if ai_card.era_name == era_card.era_name:
				ai_benefit += 2
			else:
				ai_penalize += 2
		for player_card in player_cards_slots:
			# Comprobar que la era de cada carta coincide con la carta de era.
			if player_card.era_name == era_card.era_name:
				player_benefit += 1
			else:
				player_penalize += 1

		# Hacer cálculos de puntuación.
		score = (ai_benefit - ai_penalize) - (player_benefit - player_penalize)
		if ai_benefit > ai_penalize and score > 0:
			if score > best_score:
				best_score = score
				best_era_card = era_card

	if best_era_card != null:
		var active_score: float = 0.0

		if active_era != null:
			var active_ai_benefit: int = 0
			var active_ai_penalize: int = 0
			var active_player_benefit: int = 0
			var active_player_penalize: int = 0

			for ai_card in ai_cards_slots:
				# Comprobar que la era de cada carta coincide con la carta de era.
				if ai_card.era_name == active_era.era_name:
					active_ai_benefit += 2
				else:
					active_ai_penalize += 2
			for player_card in player_cards_slots:
				# Comprobar que la era de cada carta coincide con la carta de era.
				if player_card.era_name == active_era.era_name:
					active_player_benefit += 1
				else:
					active_player_penalize += 1

			active_score = (active_ai_benefit - active_ai_penalize) - (active_player_benefit - active_player_penalize)

			# Comprobar si la mejor carta es mejor que la actual.
			if best_score > active_score:
				print("Colocando carta de era por la IA...")
				await _AI_place_era_card_in_slot(best_era_card)
		else:
			# Si no había carta de era en juego, se pone la mejor y ya.
			print("Colocando carta de era por la IA...")
			await _AI_place_era_card_in_slot(best_era_card)


# Pasar turno.
func _pass_turn() -> void:
	# Dejamos que la carta de era reste turno, y deje colocar.
	if turn_cnt > 0:
		era_card_played_this_turn = false
	
	if active_era_card != null:
		active_era_card.turns_left -= 1
		active_era_card.turns_text.text = str(active_era_card.turns_left)
		active_era_card.turns_num_detail.text = str(
			active_era_card.turns_left, "/", active_era_card.max_turns
		)

		if active_era_card.turns_left <= 0:
			active_era_card._discard_era_card()
			active_era_card = null
	
	var has_cards := false
	
	# Reiniciamos acciones.
	current_actions = max_actions
	
	# Actualizar lo visual.
	actions_num.text = str(current_actions)
	actions_lbl.add_theme_color_override("font_color", Color.WHITE)
	actions_num.add_theme_color_override("font_color", Color.WHITE)
	
	
	# Comprobar si hay cartas en juego y reiniciar las cartas.
	if is_ai_turn:
		# Acaba de terminar la IA.
		# Va a empezar el jugador.
		for slot in player_slots.get_children():
			if slot == player_discard_slot:
				continue
			
			if slot.occupied:
				has_cards = true
				var card = slot.current_card
				
				await card._deactivate_actions()
				card.action_clicked = 0
				card.card_action_clicked = false
				card.def_used = maxi(0, card.def_used - card.temporary_def)
				card.temporary_def = 0
				
				# Actualizar lo visual.
				card.defense_text.text = str(card.def_used)
				card.defense_zoom_text.text = str(card.def_used)
				card.def_num_detail.text = str(card.def_used)
				card.defense_zoom_text.add_theme_color_override("font_color", Color.BLUE if card.def_changed != 0 else Color.WHITE)
	
	else:
		# Acaba de terminar el jugador.
		# Va a empezar la IA.
		for slot in ai_slots.get_children():
			var card = slot.current_card
			if slot == ai_discard_slot:
				continue
			
			if slot.occupied:
				has_cards = true
				
				await card._deactivate_actions()
				card.action_clicked = 0
				card.card_action_clicked = false
				card.def_used = maxi(0, card.def_used - card.temporary_def)
				card.temporary_def = 0
				
				# Actualizar lo visual.
				card.defense_text.text = str(card.def_used)
				card.defense_zoom_text.text = str(card.def_used)
				card.def_num_detail.text = str(card.def_used)
				card.defense_zoom_text.add_theme_color_override("font_color", Color.BLUE if card.def_changed != 0 else Color.WHITE)
	
	
	# Esperar a que termine la animación de todas las cartas.
	await get_tree().create_timer(0.25).timeout
	
	
	if turn_cnt == 0:
		# Comprobar si hay, al menos, alguna carta en juego.
		if not player_slots_have_cards():
			print("No hay cartas en juego. Se pone al menos una.")
			stats_show = false
			return
		
		# Decidir al azar quién empieza.
		is_ai_turn = randi() % 2 == 0
		print("AI turn: " + str(is_ai_turn))
		_draw_per_turn()
		
		# Quitar botón de reinicio.
		var tween = create_tween()
		
		tween.tween_property(reset_btn, "modulate:a", 0.0, 1.0)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		
		# Mostrar acciones.
		tween.parallel().tween_property(actions_border, "position:x", 0, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		
		reset_btn.visible = false
		finish_turn_btn.text = "UI_FINISH_TURN"
	
	else:
		# Cambiar de turno.
		is_ai_turn = not is_ai_turn
		_draw_per_turn()
	finish_turn_btn.disabled = is_ai_turn
	
	# Aumentar contador de turno.
	turn_cnt += 1
	
	print("AI turn: " + str(is_ai_turn))
	
	# Actualizar texto del turno.
	turn_lbl.text = "Turno " + str(turn_cnt)
	
	
	# La IA actúa solo cuando es su turno.
	if is_ai_turn and turn_cnt > 0:
		await AI_evaluate_era()
		await AI_evaluate_action()

func _draw_per_turn() -> void:
	# Robar carta para la IA.
		if is_ai_turn:
			var new_ai_card = ai_deck.draw_card()
			ai_hand.add_child(new_ai_card)
			organize_hand_AI()
			if turn_cnt > 1:
				ai_energy_bar.spend_energy(-5)
		# Robar carta para el jugador.
		else:
			var new_player_card = player_deck.draw_card()
			player_hand.add_child(new_player_card)
			organize_hand()
			if turn_cnt > 1:
				player_energy_bar.spend_energy(-5)

func _on_finish_turn_btn_pressed() -> void:
	era_card_played_this_turn = false
	
	if turn_cnt == 0 and player_slots_have_cards():
		await _AI_reveal_cards()
		await _pass_turn()
	else:
		await _pass_turn()

# Hacer animaciones de volteo.
func _AI_setup_cards(card, slot) -> void:
	print("¿Ya está configurada?: ", card.is_setup)
	# Evitar ejecutar la animación dos veces sobre la misma carta.
	if card.is_setup:
		return
	card.is_setup = true
	print("SETUP: ", card.card_name, " | Inicial: ", card.rotation_degrees)

	var slot_rect = slot.get_global_rect()
	var target_scale = slot_rect.size / card.card_size

	card.slot_scale = target_scale
	card.slot_pos = slot_rect.position
	card.card_panel.pivot_offset = Vector2.ZERO

	var tween = create_tween()
	tween.set_parallel(true)

	# Colocar y ajustar la carta.
	# Los segundos deben coincidir con los de escala y posición; de lo contrario, suceden errores.
	tween.tween_property(card, "rotation_degrees", 0.0, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(card.card_panel, "scale", target_scale, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(card.card_panel, "global_position", slot_rect.position, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Ocultar stats normales (se ven mal).
	for stat in [card.hp_border_texture, card.hp_text, card.hp_texture, 
		card.energy_cost_text, card.energy_cost_texture, 
		card.energy_cost_border_texture, card.ability_text, 
		card.attack_text, card.attack_texture, 
		card.defense_text, card.defense_texture, 
		card.cooldown_text, card.cooldown_texture]:
		tween.parallel().tween_property(stat, "modulate:a", 0.0, 0.2)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Posiciones de las estadísticas ampliadas.
	var corners = {
		card.hp_zoom_texture: Vector2(-80, -15),
		card.energy_cost_zoom_texture: Vector2(220, -15),
		card.attack_zoom_texture: Vector2(-80, 350),
		card.defense_zoom_texture: Vector2(220, 350),
		card.cooldown_zoom_texture: Vector2(70, 400),
		card.ability_zoom_texture: Vector2(-60, 270)
	}
	
	var stat_zoom_tween = create_tween()

	for stat_zoom in corners:
		stat_zoom.visible = false
		stat_zoom.modulate.a = 0.0

	await tween.finished
	card.original_position_global = card.card_panel.global_position
	
	# Si la partida ya ha comenzado, descubrir automáticamente.
	if stats_show:
		await _AI_reveal_card(card)
	
	print("Rotación final: ", card.rotation_degrees)
	print("SETUP: ", card.card_name, " | Final: ", card.rotation_degrees)


# Preparar visualmente una carta de era de la IA.
func _AI_setup_era_card(card, slot) -> void:
	print("Entrando en _AI_setup_era_card: ", card.card_name)
	if card.is_setup:
		return

	card.is_setup = true
	
	var slot_rect = slot.get_global_rect()
	var target_scale = slot_rect.size / card.card_size

	card.slot_scale = target_scale
	card.slot_pos = slot_rect.position
	card.card_panel.pivot_offset = Vector2(60, 100)

	var tween = create_tween()
	tween.set_parallel(true)

	# Colocar y ajustar la carta.
	tween.tween_property(card, "rotation_degrees", -90, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(card.card_panel, "scale", target_scale, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(card.card_panel, "global_position", slot_rect.position, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Ocultar elementos normales.
	for element in [card.name_text, card.name_texture, card.effect_text]:
		tween.tween_property(element, "modulate:a", 0.0, 0.2)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Mostrar elementos propios de la carta de era.
	var corners = {
		card.name_zoom_texture: Vector2(320, -10),
		card.effect_zoom_texture: Vector2(10, -10),
		card.turns_border_texture: Vector2(219, 323)
	}

	for stat_zoom in corners:
		stat_zoom.visible = true
		stat_zoom.modulate.a = 0.0

		tween.tween_property(stat_zoom, "rotation_degrees", 90.0, 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

		tween.parallel().tween_property(stat_zoom, "scale", Vector2(2, 2), 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

		tween.parallel().tween_property(stat_zoom, "position", corners[stat_zoom], 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(0.08)

	await tween.finished

	card.original_position_global = card.card_panel.global_position
	await _AI_reveal_era_card(card)


# Voltear las cartas de la IA y mostrar sus estadísticas.
func _AI_reveal_cards() -> void:
	var cards_to_flip: Array = []

	for slot in ai_slots.get_children():
		if slot == ai_discard_slot or not slot.occupied:
			continue

		cards_to_flip.append(slot.current_card)

	if cards_to_flip.is_empty():
		return

	# Primera mitad del volteo.
	var flip_tween = create_tween()
	flip_tween.set_parallel(true)

	for card in cards_to_flip:
		flip_tween.tween_property(card.card_panel, "scale:x", 0.0, 0.3)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await flip_tween.finished

	# Descubrir las cartas.
	for card in cards_to_flip:
		card.cover.visible = false

	# Segunda mitad: recuperar anchura y mostrar estadísticas.
	var reveal_tween = create_tween()
	reveal_tween.set_parallel(true)

	for card in cards_to_flip:
		card.card_panel.scale.x = 0.0

		_add_reveal_animation(card, reveal_tween)

		reveal_tween.tween_property(
			card.card_panel,
			"scale:x",
			card.slot_scale.x,
			0.3
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await reveal_tween.finished
	stats_show = true

# Voltear una carta individual de la IA.
func _AI_reveal_card(card) -> void:
	# Primera mitad del volteo.
	var flip_tween = create_tween()

	flip_tween.tween_property(card.card_panel, "scale:x", 0.0, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await flip_tween.finished

	# Descubrir la carta.
	card.cover.visible = false

	# Recuperar anchura y mostrar estadísticas.
	card.card_panel.scale.x = 0.0

	var reveal_tween = create_tween()
	reveal_tween.set_parallel(true)

	_add_reveal_animation(card, reveal_tween)

	reveal_tween.tween_property(
		card.card_panel,
		"scale:x",
		card.slot_scale.x,
		0.3
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await reveal_tween.finished

# Revelar visualmente una carta de era de la IA.
func _AI_reveal_era_card(card) -> void:
	var tween = create_tween()
	tween.tween_property(card.card_panel, "scale:x", 0.0, 0.2)
	await tween.finished

	card.cover.visible = false
	
	var tween_reveal = create_tween()
	tween_reveal.set_parallel(true)

	# Recuperar anchura.
	tween_reveal.tween_property(
		card.card_panel,
		"scale:x",
		card.slot_scale.x,
		0.2
	)
	
	# Mostrar elementos propios de la carta de era.
	for element in [
		card.name_zoom_texture,
		card.effect_zoom_texture,
		card.turns_border_texture
	]:
		tween_reveal.tween_property(
			element,
			"modulate:a",
			1.0,
			0.2
		)

	await tween_reveal.finished

# Animar las estadísticas ampliadas de una carta.
func _add_reveal_animation(card, reveal_tween: Tween) -> void:
	var corners = {
		card.hp_zoom_texture: Vector2(-80, -15),
		card.energy_cost_zoom_texture: Vector2(220, -15),
		card.attack_zoom_texture: Vector2(-80, 350),
		card.defense_zoom_texture: Vector2(220, 350),
		card.cooldown_zoom_texture: Vector2(70, 400),
		card.ability_zoom_texture: Vector2(-60, 270)
	}

	for stat_zoom in corners:
		stat_zoom.visible = true
		stat_zoom.modulate.a = 0.0
		stat_zoom.scale = Vector2(0.5, 0.5)
		stat_zoom.position = Vector2(70, 180)

		# Animar aparición, tamaño y posición.
		reveal_tween.tween_property(stat_zoom, "modulate:a", 1.0, 0.25)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

		reveal_tween.parallel().tween_property(
			stat_zoom, "scale", Vector2(2, 2), 0.3
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

		reveal_tween.parallel().tween_property(
			stat_zoom, "position", corners[stat_zoom], 0.3
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
