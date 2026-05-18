--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Packets = require(ReplicatedStorage.Shared.Net.Packets)

local WallRunServer = {}
WallRunServer.__index = WallRunServer

function WallRunServer.new()
	return setmetatable({
		Started = false,
		LookYByPlayer = {} :: { [Player]: number },
		SprintByPlayer = {} :: { [Player]: boolean },
	}, WallRunServer)
end

function WallRunServer:_clearPlayer(player: Player)
	self.LookYByPlayer[player] = nil
	self.SprintByPlayer[player] = nil
end

local function initChar(char: Model)
	char:SetAttribute("WallRunRequested", false)
	char:SetAttribute("WallRunRequestedAt", 0)
	char:SetAttribute("WallRunLookY", 0)
	char:SetAttribute("WallRunSprintRequested", false)
end

function WallRunServer:Start()
	if self.Started then return end
	self.Started = true

	Packets.WallRunLookUpdate.listen(function(lookY, player)
		self.LookYByPlayer[player] = math.clamp(lookY, -1, 1)
		local char = player.Character
		if char then char:SetAttribute("WallRunLookY", self.LookYByPlayer[player]) end
	end)

	if Packets.WallRunSprintUpdate then
		Packets.WallRunSprintUpdate.listen(function(isSprinting, player)
			self.SprintByPlayer[player] = isSprinting == true
			local char = player.Character
			if char then char:SetAttribute("WallRunSprintRequested", isSprinting == true) end
		end)
	end

	Packets.WallRunStartRequest.listen(function(_, player)
		local char = player.Character
		if not char then return end

		local lookY = self.LookYByPlayer[player]
		char:SetAttribute("WallRunLookY", if typeof(lookY) == "number" then lookY else 0)
		char:SetAttribute("WallRunRequested", true)
		char:SetAttribute("WallRunRequestedAt", os.clock())
	end)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(char) initChar(char) end)
		if player.Character then initChar(player.Character) end
	end)

	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(char) initChar(char) end)
		if player.Character then initChar(player.Character) end
	end

	Players.PlayerRemoving:Connect(function(player)
		self:_clearPlayer(player)
	end)
end

return WallRunServer
