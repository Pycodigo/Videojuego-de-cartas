extends Control

# Atributos de la carta.
@export var card_name: String
@export var era_name: String
@export var max_turns: int # Turnos de una carta en juego como máximo.
@export var base_turns: int
@export var effect: Dictionary # Diccionario que describe el efecto de la carta.
@export var card_effects: Array[CardEffect]
var effect_manager: EffectManager

# Nodos de la carta.
@onready var card_panel = $EraCard
@onready var name_text = $EraCard/NameText
@onready var name_texture = $EraCard/NameTexture
@onready var turns_text = $EraCard/DurationPanel/DurationText
@onready var turns_texture = $EraCard/DurationPanel/HourglassTexture
@onready var turns_border_texture = $EraCard/DurationPanel
@onready var effect_text = $EraCard/EffectText

# Nodos para el zoom exclusivo.
@onready var name_zoom_text = $EraCard/NameZoomBorderTexture/NameZoomText
@onready var name_zoom_texture = $EraCard/NameZoomBorderTexture
@onready var effect_zoom_text = $EraCard/EffectZoomBorderTexture/EffectZoomText
@onready var effect_zoom_texture = $EraCard/EffectZoomBorderTexture

# Botones.
@onready var plus_btn = $EraCard/PlusBtn
@onready var cancel_btn = $EraCard/CancelBtn

# Detalles de la carta.
@onready var detail_panel = $Details
@onready var name_detail = $Details/NameDetail
@onready var era_detail = $Details/EraDetailText
@onready var effect_detail = $Details/EffectDetailPanel/EffectNameDetailText
@onready var benefit_description = $Details/BenefitPanel/ScrollBenefitContainer/BenefitDetailText
@onready var penalize_description = $Details/PenalizationPanel/ScrollBenefitContainer/PenalizationDetailText
@onready var turns_num_detail = $Details/DurationDetailPanel/DurationNumDetail
@onready var turns_base_detail = $Details/DurationDetailPanel/DurationBaseNumDetail

# Obtener el tablero (card -> deck -> player -> board).
@onready var board = get_parent().get_parent().get_parent()

# Cubierta para la IA.
@onready var cover = $EraCard/Cover

# Tamaño de la carta.
var card_size = Vector2(300, 400)
# Tamaño agrandado.
var card_zoom_size = Vector2(512, 700)

# Tamaño fijo del panel de detalles (debe coincidir con el diseño de la .tscn).
const DETAIL_SIZE = Vector2(912, 700)

# Guardar posiciones.
var original_position_global: Vector2
var original_position_local: Vector2
# Posición de la carta en la mano.
var hand_position: Vector2
var era_card_panel_original_position: Vector2

# Tiempo del ratón sobre la carta.
var mouse_time: float = 0.0
# Indicar que el ratón pasó por la carta.
var mouse_hovering: bool = false
# Indicar si el ratón está sujetando la carta.
var hold_card: bool = false
# Determinar si la carta tiene zoom.
var zoom_active: bool = false
var cannot_zoom: bool = false
# Hacer que el panel de detalles aparezca solo una vez.
var detail_panel_appeared: bool = false
# Hacer que las acciones de una carta aparezcan solo una vez.
var actions_showed: bool = false
# Guardar distancia entre cursor y esquina de la carta.
var drag_offset = null
# Comprobar que la carta está en un slot (y el zoom).
var is_in_slot: bool = false
var was_zoomed_in_slot: bool = false
# Slot en el que está colocada la carta actualmente (null si no está en ninguno).
var current_slot = null
# Comprobar si se usó una acción.
var card_action_clicked: bool = false
# Controlar los clicks.
var click_timer: Timer
# Rotación original.
var original_rotation: float = 0.0
# Rotación de carta en mano.
var hand_rotation: float = 0.0
# La carta ya subió.
var is_raised: bool = false
var raise_tween: Tween
# Controlar animaciones de volteo.
var is_setup: bool = false

