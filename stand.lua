-- Stand script (LocalScript)
-- Put in: StarterPlayer > StarterPlayerScripts

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local target = nil       -- Player we are attached to
local lastRoot = nil     -- target's root part on the previous frame
local offset = nil       -- our position relative to the target
local aura = nil         -- glow effect (only visible to you)

-- JoJo stand settings (change these to taste)
local SIDE = 2.5         -- studs to their right
local height = 3         -- studs above them (change with the GUI buttons)
local BEHIND = 3         -- studs behind them when standing still
local SWING = 0.4        -- how far their walking pushes you the opposite way
local SMOOTH = 8         -- higher = snappier
local BOB = 0.3          -- floating up and down
local lastHealth = nil   -- used to notice damage
local dodgeUntil = 0     -- when the current dodge ends
local dodgeSide = -1     -- flips each dodge: 1 = right, -1 = left
local DODGE_DISTANCE = 15
local DODGE_TIME = 0.8   -- seconds before returning to the shoulder
local loaded = {}        -- tracks already loaded on this character
local copied = {}        -- [animationId] = our AnimationTrack
local collisions = {}    -- [part] = original CanCollide

---------------- GUI ----------------
local gui = Instance.new("ScreenGui")
gui.Name = "StandGui"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(240, 180)
frame.Position = UDim2.new(0, 20, 0.5, -90)
frame.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
frame.Parent = gui

local function make(class, text, x, y, w, color)
	local obj = Instance.new(class)
	obj.Size = UDim2.fromOffset(w, 30)
	obj.Position = UDim2.fromOffset(x, y)
	obj.BackgroundColor3 = color
	obj.TextColor3 = Color3.new(1, 1, 1)
	obj.Font = Enum.Font.GothamMedium
	obj.TextSize = 14
	obj.Text = text
	obj.Parent = frame
	return obj
end

local box = make("TextBox", "", 10, 10, 220, Color3.fromRGB(55, 55, 65))
box.PlaceholderText = "Enter username"
box.ClearTextOnFocus = false
local attachBtn = make("TextButton", "Summon", 10, 50, 105, Color3.fromRGB(50, 130, 80))
local detachBtn = make("TextButton", "Detach", 125, 50, 105, Color3.fromRGB(160, 60, 60))
local grey = Color3.fromRGB(70, 70, 85)
local downBtn = make("TextButton", "Lower", 10, 90, 70, grey)
local heightLabel = make("TextLabel", "Height: " .. height, 85, 90, 70, Color3.fromRGB(30, 30, 36))
local upBtn = make("TextButton", "Higher", 160, 90, 70, grey)
local status = make("TextLabel", "Not attached", 10, 135, 220, Color3.fromRGB(30, 30, 36))

---------------- Helpers ----------------
local function getParts(plr)
	local char = plr and plr.Character
	if not char then return end
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if root and animator then
		return char, root, animator
	end
end

local function stopCopied()
	for _, track in pairs(copied) do
		track:Stop(0.1)
	end
	table.clear(copied)
end

local function setDefaultAnimations(enabled)
	local char, _, animator = getParts(player)
	if not char then return end
	local animate = char:FindFirstChild("Animate")
	if animate then animate.Disabled = not enabled end
	if not enabled then
		for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
			track:Stop(0)
		end
	end
end

local function land()
	local char, root = getParts(player)
	if not char then return end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char, target.Character }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -500, 0), params)
	if hit then
		root.CFrame = root.CFrame - root.Position + hit.Position + Vector3.new(0, 3.5, 0)
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

local function detach(message)
	if target then
		land()
		target = nil
		stopCopied()
		setDefaultAnimations(true)
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.PlatformStand = false
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
		for part, value in pairs(collisions) do
			part.CanCollide = value
		end
		table.clear(collisions)
	end
	lastRoot, offset = nil, nil
	lastHealth, dodgeUntil = nil, 0
	if aura then
		aura:Destroy()
		aura = nil
	end
	status.Text = message or "Not attached"
end

