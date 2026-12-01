-- LocalScript: put in StarterPlayer > StarterPlayerScripts
-- Works with R6 and R15
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local flying = false
local speed = 50
local SPEED_STEP = 10      -- how much + and - change the speed
local verticalInput = 0
local bv, bg, conn

-- ========== UI ==========
local gui = Instance.new("ScreenGui")
gui.Name = "FlyUI"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function makeButton(parent, text, size, pos, color)
	local b = Instance.new("TextButton")
	b.Text = text
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.BorderSizePixel = 0
	b.Parent = parent
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	local pad = Instance.new("UIPadding", b)
	pad.PaddingTop = UDim.new(0, 3)
	pad.PaddingBottom = UDim.new(0, 3)
	return b
end

-- Custom drag (works with mouse + touch, and lets us tell a drag from a click)
local function makeDraggable(frame, handle)
	handle = handle or frame
	local state = { moved = false, locked = false }
	local dragging, startPos, startFramePos = false, nil, nil

	handle.InputBegan:Connect(function(input)
		if state.locked then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			state.moved = false
			startPos = input.Position
			startFramePos = frame.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - startPos
			if d.Magnitude > 6 then state.moved = true end
			if state.moved then
				frame.Position = UDim2.new(
					startFramePos.X.Scale, startFramePos.X.Offset + d.X,
					startFramePos.Y.Scale, startFramePos.Y.Offset + d.Y
				)
			end
		end
	end)

	return state
end

-- Main panel (small)
local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 140, 0, 86)
panel.Position = UDim2.new(0, 20, 0.5, -43)
panel.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
panel.BorderSizePixel = 0
panel.Active = true
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)
local panelDrag = makeDraggable(panel)

local title = Instance.new("TextLabel")
title.Text = "Fly"
title.Size = UDim2.new(0, 36, 0, 18)
title.Position = UDim2.new(0, 6, 0, 3)
title.BackgroundTransparency = 1
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextScaled = true
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = panel

local closeBtn = makeButton(panel, "X", UDim2.new(0, 18, 0, 18), UDim2.new(1, -24, 0, 3), Color3.fromRGB(200, 50, 50))
local lockBtn = makeButton(panel, "Lock", UDim2.new(0, 38, 0, 18), UDim2.new(1, -66, 0, 3), Color3.fromRGB(90, 90, 90))
local flyBtn = makeButton(panel, "Fly: OFF", UDim2.new(1, -12, 0, 24), UDim2.new(0, 6, 0, 25), Color3.fromRGB(60, 120, 220))
local minusBtn = makeButton(panel, "-", UDim2.new(0, 24, 0, 24), UDim2.new(0, 6, 0, 56), Color3.fromRGB(80, 80, 80))
local plusBtn = makeButton(panel, "+", UDim2.new(0, 24, 0, 24), UDim2.new(1, -30, 0, 56), Color3.fromRGB(80, 80, 80))

local speedBox = Instance.new("TextBox")
speedBox.Text = tostring(speed)
speedBox.PlaceholderText = "Speed"
speedBox.Size = UDim2.new(1, -66, 0, 24)
speedBox.Position = UDim2.new(0, 33, 0, 56)
speedBox.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
speedBox.TextColor3 = Color3.new(1, 1, 1)
speedBox.Font = Enum.Font.Gotham
speedBox.TextScaled = true
speedBox.ClearTextOnFocus = false
speedBox.BorderSizePixel = 0
speedBox.Parent = panel
Instance.new("UICorner", speedBox).CornerRadius = UDim.new(0, 6)
local boxPad = Instance.new("UIPadding", speedBox)
boxPad.PaddingTop = UDim.new(0, 3)
boxPad.PaddingBottom = UDim.new(0, 3)

-- Open button (draggable + lockable) shown after X
local openHolder = Instance.new("Frame")
openHolder.Size = UDim2.new(0, 92, 0, 22)
openHolder.Position = UDim2.new(0, 20, 0.5, -11)
openHolder.BackgroundTransparency = 1
openHolder.Visible = false
openHolder.Parent = gui

local openBtn = makeButton(openHolder, "Fly UI", UDim2.new(0, 50, 1, 0), UDim2.new(0, 0, 0, 0), Color3.fromRGB(60, 120, 220))
openBtn.Active = true
local openLockBtn = makeButton(openHolder, "Lock", UDim2.new(0, 38, 1, 0), UDim2.new(1, -38, 0, 0), Color3.fromRGB(90, 90, 90))
local openDrag = makeDraggable(openHolder, openBtn)

-- ========== Ragdoll: FallingDown state (same state you get when flung), R6 + R15 ==========
local HST = Enum.HumanoidStateType
local lockedStates = {
	HST.GettingUp, HST.Ragdoll, HST.Running, HST.RunningNoPhysics,
	HST.Climbing, HST.Jumping, HST.Freefall, HST.Landed, HST.Swimming,
	HST.Seated, HST.PlatformStanding, HST.Physics,
}