# Estado de arrastre/click.
var press_position: Vector2 = Vector2.ZERO
var is_dragging: bool = false
const DRAG_THRESHOLD := 15.0  # Píxeles que hay que mover el ratón para que cuente como arrastre.

# Guardar la posición y escala del slot (incluyendo el descarte).
var slot_pos: Vector2
var slot_scale: Vector2
var slot_discard = null

# Comprobar si está o no descartada.
var era_card_discarded: bool = false

# Comprobar si la carta está en la mano.
var in_hand: bool = true
# Obtener posición de la carta en la mano.
var hand_index: int = -1
# Carta va a descarte.
var go_discard: bool = false

# Comprobar si está en IA o no.
var is_in_ai: bool = false
# Estas cartas si son de era, así que se le manda la info.
var is_era_type: bool = true

# Duración restante.
var turns_left: int = 0

# Modificadores.
var era_atk_modifier: int = 0
var era_def_modifier: int = 0
var era_def_used_modifier: int = 0


func _ready() -> void:
	if is_in_ai:
		cover.visible = true
		turns_border_texture.visible = false
	else:
		cover.visible = false
		turns_border_texture.visible = true
	
	init_card()
	# Conectar las funciones del ratón a la carta de panel.
	if not card_panel.gui_input.is_connected(_on_era_card_gui_input):
		card_panel.gui_input.connect(_on_era_card_gui_input)
		print("_ready ejecutado en:", card_name)
		
	# Timer para no abrir los botones hasta confirmar que no es un doble click.
	click_timer = Timer.new()
	click_timer.one_shot = true
	click_timer.wait_time = 0.3  
	add_child(click_timer)
	effect_manager = EffectManager.new()

# Base de las cartas.
func init_card() -> void:
	turns_left = base_turns
	
	name_text.text = card_name
	effect_text.text = effect.get("name", "")
	turns_text.text = str(turns_left)
	
	name_detail.text = card_name
	era_detail.text = era_name
	turns_num_detail.text = str(turns_left, "/", max_turns)
	turns_base_detail.text = str(base_turns)
	effect_detail.text = effect.get("name", "")
	benefit_description.text = effect.get("benefit", "")
	penalize_description.text = effect.get("penalization", "")
	
	name_zoom_text.text = card_name
	effect_zoom_text.text = effect.get("name", "")
	
	# Ocultar todo lo del zoom por defecto.
	name_zoom_texture.visible = false
	effect_zoom_texture.visible = false
	
	# Ocultar el panel de la info al principio (y desactivar el botón).
	detail_panel.visible = false
	plus_btn.visible = false
	plus_btn.disabled = true
	cancel_btn.visible = false
	cancel_btn.disabled = true
	
	# Guardar la posición inicial global de la carta.
	original_position_global = card_panel.global_position
	era_card_panel_original_position = card_panel.position

func _process(delta: float) -> void:
	if board.pause_while_zoom or is_in_ai or board.pause_while_deciding or board.is_ai_turn:
		return
	
	var mouse_pos = get_global_mouse_position()
	var mouse_over = card_panel.get_global_rect().has_point(mouse_pos)

	# Buscar cuál es la carta que realmente está arriba bajo el ratón.
	var top_card := false

	if mouse_over:
		var hand = get_parent()

		for i in range(hand.get_child_count() - 1, -1, -1):
			var card = hand.get_child(i)

			if card.card_panel.get_global_rect().has_point(mouse_pos):
				top_card = (card == self)
				break

	# Control del hover para zoom.
	if not mouse_over or not top_card or zoom_active or cannot_zoom or hold_card or board.card_is_dragging:
		mouse_time = 0.0
		mouse_hovering = false
	else:
		mouse_hovering = true
		mouse_time += delta

		if mouse_time >= 1.5:
			mouse_time = 0.0

			if not in_hand:
				zoom_active = true
				restore_rotation(0.2)

	# Control de levantar carta.
	var should_raise = (
		top_card
		and in_hand
		and not is_in_slot
		and not hold_card
		and not zoom_active
		and not board.card_is_dragging
		and not zoom_active
	)

	if should_raise:
		if not is_raised and raise_tween == null:
			move_up(0.1)
	else:
		if is_raised and raise_tween == null:
			go_back_to_position(0.1)

	# Movimiento de arrastre.
	if hold_card and not zoom_active:
		card_panel.global_position = card_panel.global_position.lerp(
			mouse_pos - drag_offset,
			0.2
		)
		restore_rotation(0.2)

