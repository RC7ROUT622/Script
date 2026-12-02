--[[
	Freecam - MOBILE (LocalScript)
	Put in: StarterPlayer > StarterPlayerScripts

	Tap "CAM" to toggle. Drag it anywhere to move it.
	Tap the lock icon to lock the button in place (tap again to unlock).
	Left joystick:   move
	Drag right side: look around
	UP / DOWN:       fly up / down
	+ / -:           change speed

	Player controls (thumbstick + jump) are disabled while freecam is on,
	so your character will NOT move.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local BASE_SPEED = 30
local LOOK_SENS = 0.25 -- degrees per pixel
local JOY_RADIUS = 60

local enabled = false
local speed = BASE_SPEED
local yaw, pitch = 0, 0
local pos = Vector3.zero
local moveVec = Vector2.zero -- joystick (x = right, y = forward)
local vert = 0 -- -1, 0, 1
local moveTouch, lookTouch = nil, nil
local controls = nil

------------------------------------------------------------ UI
local gui = Instance.new("ScreenGui")
gui.Name = "FreecamMobile"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.Parent = player:WaitForChild("PlayerGui")

local function makeButton(text, size, position)
	local b = Instance.new("TextButton")
	b.Text = text
	b.Size = size
	b.Position = position
	b.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	b.BackgroundTransparency = 0.35
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextScaled = true
	b.Font = Enum.Font.GothamBold
	b.AutoButtonColor = true
	b.ZIndex = 5
	b.Parent = gui
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 12)
	return b
end

-- CAM + lock buttons live in one container so they drag together
local container = Instance.new("Frame")
container.Size = UDim2.fromOffset(125, 40)
container.Position = UDim2.new(1, -135, 0, 70)
container.BackgroundTransparency = 1
container.Parent = gui

local toggleBtn = makeButton("CAM", UDim2.fromOffset(75, 40), UDim2.fromOffset(0, 0))
toggleBtn.Parent = container

local lockBtn = makeButton("🔓", UDim2.fromOffset(45, 40), UDim2.fromOffset(80, 0))
lockBtn.Parent = container

-- Everything that only shows while freecam is on
local panel = Instance.new("Frame")
panel.Size = UDim2.fromScale(1, 1)
panel.BackgroundTransparency = 1
panel.Visible = false
panel.Parent = gui

-- Look pad (right ~60% of the screen, behind the buttons)
local lookPad = Instance.new("Frame")
lookPad.Size = UDim2.fromScale(0.6, 1)
lookPad.Position = UDim2.fromScale(0.4, 0)
lookPad.BackgroundTransparency = 1
lookPad.Active = true
lookPad.ZIndex = 1
lookPad.Parent = panel

-- Joystick
local joyBase = Instance.new("Frame")
joyBase.Size = UDim2.fromOffset(JOY_RADIUS * 2 + 20, JOY_RADIUS * 2 + 20)
joyBase.Position = UDim2.new(0, 40, 1, -(JOY_RADIUS * 2 + 60))
joyBase.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
joyBase.BackgroundTransparency = 0.5
joyBase.Active = true
joyBase.ZIndex = 3
joyBase.Parent = panel
Instance.new("UICorner", joyBase).CornerRadius = UDim.new(1, 0)

local knob = Instance.new("Frame")
knob.Size = UDim2.fromOffset(60, 60)
knob.AnchorPoint = Vector2.new(0.5, 0.5)
knob.Position = UDim2.fromScale(0.5, 0.5)
knob.BackgroundColor3 = Color3.fromRGB(230, 230, 230)
knob.BackgroundTransparency = 0.2
knob.ZIndex = 4
knob.Parent = joyBase
Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

local function panelButton(text, size, position)
	local b = makeButton(text, size, position)
	b.Parent = panel
	return b
end

local upBtn = panelButton("UP", UDim2.fromOffset(80, 55), UDim2.new(1, -100, 1, -190))
local downBtn = panelButton("DOWN", UDim2.fromOffset(80, 55), UDim2.new(1, -100, 1, -120))
local plusBtn = panelButton("+", UDim2.fromOffset(50, 45), UDim2.new(1, -170, 1, -190))
local minusBtn = panelButton("-", UDim2.fromOffset(50, 45), UDim2.new(1, -170, 1, -140))

local function hold(btn, value)
	btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			vert = value
			local conn
			conn = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					if vert == value then vert = 0 end
					conn:Disconnect()
				end
			end)
		end
	end)