local function ragdoll(char, hum)
	hum.RequiresNeck = false
	hum.AutoRotate = false
	for _, s in ipairs(lockedStates) do
		hum:SetStateEnabled(s, false)
	end
	hum:SetStateEnabled(HST.FallingDown, true)
	hum:ChangeState(HST.FallingDown)
end

local function unragdoll(char, hum)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		local _, yaw, _ = root.CFrame:ToOrientation()
		root.CFrame = CFrame.new(root.Position + Vector3.new(0, 2, 0)) * CFrame.Angles(0, yaw, 0)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
	if hum then
		for _, s in ipairs(lockedStates) do
			hum:SetStateEnabled(s, true)
		end
		hum.RequiresNeck = true
		hum.AutoRotate = true
		hum:ChangeState(HST.GettingUp)
	end
end

-- ========== Fly ==========
local function getControls()
	local ok, controls = pcall(function()
		return require(player.PlayerScripts:WaitForChild("PlayerModule")):GetControls()
	end)
	return ok and controls or nil
end

local function stopFly()
	if not flying then return end
	flying = false
	flyBtn.Text = "Fly: OFF"
	if conn then conn:Disconnect() conn = nil end
	if bv then bv:Destroy() bv = nil end
	if bg then bg:Destroy() bg = nil end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	unragdoll(char, hum)
end

local function startFly()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root) or flying then return end

	flying = true
	flyBtn.Text = "Fly: ON"

	ragdoll(char, hum)

	bv = Instance.new("BodyVelocity")
	bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
	bv.Velocity = Vector3.zero
	bv.Parent = root

	bg = Instance.new("BodyGyro")
	bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
	bg.P = 2e4
	bg.D = 1000
	bg.CFrame = root.CFrame
	bg.Parent = root

	local controls = getControls()
	local vel = Vector3.zero

	conn = RunService.RenderStepped:Connect(function(dt)
		if not (root and root.Parent) then stopFly() return end

		-- Keep the character ragdolled the whole time you fly
		if hum:GetState() ~= HST.FallingDown then
			hum:ChangeState(HST.FallingDown)
		end

		local move = controls and controls:GetMoveVector() or hum.MoveDirection
		local cf = camera.CFrame
		local dir = cf.RightVector * move.X + cf.LookVector * -move.Z + Vector3.new(0, verticalInput, 0)
		if dir.Magnitude > 1 then dir = dir.Unit end

		-- Smooth acceleration / deceleration
		vel = vel:Lerp(dir * speed, 1 - math.exp(-dt * 6))
		bv.Velocity = vel

		-- Smooth turning toward where the camera looks
		local goal = CFrame.new(root.Position, root.Position + cf.LookVector)
		bg.CFrame = bg.CFrame:Lerp(goal, 1 - math.exp(-dt * 10))
	end)
end

-- ========== Buttons ==========
flyBtn.Activated:Connect(function()
	if flying then stopFly() else startFly() end
end)

local function setSpeed(n)
	speed = n
	speedBox.Text = tostring(speed)
end

plusBtn.Activated:Connect(function() setSpeed(speed + SPEED_STEP) end)
minusBtn.Activated:Connect(function() setSpeed(math.max(0, speed - SPEED_STEP)) end)

-- Typing: any number, no limit
speedBox.FocusLost:Connect(function()
	local n = tonumber(speedBox.Text)
	if n then setSpeed(n) else speedBox.Text = tostring(speed) end
end)

-- Lock / unlock (separate lock for the panel and for the open button)
local function bindLock(btn, drag)
	btn.Activated:Connect(function()
		drag.locked = not drag.locked
		btn.Text = drag.locked and "Unlock" or "Lock"
		btn.BackgroundColor3 = drag.locked and Color3.fromRGB(60, 160, 80) or Color3.fromRGB(90, 90, 90)
	end)
end
bindLock(lockBtn, panelDrag)
bindLock(openLockBtn, openDrag)

closeBtn.Activated:Connect(function()
	stopFly()
	-- reopen button appears where the panel was, unless it is locked in place
	if not openDrag.locked then openHolder.Position = panel.Position end
	panel.Visible = false
	openHolder.Visible = true
end)

openBtn.Activated:Connect(function()
	if openDrag.moved then return end -- it was a drag, not a click
	-- panel appears where the button is, unless the panel is locked in place
	if not panelDrag.locked then panel.Position = openHolder.Position end
	panel.Visible = true
	openHolder.Visible = false
end)

-- PC extras: E = up, Q = down
UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.E then verticalInput = 1
	elseif input.KeyCode == Enum.KeyCode.Q then verticalInput = -1 end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.Q then
		verticalInput = 0
	end
end)

-- Reset on respawn
player.CharacterAdded:Connect(function()
	flying = false
	flyBtn.Text = "Fly: OFF"
	if conn then conn:Disconnect() conn = nil end
	bv, bg = nil, nil
end)
