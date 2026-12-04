class_name Interactable
extends Node3D
## Oyuncunun "Etkileşim" düğmesiyle kullanabileceği nokta (NPC, yatak, kapı, palus...).

signal used(by: Node)

@export var prompt := "Kullan"
@export var radius := 2.4
var enabled := true
var action: Callable
var hold_time := 0.0 # >0 ise basılı tutma gerekir (ileride)

func _ready() -> void:
	add_to_group("interactable")

static func make(parent: Node, pos: Vector3, prompt_text: String, cb: Callable, r: float = 2.4) -> Interactable:
	var it := Interactable.new()
	it.prompt = prompt_text
	it.radius = r
	it.action = cb
	it.position = pos
	parent.add_child(it)
	return it

func use(by: Node) -> void:
	if not enabled:
		return
	if action.is_valid():
		action.call(by)
	used.emit(by)
