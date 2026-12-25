extends Resource
class_name CardEffect

# Exportar lo necesario para las cartas.
@export var effect_type: EffectType
@export_flags("Allies", "Enemies") var target_type: int
@export var target_count: int = 0
@export var value: int = 0
@export var era_benefit: EraBenefit
@export var era_penalize: EraPenalize

# Enums para decidir los efectos de cada carta, a quienes afecta, etc.
enum EffectType {
	HEAL,
	CHANGE_ATTACK,
	CHANGE_DEFENSE,
	CHANGE_HP
}
# Los números son 'flags', que permiten combinar los enums entre sí.
enum TargetType {
	ALLIES = 1,
	ENEMIES = 2
}
# Para las cartas de era.
enum EraBenefit {
	NONE,
	PREHISTORY,
	ANCIENT,
	MEDIEVAL,
	INDUSTRIAL,
	FUTURE
}
'''Penalizaciones:
	- EraBenefit: indica qué era recibe el beneficio.
	- EraPenalize.NONE: no hay filtro de penalización.
	- EraPenalize.REST: penaliza todas las eras excepto la indicada en era_benefit.
	- EraPenalize.PREHISTORY (o cualquier otra): penaliza exclusivamente esa era.'''
enum EraPenalize {
	NONE,
	REST,
	PREHISTORY,
	ANCIENT,
	MEDIEVAL,
	INDUSTRIAL,
	FUTURE
}
