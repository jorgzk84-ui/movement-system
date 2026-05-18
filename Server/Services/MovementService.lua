--!strict

local Players = game:GetService("Players")

local MovementService = {}
MovementService.__index = MovementService

function MovementService.new(stateMachine: any)
	return setmetatable({
		SM = stateMachine,
		_Started = false,
	}, MovementService)
end

local function getHumanoid(char: Model): Humanoid?
	local h = char:FindFirstChildOfClass("Humanoid")
	if h and h:IsA("Humanoid") then return h end
	return nil
end

function MovementService:_OnCharacter(player: Player, char: Model)
	local hum = getHumanoid(char)
	if not hum then return end

	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		pcall(function() hrp:SetNetworkOwner(player) end)
	end

	hum.StateChanged:Connect(function(_, newState)
		if newState == Enum.HumanoidStateType.Landed then
			if self.SM and self.SM.OnLanded then
				self.SM:OnLanded(player)
			end
		end
	end)
end

function MovementService:Start()
	if self._Started then return end
	self._Started = true

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(char)
			self:_OnCharacter(player, char)
		end)
		if player.Character then self:_OnCharacter(player, player.Character) end
	end)

	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(char)
			self:_OnCharacter(player, char)
		end)
		if player.Character then self:_OnCharacter(player, player.Character) end
	end
end

return MovementService
