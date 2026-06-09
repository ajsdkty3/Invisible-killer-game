Phase 1: Map and Player Setup

Files added:
- scenes/Main.tscn
- scripts/player.gd
- scripts/main.gd

Input Map (add these in Project -> Project Settings -> Input Map):
- move_up : W, Up
- move_down : S, Down
- move_left : A, Left
- move_right : D, Right
 - attack : Mouse Button Left

How to run:
1. Open the project in Godot.
2. Open `scenes/Main.tscn` and run the scene.

Notes:
- Player is a `KinematicBody2D` drawn as a triangle and faces the mouse.
- `Camera2D` is a child of the player and keeps the player centered.

Testing Phase 2:
- A test `Enemy` instance is placed in the scene at runtime. Press left mouse (`attack`) to hit it.
