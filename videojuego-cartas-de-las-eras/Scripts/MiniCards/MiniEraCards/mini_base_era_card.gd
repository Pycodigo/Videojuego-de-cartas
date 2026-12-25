extends Control

# Atributos de la mini carta.
@export var card_name: String
@export var card_img: Texture2D
@export var effect_name: String # No necesita ser un diccionario aquí.
@export var era_name: String
@export var max_turns: int
@export var mini_card_color: Color
@export var era_color: Color
# Tipo de carta (para los filtros).
@export var card_type: String
@export var benefit: String
@export var penalization: String

# Nodos.
@onready var mini_card_bg = $MiniEraCard/MiniCardBG
@onready var era_color_bg = $MiniEraCard/EraColorBG
@onready var mini_card_name = $MiniEraCard/MiniCardName
@onready var mini_card_texture = $MiniEraCard/MiniCardTexture
@onready var duration_text = $MiniEraCard/DurationText
@onready var effect_name_text = $MiniEraCard/EffectName
@onready var benefit_text = $MiniEraCard/BenefitPanel/ScrollBenefitContainer/BenefitDetailText
@onready var penalize_text = $MiniEraCard/PenalizationPanel/ScrollBenefitContainer/PenalizationDetailText

# Enviar señal del tipo de carta que es al editor.
signal add_requested(mini_card: Control)


func _ready() -> void:
	init_card()

# Permitir cambiar color en los paneles.
func _set_panel_color(panel: Panel, color: Color) -> void:
	var style := (panel.get_theme_stylebox("panel") as StyleBoxFlat).duplicate()
	style.bg_color = color
	panel.add_theme_stylebox_override("panel", style)

func init_card():
	_set_panel_color(mini_card_bg, mini_card_color)
	_set_panel_color(era_color_bg, era_color)
	mini_card_name.text = card_name
	mini_card_texture.texture = card_img
	duration_text.text = str("⏳ ", max_turns)
	effect_name_text.text = effect_name
	benefit_text.text = benefit
	penalize_text.text = penalization


func _on_add_btn_pressed() -> void:
	add_requested.emit(self)
