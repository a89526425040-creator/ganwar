# GunWar — Android online FPS prototype

Godot 4.7.2 Android first-person shooter prototype using Photon Fusion 3 Shared-Authority (development preview).

## Online prototype
- Photon Cloud connection in EU region.
- Create a private room with a generated six-character code.
- Join an existing room by entering its code.
- Up to 10 players per room.
- Network-spawned player avatars.
- Automatic replication of player position, rotation and velocity.
- Local first-person controls and remote soldier visuals.
- Shared RPC damage, health, kill counter and respawn prototype.
- Arctic Station FPS map, mobile joystick, look swipe, sprint, jump, automatic fire and reload.

## Controls
- Left virtual joystick: move.
- Drag on the right side: look around.
- FIRE: automatic rifle fire.
- JUMP: jump.
- RUN: sprint.
- R: reload.
- Desktop: WASD, mouse, Shift, Space, R and left mouse button.

## Important limitations
Photon Fusion Godot SDK 3.0.0 is a development preview. This first online prototype uses Shared-Authority: clients own their player objects and damage is broadcast through RPCs. It is suitable for connectivity and gameplay prototyping, not cheat-resistant competitive matchmaking. Health changes are not persisted for late joiners yet. Test with two separate devices and the same room code.

## Photon configuration
The Photon App ID and EU region are configured in Project Settings under Fusion > Connection. The Android export must include the Fusion arm64 GDExtension library.

## Assets
See the repository asset files and original asset licenses.
