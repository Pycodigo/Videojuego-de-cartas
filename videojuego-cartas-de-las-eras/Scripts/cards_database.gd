extends Node

var card_routes: Dictionary = {}

# Llamar a la función.
func _ready() -> void:
	_build_deck_database()

func _build_deck_database() -> void:
	# Ruta de las cartas.
	var cards_path = "res://Scenes/Cards/"
	# Llamar a la función recursiva.
	_scan_directory(cards_path)

# Recorrer directorio.
func _scan_directory(path: String) -> void:
	var dir = DirAccess.open(path)
	if not dir:
		print("La carpeta no existe.")
		return
	
	# Obtener y recorrer archivos.
	var cards_files = dir.get_files()
	
	for card_file in cards_files:
		# Comprobar extensión y excluir cartas base.
		if not card_file.ends_with(".tscn") or card_file.contains("base"):
			continue
		
		var card_complete_path = path + card_file
		
		# Cargar la ruta de la carta.
		var card_scene = load(card_complete_path)
		
		if not card_scene:
			continue
		
		# Instanciarla.
		var card_node = card_scene.instantiate()
		
		add_child(card_node)
		print("card_name: ", card_node.card_name)
		
		# Guardar la ruta por nombre.
		card_routes[card_node.card_name] = card_scene
		
		print(card_routes)
		
		# Liberar el nodo temporal.
		card_node.queue_free()
	
	# Obtener subcarpetas (Prehistory, Future...).
	var cards_dir = dir.get_directories()
	
	for dir_name in cards_dir:
		if dir_name.contains("Test"):
			continue
		
		# Ruta con subcarpetas.
		var subpath = path + dir_name + "/"
		# Se llama a sí misma.
		_scan_directory(subpath)