end
hold(upBtn, 1)
hold(downBtn, -1)

plusBtn.Activated:Connect(function() speed = math.clamp(speed * 1.4, 2, 500) end)
minusBtn.Activated:Connect(function() speed = math.clamp(speed / 1.4, 2, 500) end)

------------------------------------------------------------ Touch handling
local function updateJoystick(input)
	local center = joyBase.AbsolutePosition + joyBase.AbsoluteSize / 2
	local delta = Vector2.new(input.Position.X, input.Position.Y) - center
	if delta.Magnitude > JOY_RADIUS then
		delta = delta.Unit * JOY_RADIUS
	end
	knob.Position = UDim2.new(0.5, delta.X, 0.5, delta.Y)
	moveVec = Vector2.new(delta.X / JOY_RADIUS, -delta.Y / JOY_RADIUS)
end

local function resetJoystick()
	moveTouch = nil
	moveVec = Vector2.zero
	knob.Position = UDim2.fromScale(0.5, 0.5)
end

joyBase.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch and not moveTouch then
		moveTouch = input
		updateJoystick(input)
	end
end)

lookPad.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch and not lookTouch then
		lookTouch = input
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not enabled then return end
	if input == moveTouch then
		updateJoystick(input)
	elseif input == lookTouch then
		yaw = yaw - input.Delta.X * LOOK_SENS
		pitch = math.clamp(pitch - input.Delta.Y * LOOK_SENS, -89, 89)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input == moveTouch then
		resetJoystick()
	elseif input == lookTouch then
		lookTouch = nil
	end
end)

------------------------------------------------------------ Freecam
local function step(dt)
	local rot = CFrame.fromOrientation(math.rad(pitch), math.rad(yaw), 0)
	local move = Vector3.new(moveVec.X, vert, -moveVec.Y)
	if move.Magnitude > 0 then
		pos += (rot * move) * speed * dt
	end
	camera.CFrame = CFrame.new(pos) * rot
end

local function getControls()
	local ok, c = pcall(function()
		return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")):GetControls()
	end)
	return ok and c or nil
end

local function enable()
	if enabled then return end
	enabled = true

	controls = getControls()
	if controls then controls:Disable() end -- freezes the character

	local x, y = camera.CFrame:ToOrientation()
	pitch, yaw = math.deg(x), math.deg(y)
	pos = camera.CFrame.Position

	camera.CameraType = Enum.CameraType.Scriptable
	panel.Visible = true
	toggleBtn.Text = "EXIT"
	RunService:BindToRenderStep("FreecamMobile", Enum.RenderPriority.Camera.Value + 1, step)
end

local function disable()
	if not enabled then return end
	enabled = false

	RunService:UnbindFromRenderStep("FreecamMobile")
	resetJoystick()
	lookTouch = nil
	vert = 0
	panel.Visible = false
	toggleBtn.Text = "CAM"

	if controls then controls:Enable() end

	camera.CameraType = Enum.CameraType.Custom
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then camera.CameraSubject = hum end
end

------------------------------------------------------------ Drag + lock
local locked = false
local dragInput, dragStart, startAbs, dragged

lockBtn.Activated:Connect(function()
	locked = not locked
	lockBtn.Text = locked and "🔒" or "🔓"
	lockBtn.BackgroundColor3 = locked and Color3.fromRGB(40, 120, 60) or Color3.fromRGB(30, 30, 30)
end)

toggleBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragInput = input
		dragStart = Vector2.new(input.Position.X, input.Position.Y)
		startAbs = container.AbsolutePosition
		dragged = false
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not dragInput then return end
	local isDrag = input == dragInput
		or (dragInput.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement)
	if not isDrag then return end

	local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
	if delta.Magnitude > 8 then
		dragged = true -- a swipe never counts as a tap
	end
	if dragged and not locked then
		local screen = gui.AbsoluteSize
		local size = container.AbsoluteSize
		local p = startAbs + delta
		p = Vector2.new(
			math.clamp(p.X, 0, math.max(0, screen.X - size.X)),
			math.clamp(p.Y, 0, math.max(0, screen.Y - size.Y))
		)
		container.Position = UDim2.fromOffset(p.X, p.Y)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input == dragInput then
		dragInput = nil
		if not dragged then
			if enabled then disable() else enable() end
		end
	end
end)

player.CharacterAdded:Connect(function()
	if enabled then disable() end
end)
