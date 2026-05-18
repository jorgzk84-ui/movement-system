--!strict

local AnimationPlayer = {}
AnimationPlayer.__index = AnimationPlayer

type TrackCache = {
	[number]: AnimationTrack
}

export type AnimationPlayer = typeof(setmetatable({} :: {
	Humanoid: Humanoid,
	Animator: Animator,
	Cache: TrackCache,
}, AnimationPlayer))

local function ensureAnimator(humanoid: Humanoid): Animator
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		return animator
	end
	animator = Instance.new("Animator")
	animator.Parent = humanoid
	return animator
end

local function normalizeId(id: number): string
	return "rbxassetid://" .. tostring(id)
end

local function loadTrack(self: AnimationPlayer, id: number): AnimationTrack
	local existing = self.Cache[id]
	if existing then
		return existing
	end

	local anim = Instance.new("Animation")
	anim.AnimationId = normalizeId(id)

	local track = self.Animator:LoadAnimation(anim)
	self.Cache[id] = track

	task.defer(function()
		task.wait(0.15)
		if track.Parent and track.Length <= 0 then
			warn("[AnimationPlayer] Track length is 0 (invalid/unavailable or wrong rig):", id, track.Animation and track.Animation.AnimationId)
		end
	end)

	return track
end

function AnimationPlayer.new(humanoid: Humanoid)
	local animator = ensureAnimator(humanoid)

	return setmetatable({
		Humanoid = humanoid,
		Animator = animator,
		Cache = {} :: TrackCache,
	}, AnimationPlayer)
end

function AnimationPlayer:GetTrack(id: number): AnimationTrack
	return loadTrack(self, id)
end

function AnimationPlayer:Preload(ids: { number }, priority: Enum.AnimationPriority?)
	local pr = priority or Enum.AnimationPriority.Movement
	for _, id in ipairs(ids) do
		local track = loadTrack(self, id)
		track.Priority = pr
	end
end

function AnimationPlayer:SetPriority(id: number, priority: Enum.AnimationPriority)
	local track = loadTrack(self, id)
	track.Priority = priority
end

function AnimationPlayer:IsPlaying(id: number): boolean
	local track = self.Cache[id]
	return track ~= nil and track.IsPlaying
end

function AnimationPlayer:Stop(id: number, fadeTime: number?)
	local track = self.Cache[id]
	if not track then
		return
	end
	if track.IsPlaying then
		pcall(function()
			track:Stop(fadeTime or 0.12)
		end)
	end
end

function AnimationPlayer:StopAll(fadeTime: number?)
	for _, track in pairs(self.Cache) do
		if track.IsPlaying then
			pcall(function()
				track:Stop(fadeTime or 0.12)
			end)
		end
	end
end

function AnimationPlayer:Play(
	id: number,
	fadeTime: number?,
	priority: Enum.AnimationPriority?,
	weight: number?,
	speed: number?
): AnimationTrack
	local track = loadTrack(self, id)

	if priority then
		track.Priority = priority
	end

	if weight then
		pcall(function()
			track:AdjustWeight(weight, fadeTime or 0.12)
		end)
	end

	if speed then
		pcall(function()
			track:AdjustSpeed(speed)
		end)
	end

	if not track.IsPlaying then
		pcall(function()
			track:Play(fadeTime or 0.12)
		end)
	end

	return track
end

function AnimationPlayer:Destroy()
	for _, track in pairs(self.Cache) do
		pcall(function()
			track:Stop(0)
			track:Destroy()
		end)
	end
	self.Cache = {}
end

print("[AnimationPlayer] Initialized")
return AnimationPlayer
