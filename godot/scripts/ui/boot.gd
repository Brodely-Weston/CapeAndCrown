extends Control
## Stage 1.71: the game's first scene: the loading screen (autoload Loading) is already up; it reads the world and goes on
## to the menu.


func _ready() -> void:
	Loading.boot()
