--!strict

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedFirst = game:GetService("ReplicatedFirst")

local folder = ReplicatedFirst:WaitForChild("Animations")

local preloadList = {
	folder:WaitForChild("Base Idle"),
	folder:WaitForChild("Base Walk"),
	folder:WaitForChild("Base Running"),
	folder:WaitForChild("Base Jump"),
}

pcall(function()
	ContentProvider:PreloadAsync(preloadList)
end)
