# Movement System — Roblox Studio

A modular, server-authoritative movement system built in Lua with strict typing.

## Features
- **Custom locomotion animator** — directional walk, run, acceleration run, stop animations
- **Wall running** — left/right wall detection, entry/exit animations, wall jump with momentum
- **Dash system** — ground & air dash with momentum preservation and flow state
- **Flow/burst system** — acceleration-based speed scaling
- **Input controller** — clean input abstraction layer
- **ByteNet networking** — efficient packet-based server communication

## Structure

```
ReplicatedFirst/
  Bootstrap/
    Preload.lua              — preloads base animations on join

ReplicatedStorage/
  Client/
    Components/
      Animator/
        AnimationPlayer.lua  — low-level animation track manager with cache
        Animations.lua       — animation ID registry
        LocomotionAnimator.lua — state-driven locomotion logic
      Movement/
        DoubleJump.lua
        StateObserver.lua    — attribute-based state change observer
    Controllers/
      DashController.lua     — dash movement + anim with air/ground variants
      InputController.lua    — input binding layer
      MovementController.lua — speed, flow, burst, character lifecycle
      WallRunController.lua  — wall detection, stick, jump-off physics
  Shared/
    Config/
      MovementConfig.lua     — all tunable values in one place
    State/
      StateDefs.lua          — attribute key definitions
      StateCodec.lua         — encode/decode state values
    Net/
      Packets.lua            — ByteNet packet definitions
    Core/
      Logger.lua
      Maid.lua
      Signal.lua
    Util/
      AnimationUtil.lua

Server/
  Bootstrap/Boot.lua
  Services/MovementService.lua
  Systems/Movement/
    MovementStateMachine.lua
    WallRunServer.lua

StarterPlayerScripts/
  ClientMain.lua
  LockCtrls.lua
```

## Built by
[JorgzK84](https://jorgzk84-ui.github.io/portfolio/) — Roblox Lua Scripter
