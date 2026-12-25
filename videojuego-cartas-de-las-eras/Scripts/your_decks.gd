extends Control

# Contenedor de las barajas.
@onready var deck_container: GridContainer = $ScrollContainer/DeckContainer
# Texto principal (cambia).
@onready var deck_text: Label = $DeckText


func _ready() -> void:
	_load_all_decks()
	
	if Global.want_to_select:
		deck_text.text = "UI_SELECT_DECK"
	else:
		deck_text.text = "UI_YOUR_DECKS"

func _load_all_decks() -> void:
	# Limpiar el contenedor por si se vuelve a llamar.
	for deck in deck_container.get_children():
		deck.queue_free()
	await get_tree().process_frame
	print("Scroll:", $ScrollContainer.get_v_scroll_bar().max_value)
	print("Scroll page:", $ScrollContainer.get_v_scroll_bar().page)
	print("Scroll value:", $ScrollContainer.scroll_vertical)
	
	# Cargar una vez la escena de baraja.
	var deck_scene := preload("res://Scenes/user_base_deck.tscn")
	
	# Ir a la carpeta del usuario.
	var dir := DirAccess.open("user://UserDecks")
	# Avisar si no existe.
	if dir == null:
		push_warning("No existe la carpeta UserDecks.")
		return
	
	dir.list_dir_begin()
	var file_name = dir.get_next()
	
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			_add_deck_panel(deck_scene, "user://UserDecks/" + file_name)
		file_name = dir.get_next()
	
	dir.list_dir_end()

func _add_deck_panel(deck_scene: PackedScene, path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if data == null:
		return
	
	# Instancia nueva por cada JSON creado.
	var panel := deck_scene.instantiate()
	print("Panel añadido:", panel.size)
	print("Hijos del Grid:", deck_container.get_child_count())
	deck_container.add_child(panel)
	panel.deck_setup(data)
	print("Altura del ScrollContainer: ", $ScrollContainer.size.y)
	print("Altura del DeckContainer: ", deck_container.size.y)
	print("Altura mínima del DeckContainer: ", deck_container.get_combined_minimum_size().y)
	panel.edit_requested.connect(_on_deck_edit_requested)
	panel.delete_requested.connect(_on_deck_delete_requested)
	panel.play_requested.connect(_on_use_deck_requested)
	
	await get_tree().process_frame
	print("Tamaño del panel:", panel.size)
	print("Mínimo del panel:", panel.get_combined_minimum_size())
	print("Mínimo del Grid:", deck_container.get_combined_minimum_size())

func _on_deck_edit_requested(deck_data: Dictionary) -> void:
	# Enviamos los datos de la baraja al 'borrador'.
	DeckDraft.set_draft(deck_data)
	get_tree().change_scene_to_file("res://Scenes/deck_builder.tscn")

func _on_deck_delete_requested(deck_data: Dictionary) -> void:
	# Pillar la ruta de la baraja a eliminar.
	var path := "user://UserDecks/%s.json" % str(deck_data["id"])

	var error := DirAccess.remove_absolute(path)

	if error == OK:
		print("Baraja ", path, " eliminada.")
		_load_all_decks() # Recargar la lista.
	else:
		push_error("No se pudo eliminar la baraja.")

func _on_use_deck_requested(deck_id: float) -> void:
	PlayDeck.set_actual_deck(deck_id)
	get_tree().change_scene_to_file("res://Scenes/ai_board.tscn")

func _on_back_btn_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/main.tscn")
