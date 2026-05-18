--!strict

local ServerStorage = game:GetService("ServerStorage")
local Server = ServerStorage:WaitForChild("Server")
local Boot = require(Server.Bootstrap.Boot)

Boot.Start()
