# GunWar — Godot 4.5 prototype

A Counter-Strike-inspired first-person shooter prototype.

## Current prototype
- Godot 4.5, GL Compatibility renderer for Android/Windows.
- CharacterBody3D player with capsule collision.
- First-person camera, WASD movement, sprint and jump.
- Basic automatic step-up attempt for low obstacles.
- Test arena with floor, solid walls, crates and a ramp.

## Controls
- WASD: move
- Mouse: look
- Shift: sprint
- Space: jump
- Escape: release mouse

## Collision setup
The player uses a CharacterBody3D with a CapsuleShape3D. Static map geometry must use StaticBody3D/CollisionShape3D or imported collision geometry. Visual meshes alone do not block the player.

## Assets
Existing GLB assets are kept under assets/. The current test arena is generated from primitive collision geometry so movement can be validated before replacing it with the detailed map.
