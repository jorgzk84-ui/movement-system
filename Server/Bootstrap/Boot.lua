--!strict

local RS = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

require(RS.Shared.Net.Packets)

local ServerRoot = ServerStorage:WaitForChild("Server")
local ServicesFolder = ServerRoot:WaitForChild("Services")
local SystemsFolder = ServerRoot:WaitForChild("Systems")

local MovementServiceModule = require(ServicesFolder:WaitForChild("MovementService"))
local WallRunServer = require(SystemsFolder.Movement:WaitForChild("WallRunServer"))

local Boot = {}
Boot.__index = Boot

local _started = false
local _services = {}

function Boot.Start()
	if _started then return end
	_started = true

	local movementService = MovementServiceModule.new(nil)
	_services.MovementService = movementService
	movementService:Start()

	local wallRunServer = WallRunServer.new()
	_services.WallRunServer = wallRunServer
	wallRunServer:Start()
end

return Boot
