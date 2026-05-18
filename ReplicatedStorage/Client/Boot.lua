--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Boot = {}

local function findModule(parent: Instance, name: string): ModuleScript?
	local direct = parent:FindFirstChild(name)
	if direct and direct:IsA("ModuleScript") then return direct end
	for _, ch in ipairs(parent:GetDescendants()) do
		if ch:IsA("ModuleScript") and ch.Name == name then return ch end
	end
	return nil
end

function Boot.Start()
	local Client = ReplicatedStorage:WaitForChild("Client")
	local Components = Client:WaitForChild("Components")
	local Controllers = Client:WaitForChild("Controllers")

	require(ReplicatedStorage.Shared.Net.Packets)
	print("[ClientBoot] Packets registered")

	local Animations = require(findModule(Components, "Animations") :: ModuleScript)
	local InputController = require(findModule(Controllers, "InputController") :: ModuleScript)
	local MovementController = require(findModule(Controllers, "MovementController") :: ModuleScript)
	local WallRunController = require(findModule(Controllers, "WallRunController") :: ModuleScript)
	local DashController = require(findModule(Controllers, "DashController") :: ModuleScript)

	local ctx = {
		Player = Players.LocalPlayer,
		Input = {
			RunHeld = false,
			M1Held = false,
			M2Held = false,
			JumpHeld = false,
			WallRunRequestedAt = 0,
			WallRunJumpRequestedAt = 0,
		},
		Controllers = {},
	}

	do
		local _ = (Animations :: any).Basic.Idle
		local __ = (Animations :: any).Basic.Walk
		local ___ = (Animations :: any).Basic.Run
		local ____ = (Animations :: any).Basic.Jump
	end

	local movement = (MovementController :: any).new(ctx)
	local input = (InputController :: any).new(ctx)
	local wallRun = (WallRunController :: any).new(ctx)
	local dash = (DashController :: any).new(ctx)

	ctx.Controllers.Movement = movement
	ctx.Controllers.Input = input
	ctx.Controllers.WallRun = wallRun
	ctx.Controllers.Dash = dash

	movement:Start()
	input:Start()
	wallRun:Start()
	dash:Start()

	print("[ClientBoot] All controllers started")
	return ctx
end

return Boot
