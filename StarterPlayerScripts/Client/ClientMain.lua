--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Boot = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("Boot"))

print("[ClientMain] Calling Boot.Start()")
local ctx = Boot.Start()
print("[ClientMain] Boot returned ctx:", ctx)

local MouseLockScript = script.Parent:WaitForChild("PlayerModule"):WaitForChild("CameraModule"):WaitForChild("MouseLockController")
MouseLockScript:WaitForChild("BoundKeys").Value = "LeftControl"
