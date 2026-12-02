extends Node2D
## Camada que delega o desenho para uma função de outro nó.
## Com `animated` ligado, redesenha a cada quadro.

var draw_fn: Callable
var animated := false


func _process(_delta: float) -> void:
	if animated:
		queue_redraw()


func _draw() -> void:
	if draw_fn.is_valid():
		draw_fn.call(self)
