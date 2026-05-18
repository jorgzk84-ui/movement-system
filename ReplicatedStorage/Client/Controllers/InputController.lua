--!strict

local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)

local InputController = {}
InputController.__index = InputController

function InputController.new(ctx)
	return setmetatable({
		Ctx = ctx,
		Conns = {} :: { RBXScriptConnection },
	}, InputController)
end

local function bind(self, c: RBXScriptConnection)
	table.insert(self.Conns, c)
end

local function unbindAll(self)
	for _, c in ipairs(self.Conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(self.Conns)
end

function InputController:Start()
	local inputState = self.Ctx.Input

	inputState.RunHeld = false
	inputState.M1Held = false
	inputState.M2Held = false
	inputState.JumpHeld = false
	inputState.WallRunRequestedAt = 0
	inputState.WallRunJumpRequestedAt = 0
	inputState.DashRequestedAt = 0

	bind(self, UserInputService.InputBegan:Connect(function(input, gp)
		if gp then return end

		if input.KeyCode == MovementConfig.Input.RunKey then
			inputState.RunHeld = true
			return
		end

		if input.KeyCode == MovementConfig.Input.DashKey then
			inputState.DashRequestedAt = os.clock()
			return
		end

		if input.KeyCode == Enum.KeyCode.Space then
			inputState.JumpHeld = true
			local char = self.Ctx.Player.Character
			if char and char:GetAttribute("WallRunActive") == true then
				inputState.WallRunJumpRequestedAt = os.clock()
			else
				inputState.WallRunRequestedAt = os.clock()
			end
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			inputState.M1Held = true
			if inputState.RunHeld and inputState.M2Held then
				local movement = self.Ctx.Controllers and self.Ctx.Controllers.Movement
				if movement and movement.TriggerBurst then
					movement:TriggerBurst()
				end
			end
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			inputState.M2Held = true
			return
		end
	end))

	bind(self, UserInputService.InputEnded:Connect(function(input, gp)
		if gp then return end

		if input.KeyCode == MovementConfig.Input.RunKey then inputState.RunHeld = false; return end
		if input.KeyCode == Enum.KeyCode.Space then inputState.JumpHeld = false; return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then inputState.M1Held = false; return end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then inputState.M2Held = false; return end
	end))
end

function InputController:Destroy()
	unbindAll(self)
end

return InputController