func move_up(duration: float) -> void:
	if is_in_ai or board.pause_while_deciding or board.is_ai_turn:
		return
	
	if raise_tween:
		raise_tween.kill()

	raise_tween = create_tween()
	
	# Recordar que negativo, en este caso, la manda para arriba.
	raise_tween.tween_property(self, "position:y", hand_position.y - 100, duration)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Esperar a que termine.
	raise_tween.tween_callback(func():
		raise_tween = null
		is_raised = true
	)

func go_back_to_position(duration: float) -> void:
	if is_in_ai or board.pause_while_deciding:
		return
	
	print("VOLVIENDO:", card_name)
	# Devolvemos a su posición original en la mano.
	if raise_tween:
		raise_tween.kill()

	raise_tween = create_tween()
	
	raise_tween.tween_property(self, "position:y", hand_position.y, duration)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Esperar a que termine.
	raise_tween.tween_callback(func():
		print("YA BAJÓ:", card_name)
		raise_tween = null
		is_raised = false
	)

# Zoom de la carta.
func _show_zoom() -> void:
	if is_in_ai and in_hand or board.is_ai_turn:
		return
	board.pause_while_zoom = true
	
	# Si está en la mano del jugador, poner en posición normal.
	if in_hand:
		restore_rotation(0.2)
		go_back_to_position(0.2)
		
	# Crear animación.
	var tween = create_tween()
	
	# Ponerlo por encima del resto.
	self.z_index = 1
	plus_btn.z_index = 1
	cancel_btn.z_index = 1
	
	if is_in_slot:
		# Posiciones destino originales (relativas al 300x400 de la carta).
		var original_pos = {
			name_zoom_texture:           Vector2(48, 249),          
			effect_zoom_texture:         Vector2(47, 294),        
			turns_border_texture:        Vector2(220, 0),
		}

		for stat_zoom in original_pos:
			tween.tween_property(stat_zoom, "rotation_degrees", 0, 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tween.tween_property(stat_zoom, "modulate:a", 0.0, 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tween.parallel().tween_property(turns_border_texture, "modulate:a", 1.0, 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tween.parallel().tween_property(stat_zoom, "scale", Vector2.ONE, 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tween.parallel().tween_property(stat_zoom, "position", original_pos[stat_zoom], 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		
		# Ocultar al terminar.
		tween.tween_callback(func():
			name_zoom_texture.visible = false        
			effect_zoom_texture.visible = false  
		)
		
		# Poner la carta recta.
		tween.tween_property($".", "rotation_degrees", 0, 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(card_panel, "rotation_degrees", 0, 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(card_panel, "rotation_degrees", 0, 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		
		# Volver a mostrar elementos.
		for element in [name_text, name_texture, effect_text]:
			element.modulate.a = 0.0
			tween.parallel().tween_property(element, "modulate:a", 1.0, 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		
		was_zoomed_in_slot = true
	
	# Activar los botones para detalles (y cancelar).
	plus_btn.visible = true
	plus_btn.disabled = false
	cancel_btn.visible = true
	cancel_btn.disabled = false
	
	var viewport_size = get_viewport().get_visible_rect().size
	var target_pos = viewport_size / 2 - card_zoom_size / 2
	var target_scale = card_zoom_size / card_size
	
	card_panel.pivot_offset = Vector2.ZERO # Escala desde el centro.
	
	# Posición y escala a la vez.
	tween.tween_property(card_panel, "global_position", target_pos, 0.3)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(card_panel, "scale", target_scale, 0.3)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	
	# Los botones tardan medio segundo más en aparecer (Para hacerlo más bonito).
	for btn in [plus_btn, cancel_btn]:
		btn.modulate.a = 0.0
		tween.parallel().tween_property(btn, "modulate:a", 1.0, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(0.5)

# Volver a tener la carta en tamaño normal.
func _hide_zoom() -> void:
	# Crear animación.
	var tween = create_tween()
	
	self.z_index = 0
	
	# Primero desvanece el panel de detalles si estaba visible.
	if detail_panel_appeared:
		detail_panel_appeared = false
		tween.tween_property(detail_panel, "modulate:a", 0.0, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_callback(func(): detail_panel.visible = false)
	
	# Volver al slot o a la posición original según corresponda.
	var target_pos
	if go_discard:
		self.z_index = slot_discard.get_child_count()
		target_pos = current_slot.get_global_rect().position
	elif was_zoomed_in_slot:
		target_pos = slot_pos
	elif in_hand:
		target_pos = global_position
	else:
		target_pos = original_position_global
	#var target_pos = slot_pos if was_zoomed_in_slot else original_position_global
	var target_scale = slot_scale if was_zoomed_in_slot else Vector2.ONE
	
	# Posición y escala de la carta a la vez.
	if era_card_discarded:
		# Mover la carta al centro del slot, y rotar.
		# Usar get_global_rect() para obtener posición y tamaño reales del slot.
		tween.tween_property(card_panel, "rotation_degrees", 0.0, 0.2)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		var slot_rect = slot_discard.get_global_rect()
		tween.tween_property(card_panel, "global_position", slot_rect.position, 0.1)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		tween.tween_property(card_panel, "global_position", target_pos, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(card_panel, "scale", target_scale, 0.3)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if in_hand:
		tween.tween_callback(func():
			card_panel.position = era_card_panel_original_position
			board.organize_hand()
		)
	
	for text in [name_text, effect_text]:
		tween.parallel().tween_property(text, "modulate:a", 1.0, 0.0)
		
	# Desvanecer botones en paralelo con la animación.
	for button in [plus_btn, cancel_btn]:
		tween.parallel().tween_property(button, "modulate:a", 0.0, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	
	# Ocultar y desactivar al terminar.
	tween.tween_callback(func():
		plus_btn.visible = false
		plus_btn.disabled = true
		cancel_btn.visible = false
		cancel_btn.disabled = true
	)
	
	tween.tween_callback(func(): plus_btn.text = "+")
	
	if was_zoomed_in_slot:
		# Ocultar ciertos elementos.
		for element in [name_text, name_texture, effect_text]:
			tween.parallel().tween_property(element, "modulate:a", 0.0, 0.2)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		
		var corners = {}
		
		# Posiciones destino en esquinas (relativas al 300x400 de la carta).
		if era_card_discarded:
			corners = {
				name_zoom_texture:           Vector2(-50, -20),           # Parte superior.
				effect_zoom_texture:         Vector2(-50, 350),          # Parte inferior.
				turns_border_texture:        Vector2(200, 100)            # Borde derecho superior.
			}
		else:
			corners = {
				name_zoom_texture:           Vector2(320, -10),           # Parte superior.
				effect_zoom_texture:         Vector2(10, -10),          # Parte inferior.
				turns_border_texture:        Vector2(219, 323)            # Borde derecho superior.
			}

		for stat_zoom in corners:
			stat_zoom.visible = true
			stat_zoom.modulate.a = 0.0
			if not era_card_discarded:
				tween.tween_property(stat_zoom, "rotation_degrees", 90, 0.1)\
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tween.tween_property(stat_zoom, "modulate:a", 1.0, 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tween.parallel().tween_property(stat_zoom, "scale", Vector2(2, 2), 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tween.parallel().tween_property(stat_zoom, "position", corners[stat_zoom], 0.1)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(0.08)
		
		# Poner la carta en su rotación anterior.
		if not era_card_discarded:
			rotate_card_sideways(0.1)
		
		was_zoomed_in_slot = false

func _on_era_card_gui_input(event: InputEvent) -> void:
	if zoom_active or board.pause_while_zoom or board.is_ai_turn:
		return
	
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			# Cualquier pulsación nueva cancela un click simple pendiente.
			click_timer.stop()
			
			# Aún no se arrastra, solo guardar dónde se pulsó.
			press_position = get_global_mouse_position()
			drag_offset = press_position - card_panel.global_position
			is_dragging = false
			mouse_hovering = false
			mouse_time = 0.0
		else:
			if is_dragging and not is_in_ai and board.pause_while_deciding == false:
				hold_card = false
				is_dragging = false
				board.card_is_dragging = false
				restore_rotation(0.2)
				_try_drop_on_era_slot()
				if in_hand:
					# Organizar mano.
					var tween = create_tween()

					tween.tween_property(
						card_panel,
						"position",
						era_card_panel_original_position,
						0.3
					).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

					board.organize_hand()
			else:
				# Esperar a ver si llega un segundo click.
				click_timer.start()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and not cannot_zoom:
			zoom_active = true
			_show_zoom()

	elif event is InputEventMouseMotion:
		if not is_in_slot and board.pause_while_deciding == false:
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT and not is_dragging:
				if press_position.distance_to(get_global_mouse_position()) >= DRAG_THRESHOLD:
					is_dragging = true
					hold_card = true
					board.card_is_dragging = true
					board.organize_hand()
					print("Arrastrando carta...")

func _try_drop_on_era_slot() -> void:
	if board.era_card_played_this_turn:
		print("Ya se ha jugado una carta de era.")
		return
	
	print("Intentando colocar carta de era: ", card_name)
	print("¿Ya se jugó una era?: ", board.era_card_played_this_turn)
	var mouse_pos = get_global_mouse_position()
	# Conseguir el slot de era (se debe llamar al padre raíz en este caso).
	var era_slot = board.get_node("SlotEra")
	print("Ratón global: ", mouse_pos)
	print("Rectángulo del slot: ", era_slot.get_global_rect())
	print("Posición global del slot: ", era_slot.global_position)
	print("Tamaño del slot: ", era_slot.size)
	if era_slot.contains_point(mouse_pos):
		print("Intentando colocar carta...")
		if era_slot == current_slot:
			card_panel.global_position = original_position_global
			return
		print("Bandera: ", board.era_card_played_this_turn)
		print("Slot ocupado: ", era_slot.occupied)
		if era_slot.try_place_card(self):
			print("Slot encontrado: ", era_slot)
			print("¿Ratón dentro?: ", era_slot.contains_point(mouse_pos))
			# Si ya había una carta de era anteriormente, se sustituye por la actual.
			if board.active_era_card:
				print("Descartando carta de era anterior...")
				board.active_era_card._discard_era_card()
				board.active_era_card = null
			# Guardamos la nueva carta.
			board.active_era_card = self
			# Crear animaciones.
			var tween = create_tween()

			# Mover la carta al centro del slot.
			# Usar get_global_rect() para obtener posición y tamaño reales del slot.
			var slot_rect = era_slot.get_global_rect()

			var target_scale = slot_rect.size / card_size
			slot_scale = target_scale
			card_panel.pivot_offset = Vector2(60, 100)

			tween.tween_property(card_panel, "rotation_degrees", -90, 0.3)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tween.parallel().tween_property(card_panel, "scale", target_scale, 0.3)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tween.parallel().tween_property(card_panel, "global_position", slot_rect.position, 0.3)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			
			slot_pos = slot_rect.position
			
			# Ocultar ciertos elementos.
			for element in [name_text, name_texture, effect_text]:
				tween.parallel().tween_property(element, "modulate:a", 0.0, 0.2)\
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			
			# Posiciones destino en esquinas (relativas al 300x400 de la carta).
			var corners = {
				name_zoom_texture:           Vector2(320, -10),           # Parte superior.
				effect_zoom_texture:         Vector2(10, -10),          # Parte inferior.
				turns_border_texture:        Vector2(219, 323)            # Borde derecho superior.
			}

			for stat_zoom in corners:
				stat_zoom.visible = true
				stat_zoom.modulate.a = 0.0
				tween.tween_property(stat_zoom, "rotation_degrees", 90, 0.1)\
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				tween.tween_property(stat_zoom, "modulate:a", 1.0, 0.1)\
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				tween.parallel().tween_property(stat_zoom, "scale", Vector2(2, 2), 0.1)\
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				tween.parallel().tween_property(stat_zoom, "position", corners[stat_zoom], 0.1)\
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(0.08)

			# Actualizar la posición original por si se deselecciona después.
			tween.tween_callback(func():
				original_position_global = card_panel.global_position
			)
			is_in_slot = true
			board.era_card_played_this_turn = true
			# Metemos el efecto correspondiente (si es posible).
			if card_effects:
				for effect in card_effects:
					effect_manager._apply_effects(effect, board.player_slots, board.ai_slots, era_name)
			era_slot.occupied = true
			print("Carta jugada.")
			in_hand = false
			board.organize_hand()
			current_slot = era_slot

			return
	'''Si no cayó en ningún slot válido, volver a la posición anterior.
	Si la carta venía de un slot, ese slot sigue ocupado (no se tocó).
	Poner self, porque si se pone card_panel, 
	no funciona correctamente al solo afectar el panel en vez de todo.'''
	var tween = create_tween()
	tween.tween_property(card_panel, "global_position", original_position_global, 0.3)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if in_hand:
		tween.parallel().tween_property(self, "rotation_degrees", hand_rotation, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _discard_era_card() -> void:
	if is_in_ai:
		slot_discard = board.ai_discard_slot
	else:
		slot_discard = board.player_discard_slot
	
	# Si justo la carta muere mientras está en zoom, lo quitamos.
	if zoom_active:
		zoom_active = false
		board.pause_while_zoom = false
		_hide_zoom()
	
	# Marcar que fue descartada.
	era_card_discarded = true
	# Quitar los efectos actuales.
	for effect in card_effects:
		effect_manager._revert_effects(
			effect,
			board.player_slots,
			board.ai_slots,
			era_name
		)
	
	
	# Quitamos la carta del slot (y damos a entender que no está).
	if current_slot != null:
		current_slot.remove_card()
	current_slot = slot_discard
	current_slot.occupied = false
	
	# Mandar dicha carta al slot de descarte.
	slot_discard.try_place_card(self)
	
	# Hacer desaparecer y aparecer la carta en el slot (con animación).
	# Crear animaciones.
	var tween = create_tween()
	print("Rotación antes de descartar: ", card_panel.rotation_degrees)

	# Mover la carta al centro del slot.
	# Usar get_global_rect() para obtener posición y tamaño reales del slot.
	var slot_rect = slot_discard.get_global_rect()
	
	# La hacemos transparente desaparecer, y la rotamos a su original.
	tween.tween_property($".", "rotation_degrees", 0.0, 0.2)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(card_panel, "rotation_degrees", 0.0, 0.2)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(card_panel, "modulate:a", 0.0, 0.2)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(card_panel, "global_position", slot_rect.position, 0.1)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Vuelve a aparecer.
	tween.tween_property(card_panel, "modulate:a", 1.0, 0.2)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	print("Rotación después de descartar: ", card_panel.rotation_degrees)
	
	# Posiciones destino en esquinas (relativas al 300x400 de la carta).
	var corners = {
		name_zoom_texture:           Vector2(-50, -20),           # Parte superior.
		effect_zoom_texture:         Vector2(-50, 350),          # Parte inferior.
		turns_border_texture:        Vector2(200, 100)            # Borde derecho superior.
	}
	
	var stat_tween = create_tween()
	for stat_zoom in corners:
		stat_zoom.visible = true
		stat_zoom.modulate.a = 0.0
		stat_tween.tween_property(stat_zoom, "rotation_degrees", 0, 0.1)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		print(stat_zoom.name, " rotación: ", stat_zoom.rotation_degrees)
		stat_tween.tween_property(stat_zoom, "modulate:a", 1.0, 0.1)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		stat_tween.parallel().tween_property(stat_zoom, "scale", Vector2(2, 2), 0.1)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		stat_tween.parallel().tween_property(stat_zoom, "position", corners[stat_zoom], 0.1)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(0.08)

# Volver a la rotación original (si no está en slot).
func restore_rotation(duration: float):
	if zoom_active or cannot_zoom or hold_card or board.card_is_dragging or not in_hand or board.pause_while_deciding or board.is_ai_turn:
		create_tween().tween_property(self, "rotation_degrees", original_rotation, duration)

# Poner la carta noventa grados (para el slot).
func rotate_card_sideways(duration: float):
	create_tween().tween_property(card_panel, "rotation_degrees", -90, duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _on_plus_btn_pressed() -> void:
	if detail_panel_appeared:
		detail_panel_appeared = false
		
		var tween = create_tween()
		
		# Desvanecer el panel.
		tween.tween_property(detail_panel, "modulate:a", 0.0, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_callback(func(): detail_panel.visible = false)
		
		# Volver la carta al centro.
		var viewport_size = get_viewport().get_visible_rect().size
		var target_pos = viewport_size / 2 - card_zoom_size / 2
		tween.tween_property(card_panel, "global_position", target_pos, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		
		# Cambiar el texto de - a +.
		tween.tween_property(plus_btn, "modulate:a", 0.0, 0.15)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_callback(func(): plus_btn.text = "+")
		tween.tween_property(plus_btn, "modulate:a", 1.0, 0.15)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		
		return
	
	detail_panel_appeared = true
	detail_panel.visible = true
	
	var viewport_size = get_viewport().get_visible_rect().size
	var gap = 50
	
	# El panel usa tamaño fijo para que coincida con el diseño de sus hijos en la .tscn.
	detail_panel.size = DETAIL_SIZE
	
	# Centrar carta y panel juntos en pantalla.
	var total_width = card_zoom_size.x + gap + DETAIL_SIZE.x
	var start_x = viewport_size.x / 2 - total_width / 2
	var start_y = viewport_size.y / 2 - card_zoom_size.y / 2
	
	var target_pos_left = Vector2(start_x, start_y)
	
	# Detail se posiciona en global, justo a la derecha de la carta.
	detail_panel.global_position = Vector2(start_x + card_zoom_size.x + gap, start_y)
	
	# Crear animaciones.
	var tween = create_tween()
	
	# Mover la carta a la izquierda.
	tween.tween_property(card_panel, "global_position", target_pos_left, 0.3)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	
	# Cambiar el texto de + a -.
	tween.tween_property(plus_btn, "modulate:a", 0.0, 0.15)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func(): plus_btn.text = "-")
	tween.tween_property(plus_btn, "modulate:a", 1.0, 0.15)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	
	# Hacer aparecer el panel con retraso.
	detail_panel.modulate.a = 0.0
	tween.parallel().tween_property(detail_panel, "modulate:a", 1.0, 0.8)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(0.5)


func _on_cancel_btn_pressed() -> void:
	mouse_hovering = false
	# Reiniciar el tiempo al cancelar.
	mouse_time = 0.0
	# Quitar el zoom.
	if zoom_active:
		zoom_active = false
		board.pause_while_zoom = false
		_hide_zoom()