local function findPlayer(name)
	name = string.lower((string.gsub(name, "%s", "")))
	if name == "" then return end
	local partial = nil
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player then
			local user = string.lower(plr.Name)
			local display = string.lower(plr.DisplayName)
			if user == name then return plr end
			if string.sub(user, 1, #name) == name or string.sub(display, 1, #name) == name then
				partial = plr
			end
		end
	end
	return partial
end

local function attach()
	local found = findPlayer(box.Text)
	if not found then
		status.Text = "Player not found"
		return
	end
	if not getParts(player) or not getParts(found) then
		status.Text = "Character not loaded yet"
		return
	end
	detach()
	target = found
	setDefaultAnimations(false)
	player.Character:FindFirstChildOfClass("Humanoid").PlatformStand = true
	aura = Instance.new("Highlight")
	aura.FillColor = Color3.fromRGB(150, 80, 255)
	aura.OutlineColor = Color3.fromRGB(220, 180, 255)
	aura.FillTransparency = 0.6
	aura.DepthMode = Enum.HighlightDepthMode.Occluded
	aura.Parent = player.Character
	status.Text = "Stand summoned: " .. found.Name
end

attachBtn.Activated:Connect(attach)
detachBtn.Activated:Connect(function() detach() end)

local function changeHeight(amount)
	height = math.clamp(height + amount, 0, 30)
	heightLabel.Text = "Height: " .. height
end
upBtn.Activated:Connect(function() changeHeight(2) end)
downBtn.Activated:Connect(function() changeHeight(-2) end)
box.FocusLost:Connect(function(enterPressed)
	if enterPressed then attach() end
end)

---------------- Animation copying ----------------
local function copyAnimations(theirAnimator, myAnimator)
	-- if an animation is playing twice, only copy the strongest one
	local active = {}
	for _, source in ipairs(theirAnimator:GetPlayingAnimationTracks()) do
		local id = source.Animation and source.Animation.AnimationId
		if id and id ~= "" and (not active[id] or source.WeightCurrent > active[id].WeightCurrent) then
			active[id] = source
		end
	end

	for id, source in pairs(active) do
		local track = loaded[id]
		if not track then
			local anim = Instance.new("Animation")
			anim.AnimationId = id
			track = myAnimator:LoadAnimation(anim)
			loaded[id] = track
		end

		local weight = math.max(source.WeightCurrent, 0.001)
		track.Priority = source.Priority
		track.Looped = source.Looped

		if copied[id] ~= track then
			-- just started: play once and line up the timing
			copied[id] = track
			track:Play(0.1, weight, source.Speed)
			track.TimePosition = source.TimePosition
		else
			track:AdjustSpeed(source.Speed)
			track:AdjustWeight(weight, 0.1)

			-- only correct big drift, and ignore the jump when a loop restarts
			local drift = math.abs(track.TimePosition - source.TimePosition)
			if source.Looped and source.Length > 0 then
				drift = math.min(drift, math.abs(source.Length - drift))
			end
			if track.IsPlaying and drift > 0.35 then
				track.TimePosition = source.TimePosition
			end
		end
	end

	for id, track in pairs(copied) do
		if not active[id] then
			track:Stop(0.1)
			copied[id] = nil
		end
	end
end

---------------- Main loop ----------------
RunService.Stepped:Connect(function()
	if not target or not player.Character then return end
	-- turn off our collisions so we don't fling anyone
	for _, part in ipairs(player.Character:GetDescendants()) do
		if part:IsA("BasePart") and part.CanCollide then
			collisions[part] = true
			part.CanCollide = false
		end
	end
end)

RunService.Heartbeat:Connect(function(dt)
	if not target then return end

	local _, myRoot, myAnimator = getParts(player)
	local _, theirRoot, theirAnimator = getParts(target)
	if not myRoot or not theirRoot then return end

	local look = theirRoot.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then return end
	flat = flat.Unit

	if theirRoot ~= lastRoot then
		offset = Vector3.zero -- start inside them, then glide out
		lastRoot = theirRoot
	end

	-- positive = they walk forward, negative = they walk backward
	local forwardSpeed = theirRoot.AssemblyLinearVelocity:Dot(flat)
	local forward = math.clamp(-BEHIND - forwardSpeed * SWING, -10, 5)

	-- dodge when our health drops
	local health = player.Character:FindFirstChildOfClass("Humanoid").Health
	local now = os.clock()
	local hit = lastHealth ~= nil and health < lastHealth
	lastHealth = health

	if hit and now >= dodgeUntil then
		dodgeSide = -dodgeSide
		dodgeUntil = now + DODGE_TIME
		offset = Vector3.new(dodgeSide * DODGE_DISTANCE, offset.Y, offset.Z) -- instant sidestep
	end

	-- offset is (right, up, forward) from the target
	local side = SIDE
	if now < dodgeUntil then
		side = dodgeSide * DODGE_DISTANCE
	end
	local goal = Vector3.new(side, height, forward)
	offset = offset:Lerp(goal, 1 - math.exp(-SMOOTH * dt))

	local right = flat:Cross(Vector3.yAxis)
	local float = math.sin(os.clock() * 2.5) * BOB
	local standPos = theirRoot.Position
		+ right * offset.X
		+ Vector3.yAxis * (offset.Y + float)
		+ flat * offset.Z

	myRoot.CFrame = CFrame.lookAt(standPos, standPos + flat)
	myRoot.AssemblyLinearVelocity = Vector3.zero
	myRoot.AssemblyAngularVelocity = Vector3.zero

	copyAnimations(theirAnimator, myAnimator)
end)

---------------- Cleanup ----------------
Players.PlayerRemoving:Connect(function(plr)
	if plr == target then detach("Target left the game") end
end)

player.CharacterRemoving:Connect(function()
	detach("You respawned, attach again")
	table.clear(loaded)
end)
