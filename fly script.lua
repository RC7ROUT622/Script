-- CV7 | LocalScript: put in StarterPlayer > StarterPlayerScripts
-- Pages (use the < > arrows): Fly, Speed & Jump, NoClip, ESP, TP, Settings
-- Works with R6 and R15. Closing the menu does NOT turn features off.
-- Settings page: language (English / Arabic), reset everything, script developers.
-- Header buttons: [-] hides the menu (circle appears in the middle), [X] unloads the script.

-- >>> Icon for the circle button. Leave empty to show "CV7", or use "rbxassetid://ID"
local ICON_IMAGE = ""

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TeamsService = game:GetService("Teams")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- ========== State ==========
local unloaded = false
local conns = {}
local function track(c)
	table.insert(conns, c)
	return c
end

local lang = "en"

local DEFAULT_FLY_SPEED = 50
local flying, flySpeed = false, DEFAULT_FLY_SPEED
local verticalInput = 0
local bv, bg, flyConn, diedConn

local noclip = false
local noclipConn
local noclipOrig = {}

local infJump, jumpConn = false, nil

local customSpawn = nil -- Vector3 of your custom spawn (nil = normal spawn)

local walkDefault, jumpDefault, useJPDefault, jumpHeightDefault = 16, 50, true, 7.2
local customWalk, customJump = nil, nil

local espOn, espAll = false, true
local selPlayers, selTeams = {}, {}
local espObjects = {}


local BLUE = Color3.fromRGB(60, 120, 220)
local GREEN = Color3.fromRGB(60, 160, 80)
local GRAY = Color3.fromRGB(80, 80, 80)
local ORANGE = Color3.fromRGB(200, 120, 40)
local RED = Color3.fromRGB(200, 50, 50)

local function getHum()
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

-- ========== Languages ==========
local STR = {
	en = {
		on = "ON", off = "OFF",
		fly = "Fly",
		flySpeed = "Fly speed",
		walk = "WalkSpeed", jump = "JumpPower",
		reset = "Reset", resetMove = "Reset speed + jump",
		noclip = "NoClip",
		infjump = "Inf Jump",
		credits = "Script developers", back = "Back",
		confirmMsg = "Are you sure you want to close the script? Everything will be turned off.",
		yesClose = "Yes, close", no = "No",
		spawnLabel = "Spawn", spawnCustom = "Custom", spawnDefault = "Default",
		setSpawn = "Set spawn here", tpSpawn = "TP to spawn", resetSpawn = "Reset spawn to normal",
		page_TP = "Teleport",
		roleOwner = "owner/coder", roleIdea = "script idea",
		esp = "ESP", all = "All", players = "Players", teams = "Teams",
		noPlayers = "No other players", noTeams = "No teams in this game",
		page_Fly = "Fly", page_Move = "Speed & Jump", page_Clip = "NoClip",
		page_ESP = "ESP", page_Settings = "Settings",
		language = "Language",
		resetAll = "Reset everything",
	},
	ar = {
		on = "تشغيل", off = "إيقاف",
		fly = "الطيران",
		flySpeed = "سرعة الطيران",
		walk = "سرعة المشي", jump = "قوة القفز",
		reset = "إعادة", resetMove = "إعادة السرعة والقفز",
		noclip = "اختراق الجدران",
		infjump = "قفز لا نهائي",
		credits = "مطورين السكربت", back = "رجوع",
		confirmMsg = "هل أنت متأكد أنك تريد إغلاق السكربت؟ سيتم إيقاف كل شيء.",
		yesClose = "نعم، أغلق", no = "لا",
		spawnLabel = "نقطة الظهور", spawnCustom = "مخصصة", spawnDefault = "افتراضية",
		setSpawn = "تعيين نقطة الظهور هنا", tpSpawn = "انتقل للنقطة", resetSpawn = "إعادة النقطة للوضع الطبيعي",
		page_TP = "الانتقال",
		roleOwner = "المالك / المبرمج", roleIdea = "فكرة السكربت",
		esp = "كشف", all = "الكل", players = "اللاعبون", teams = "الفرق",
		noPlayers = "لا يوجد لاعبون آخرون", noTeams = "لا توجد فرق في هذه اللعبة",
		page_Fly = "الطيران", page_Move = "السرعة والقفز", page_Clip = "اختراق الجدران",
		page_ESP = "كشف اللاعبين", page_Settings = "الإعدادات",
		language = "اللغة",
		resetAll = "إعادة كل شيء",
	},
}

local function T(k)
	return (STR[lang] and STR[lang][k]) or STR.en[k] or k
end

local textBinds = {}
local function bindText(obj, getter, leftAlign)
	table.insert(textBinds, {
		obj = obj,
		getter = getter,
		bold = (obj.Font == Enum.Font.GothamBold),
		left = leftAlign,
	})
	obj.Text = getter()
end

local function refreshTexts()
	for _, e in ipairs(textBinds) do
		local o = e.obj
		if o and o.Parent then
			o.Text = e.getter()
			if lang == "ar" then
				o.Font = e.bold and Enum.Font.SourceSansBold or Enum.Font.SourceSans
			else
				o.Font = e.bold and Enum.Font.GothamBold or Enum.Font.Gotham
			end
			if e.left then
				o.TextXAlignment = (lang == "ar") and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
			end
		end
	end
end

-- ========== UI helpers ==========
local gui = Instance.new("ScreenGui")
gui.Name = "CV7"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true -- we handle the top bar ourselves in clampFrame
gui.Parent = player:WaitForChild("PlayerGui")

-- Keep a frame fully inside the screen (and below the Roblox top bar)
local function clampFrame(frame, allowTop)
	local screen = gui.AbsoluteSize
	local size = frame.AbsoluteSize
	local topInset = GuiService:GetGuiInset().Y
	local pos = frame.AbsolutePosition - gui.AbsolutePosition
	local x = math.clamp(pos.X, 0, math.max(0, screen.X - size.X))
	local minY = allowTop and 0 or topInset
	local y = math.clamp(pos.Y, minY, math.max(minY, screen.Y - size.Y))
	frame.Position = UDim2.fromOffset(x, y)
end

local function makeButton(parent, text, size, pos, color)
	local b = Instance.new("TextButton")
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
	if type(text) == "function" then
		bindText(b, text)
	else
		b.Text = text
	end
	return b
end

local function makeLabel(parent, text, y, h)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, 0, 0, h or 14)
	l.Position = UDim2.new(0, 0, 0, y)
	l.BackgroundTransparency = 1
	l.TextColor3 = Color3.fromRGB(200, 200, 200)
	l.Font = Enum.Font.Gotham
	l.TextSize = 12
	l.TextWrapped = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.Parent = parent
	if type(text) == "function" then
		bindText(l, text, true)
	else
		l.Text = text
	end
	return l
end

local function paintToggle(btn, on)
	btn.BackgroundColor3 = on and GREEN or BLUE
	refreshTexts()
end

-- Track fingers currently on the screen
local activeTouches = {}
track(UserInputService.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		activeTouches[input] = true
	end
end))
track(UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		activeTouches[input] = nil
	end
end))

-- Drag (mouse + touch), always kept inside the screen.
-- If another finger is already on the screen, touching the menu will NOT drag it
-- (taps and button presses still work).
local function makeDraggable(frame, handle, allowTop)
	handle = handle or frame
	local state = { moved = false }
	local dragging, dragInput, startPos, startAbs = false, nil, nil, nil

	handle.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then return end

		if t == Enum.UserInputType.Touch then
			for other in pairs(activeTouches) do
				if other ~= input then return end -- another finger was already down
			end
		end

		dragging = true
		dragInput = input
		state.moved = false
		startPos = input.Position
		startAbs = frame.AbsolutePosition - gui.AbsolutePosition
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end)

	track(UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		local t = input.UserInputType
		-- mouse: any mouse movement; touch: only the finger that started the drag
		if t == Enum.UserInputType.MouseMovement or (t == Enum.UserInputType.Touch and input == dragInput) then
			local d = input.Position - startPos
			if d.Magnitude > 6 then state.moved = true end
			if state.moved then
				frame.Position = UDim2.fromOffset(startAbs.X + d.X, startAbs.Y + d.Y)
				clampFrame(frame, allowTop)
			end
		end
	end))

	return state
end

-- Number row: [-] [box] [+] [Reset]. Set row.onApply / row.onReset later.
local function makeRow(parent, y, initial, step)
	local row = { value = initial }

	local minus = makeButton(parent, "-", UDim2.new(0, 24, 0, 24), UDim2.new(0, 0, 0, y), GRAY)
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, -100, 0, 24)
	box.Position = UDim2.new(0, 28, 0, y)
	box.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
	box.TextColor3 = Color3.new(1, 1, 1)
	box.Font = Enum.Font.Gotham
	box.TextScaled = true
	box.ClearTextOnFocus = false
	box.BorderSizePixel = 0
	box.Parent = parent
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
	local bp = Instance.new("UIPadding", box)
	bp.PaddingTop = UDim.new(0, 3)
	bp.PaddingBottom = UDim.new(0, 3)
	local plus = makeButton(parent, "+", UDim2.new(0, 24, 0, 24), UDim2.new(1, -68, 0, y), GRAY)
	local reset = makeButton(parent, function() return T("reset") end, UDim2.new(0, 40, 0, 24), UDim2.new(1, -40, 0, y), ORANGE)

	function row.set(v)
		row.value = v
		box.Text = tostring(v)
	end
	local function apply()
		if row.onApply then row.onApply(row.value) end
	end

	plus.Activated:Connect(function() row.set(row.value + step) apply() end)
	minus.Activated:Connect(function() row.set(math.max(0, row.value - step)) apply() end)
	box.FocusLost:Connect(function()
		local n = tonumber(box.Text)
		if n then row.set(n) apply() else box.Text = tostring(row.value) end
	end)
	reset.Activated:Connect(function()
		if row.onReset then row.onReset() end
	end)

	row.set(initial)
	return row
end

-- ========== Main panel ==========
local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 190, 0, 172)
panel.Position = UDim2.new(0, 20, 0.5, -86)
panel.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
panel.BorderSizePixel = 0
panel.Active = true
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)
local panelDrag = makeDraggable(panel, nil, true)

local title = Instance.new("TextLabel")
title.Text = "CV7"
title.Size = UDim2.new(0, 50, 0, 18)
title.Position = UDim2.new(0, 6, 0, 3)
title.BackgroundTransparency = 1
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextScaled = true
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = panel

local closeBtn = makeButton(panel, "X", UDim2.new(0, 18, 0, 18), UDim2.new(1, -24, 0, 3), RED)
local minBtn = makeButton(panel, "-", UDim2.new(0, 18, 0, 18), UDim2.new(1, -46, 0, 3), GRAY)

-- Page arrows  <  Page name  >
local pageOrder = { "Fly", "Move", "Clip", "ESP", "TP", "Settings" }
local pageIndex = 1
local creditsFrame
local pages = {}

local prevBtn = makeButton(panel, "<", UDim2.new(0, 30, 0, 20), UDim2.new(0, 6, 0, 26), BLUE)
local nextBtn = makeButton(panel, ">", UDim2.new(0, 30, 0, 20), UDim2.new(1, -36, 0, 26), BLUE)
local pageLabel = Instance.new("TextLabel")
pageLabel.Size = UDim2.new(1, -80, 0, 20)
pageLabel.Position = UDim2.new(0, 40, 0, 26)
pageLabel.BackgroundTransparency = 1
pageLabel.TextColor3 = Color3.new(1, 1, 1)
pageLabel.Font = Enum.Font.GothamBold
pageLabel.TextScaled = true
pageLabel.Parent = panel
local pl = Instance.new("UIPadding", pageLabel)
pl.PaddingTop = UDim.new(0, 3)
pl.PaddingBottom = UDim.new(0, 3)
bindText(pageLabel, function()
	return T("page_" .. pageOrder[pageIndex]) .. "  (" .. pageIndex .. "/" .. #pageOrder .. ")"
end)

local content = Instance.new("Frame")
content.Size = UDim2.new(1, -12, 0, 116)
content.Position = UDim2.new(0, 6, 0, 50)
content.BackgroundTransparency = 1
content.Parent = panel

for _, name in ipairs(pageOrder) do
	local pg = Instance.new("Frame")
	pg.Size = UDim2.new(1, 0, 1, 0)
	pg.BackgroundTransparency = 1
	pg.Visible = false
	pg.Parent = content
	pages[name] = pg
end

local function showPage(i)
	pageIndex = ((i - 1) % #pageOrder) + 1
	if creditsFrame then creditsFrame.Visible = false end
	for idx, name in ipairs(pageOrder) do
		pages[name].Visible = (idx == pageIndex)
	end
	refreshTexts()
end

-- Fly page
local flyBtn = makeButton(pages.Fly, function()
	return T("fly") .. ": " .. (flying and T("on") or T("off"))
end, UDim2.new(1, 0, 0, 26), UDim2.new(0, 0, 0, 0), BLUE)
makeLabel(pages.Fly, function() return T("flySpeed") end, 32)
local flyRow = makeRow(pages.Fly, 48, DEFAULT_FLY_SPEED, 10)
local infBtn = makeButton(pages.Fly, function()
	return T("infjump") .. ": " .. (infJump and T("on") or T("off"))
end, UDim2.new(1, 0, 0, 26), UDim2.new(0, 0, 0, 80), BLUE)

-- Move page
makeLabel(pages.Move, function() return T("walk") end, 0)
local walkRow = makeRow(pages.Move, 14, walkDefault, 4)
makeLabel(pages.Move, function() return T("jump") end, 44)
local jumpRow = makeRow(pages.Move, 58, jumpDefault, 10)
local resetMoveBtn = makeButton(pages.Move, function() return T("resetMove") end, UDim2.new(1, 0, 0, 24), UDim2.new(0, 0, 0, 90), ORANGE)

-- Clip page
local clipBtn = makeButton(pages.Clip, function()
	return T("noclip") .. ": " .. (noclip and T("on") or T("off"))
end, UDim2.new(1, 0, 0, 26), UDim2.new(0, 0, 0, 0), BLUE)

-- ESP page
local espBtn = makeButton(pages.ESP, function()
	return T("esp") .. ": " .. (espOn and T("on") or T("off"))
end, UDim2.new(0, 86, 0, 24), UDim2.new(0, 0, 0, 0), BLUE)
local allBtn = makeButton(pages.ESP, function()
	return T("all") .. ": " .. (espAll and T("on") or T("off"))
end, UDim2.new(0, 88, 0, 24), UDim2.new(1, -88, 0, 0), GREEN)
local playersTabBtn = makeButton(pages.ESP, function() return T("players") end, UDim2.new(0, 87, 0, 20), UDim2.new(0, 0, 0, 28), BLUE)
local teamsTabBtn = makeButton(pages.ESP, function() return T("teams") end, UDim2.new(0, 87, 0, 20), UDim2.new(1, -87, 0, 28), GRAY)

local function makeList(parent, y, h)
	local sf = Instance.new("ScrollingFrame")
	sf.Size = UDim2.new(1, 0, 0, h or 64)
	sf.Position = UDim2.new(0, 0, 0, y or 52)
	sf.BackgroundColor3 = Color3.fromRGB(22, 22, 22)
	sf.BorderSizePixel = 0
	sf.ScrollBarThickness = 3
	sf.CanvasSize = UDim2.new(0, 0, 0, 0)
	sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sf.Parent = parent or pages.ESP
	Instance.new("UICorner", sf).CornerRadius = UDim.new(0, 6)
	local layout = Instance.new("UIListLayout", sf)
	layout.Padding = UDim.new(0, 2)
	return sf
end
local playersList = makeList()
local teamsList = makeList()
teamsList.Visible = false

-- TP page
makeLabel(pages.TP, function()
	return T("spawnLabel") .. ": " .. (customSpawn and T("spawnCustom") or T("spawnDefault"))
end, 0)
local setSpawnBtn = makeButton(pages.TP, function() return T("setSpawn") end, UDim2.new(0.5, -2, 0, 22), UDim2.new(0, 0, 0, 16), BLUE)
local tpSpawnBtn = makeButton(pages.TP, function() return T("tpSpawn") end, UDim2.new(0.5, -2, 0, 22), UDim2.new(0.5, 2, 0, 16), GREEN)
local resetSpawnBtn = makeButton(pages.TP, function() return T("resetSpawn") end, UDim2.new(1, 0, 0, 22), UDim2.new(0, 0, 0, 40), ORANGE)
local tpList = makeList(pages.TP, 64, 52)

-- Settings page
makeLabel(pages.Settings, function() return T("language") end, 0)
local enBtn = makeButton(pages.Settings, "English", UDim2.new(0, 86, 0, 24), UDim2.new(0, 0, 0, 14), GREEN)
local arBtn = makeButton(pages.Settings, "العربية", UDim2.new(0, 86, 0, 24), UDim2.new(1, -86, 0, 14), GRAY)
arBtn.Font = Enum.Font.SourceSansBold
local resetAllBtn = makeButton(pages.Settings, function() return T("resetAll") end, UDim2.new(1, 0, 0, 26), UDim2.new(0, 0, 0, 46), ORANGE)
local creditsBtn = makeButton(pages.Settings, function() return T("credits") end, UDim2.new(1, 0, 0, 26), UDim2.new(0, 0, 0, 78), BLUE)

-- Credits view (covers the Settings page)
creditsFrame = Instance.new("Frame")
creditsFrame.Size = UDim2.new(1, 0, 1, 0)
creditsFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
creditsFrame.BorderSizePixel = 0
creditsFrame.Active = true
creditsFrame.Visible = false
creditsFrame.Parent = pages.Settings
local cTitle = makeLabel(creditsFrame, function() return T("credits") end, 0, 20)
cTitle.TextSize = 16
cTitle.TextColor3 = Color3.new(1, 1, 1)
local cLine1 = makeLabel(creditsFrame, function() return "abd55_55 : " .. T("roleOwner") end, 26, 30)
cLine1.TextSize = 13
cLine1.TextColor3 = Color3.new(1, 1, 1)
local cLine2 = makeLabel(creditsFrame, function() return "Assem11111111 : " .. T("roleIdea") end, 58, 30)
cLine2.TextSize = 13
cLine2.TextColor3 = Color3.new(1, 1, 1)
local creditsBack = makeButton(creditsFrame, function() return T("back") end, UDim2.new(1, 0, 0, 24), UDim2.new(0, 0, 0, 90), BLUE)

showPage(1)

-- Warning popup shown when X is pressed (covers the whole menu)
local confirmFrame = Instance.new("Frame")
confirmFrame.Size = UDim2.new(1, 0, 1, 0)
confirmFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
confirmFrame.BorderSizePixel = 0
confirmFrame.Active = true
confirmFrame.Visible = false
confirmFrame.ZIndex = 10
confirmFrame.Parent = panel
Instance.new("UICorner", confirmFrame).CornerRadius = UDim.new(0, 10)

local warnIcon = Instance.new("TextLabel")
warnIcon.Text = "⚠"
warnIcon.Size = UDim2.new(1, 0, 0, 36)
warnIcon.Position = UDim2.new(0, 0, 0, 10)
warnIcon.BackgroundTransparency = 1
warnIcon.TextColor3 = Color3.fromRGB(255, 200, 0)
warnIcon.Font = Enum.Font.GothamBold
warnIcon.TextScaled = true
warnIcon.ZIndex = 11
warnIcon.Parent = confirmFrame

local warnMsg = Instance.new("TextLabel")
warnMsg.Size = UDim2.new(1, -20, 0, 58)
warnMsg.Position = UDim2.new(0, 10, 0, 52)
warnMsg.BackgroundTransparency = 1
warnMsg.TextColor3 = Color3.new(1, 1, 1)
warnMsg.Font = Enum.Font.Gotham
warnMsg.TextSize = 13
warnMsg.TextWrapped = true
warnMsg.ZIndex = 11
warnMsg.Parent = confirmFrame
bindText(warnMsg, function() return T("confirmMsg") end)

local yesBtn = makeButton(confirmFrame, function() return T("yesClose") end, UDim2.new(0.5, -12, 0, 30), UDim2.new(0, 8, 0, 128), RED)
local noBtn = makeButton(confirmFrame, function() return T("no") end, UDim2.new(0.5, -12, 0, 30), UDim2.new(0.5, 4, 0, 128), GRAY)
yesBtn.ZIndex = 11
noBtn.ZIndex = 11

-- Open button: circle with icon (draggable), shown after X
local openHolder = Instance.new("Frame")
openHolder.Size = UDim2.new(0, 46, 0, 46)
-- Starts in the middle of the screen; after you move it, it stays where you put it
openHolder.Position = UDim2.new(0.5, -23, 0.5, -23)
openHolder.BackgroundTransparency = 1
openHolder.Visible = false
openHolder.Parent = gui

local openBtn = Instance.new("ImageButton")
openBtn.Size = UDim2.new(0, 46, 0, 46)
openBtn.Position = UDim2.new(0, 0, 0, 0)
openBtn.BackgroundColor3 = BLUE
openBtn.BorderSizePixel = 0
openBtn.Image = ICON_IMAGE
openBtn.ScaleType = Enum.ScaleType.Crop
openBtn.Active = true
openBtn.Parent = openHolder
Instance.new("UICorner", openBtn).CornerRadius = UDim.new(1, 0)
if ICON_IMAGE == "" then
	local ph = Instance.new("TextLabel")
	ph.Size = UDim2.new(1, 0, 1, 0)
	ph.BackgroundTransparency = 1
	ph.Text = "CV7"
	ph.TextColor3 = Color3.new(1, 1, 1)
	ph.Font = Enum.Font.GothamBold
	ph.TextScaled = true
	ph.Parent = openBtn
	local pp = Instance.new("UIPadding", ph)
	pp.PaddingTop = UDim.new(0, 14)
	pp.PaddingBottom = UDim.new(0, 14)
	pp.PaddingLeft = UDim.new(0, 5)
	pp.PaddingRight = UDim.new(0, 5)
end

local openDrag = makeDraggable(openHolder, openBtn, true)

-- ========== Ragdoll (FallingDown state) ==========
local HST = Enum.HumanoidStateType
local lockedStates = {
	HST.GettingUp, HST.Ragdoll, HST.Running, HST.RunningNoPhysics,
	HST.Climbing, HST.Jumping, HST.Freefall, HST.Landed, HST.Swimming,
	HST.Seated, HST.PlatformStanding, HST.Physics,
}

local function ragdoll(hum)
	hum.RequiresNeck = false
	hum.AutoRotate = false
	for _, s in ipairs(lockedStates) do hum:SetStateEnabled(s, false) end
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
		for _, s in ipairs(lockedStates) do hum:SetStateEnabled(s, true) end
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

local function cleanupFly()
	flying = false
	if flyConn then flyConn:Disconnect() flyConn = nil end
	if diedConn then diedConn:Disconnect() diedConn = nil end
	if bv then bv:Destroy() bv = nil end
	if bg then bg:Destroy() bg = nil end
	if flyBtn and flyBtn.Parent then paintToggle(flyBtn, false) end
end

local function stopFly()
	if not flying then return end
	cleanupFly()
	unragdoll(player.Character, getHum())
end

local function startFly()
	local char = player.Character
	local hum = getHum()
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root) or flying then return end

	flying = true
	paintToggle(flyBtn, true)
	ragdoll(hum)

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

	diedConn = hum.Died:Connect(cleanupFly)

	local controls = getControls()
	local vel = Vector3.zero

	flyConn = RunService.RenderStepped:Connect(function(dt)
		if not (root and root.Parent) then cleanupFly() return end

		if hum:GetState() ~= HST.FallingDown then
			hum:ChangeState(HST.FallingDown)
		end

		local move = controls and controls:GetMoveVector() or hum.MoveDirection
		local cf = camera.CFrame
		local dir = cf.RightVector * move.X + cf.LookVector * -move.Z + Vector3.new(0, verticalInput, 0)
		if dir.Magnitude > 1 then dir = dir.Unit end

		vel = vel:Lerp(dir * flySpeed, 1 - math.exp(-dt * 6))
		bv.Velocity = vel

		local goal = CFrame.new(root.Position, root.Position + cf.LookVector)
		bg.CFrame = bg.CFrame:Lerp(goal, 1 - math.exp(-dt * 10))
	end)
end

-- ========== NoClip ==========
local function setNoclip(on)
	noclip = on
	paintToggle(clipBtn, on)
	if on then
		if noclipConn then return end
		noclipConn = RunService.Stepped:Connect(function()
			local char = player.Character
			if not char then return end
			for _, p in ipairs(char:GetDescendants()) do
				if p:IsA("BasePart") and p.CanCollide then
					noclipOrig[p] = true
					p.CanCollide = false
				end
			end
		end)
	else
		if noclipConn then noclipConn:Disconnect() noclipConn = nil end
		for p in pairs(noclipOrig) do
			if p.Parent then p.CanCollide = true end
		end
		table.clear(noclipOrig)
	end
end

-- ========== Infinite Jump ==========
local function setInfJump(on)
	infJump = on
	if on then
		if not jumpConn then
			jumpConn = UserInputService.JumpRequest:Connect(function()
				if flying then return end
				local hum = getHum()
				if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
			end)
		end
	else
		if jumpConn then jumpConn:Disconnect() jumpConn = nil end
	end
	paintToggle(infBtn, on)
end

-- ========== WalkSpeed / JumpPower ==========
local function resetWalk()
	customWalk = nil
	local hum = getHum()
	if hum then hum.WalkSpeed = walkDefault end
	walkRow.set(walkDefault)
end

local function resetJump()
	customJump = nil
	local hum = getHum()
	if hum then
		hum.UseJumpPower = useJPDefault
		hum.JumpPower = jumpDefault
		hum.JumpHeight = jumpHeightDefault
	end
	jumpRow.set(jumpDefault)
end

walkRow.onApply = function(n) customWalk = n end
walkRow.onReset = resetWalk
jumpRow.onApply = function(n) customJump = n end
jumpRow.onReset = resetJump
flyRow.onApply = function(n) flySpeed = n end
flyRow.onReset = function()
	flySpeed = DEFAULT_FLY_SPEED
	flyRow.set(flySpeed)
end

-- ========== ESP ==========
local function shouldESP(p)
	if p == player then return false end
	if espAll then return true end
	if selPlayers[p] then return true end
	if p.Team and selTeams[p.Team] then return true end
	return false
end

local function clearESP(p)
	local o = espObjects[p]
	if o then
		o.hl:Destroy()
		o.tag:Destroy()
		espObjects[p] = nil
	end
end

local function applyESP(p)
	clearESP(p)
	if unloaded or not espOn or not shouldESP(p) then return end
	local char = p.Character
	if not char then return end

	task.spawn(function()
		local head = char:WaitForChild("Head", 5)
		if not head then return end
		if unloaded then return end
		if not (espOn and shouldESP(p) and p.Character == char and not espObjects[p]) then return end

		local color = p.Team and p.TeamColor.Color or Color3.fromRGB(255, 60, 60)

		local hl = Instance.new("Highlight")
		hl.Adornee = char
		hl.FillColor = color
		hl.FillTransparency = 0.6
		hl.OutlineColor = color
		hl.OutlineTransparency = 0
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = char

		local tag = Instance.new("BillboardGui")
		tag.Adornee = head
		tag.Size = UDim2.new(0, 110, 0, 18)
		tag.StudsOffset = Vector3.new(0, 2.5, 0)
		tag.AlwaysOnTop = true
		tag.Parent = gui

		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 1, 0)
		label.BackgroundTransparency = 1
		label.TextColor3 = color
		label.TextStrokeTransparency = 0
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.Text = p.Name
		label.Parent = tag

		espObjects[p] = { hl = hl, tag = tag, label = label, char = char }
	end)
end

local function refreshESP()
	for _, p in ipairs(Players:GetPlayers()) do applyESP(p) end
	if not espOn then
		for p in pairs(espObjects) do clearESP(p) end
	end
end

local function updateESPText()
	local myChar = player.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	if not myRoot then return end
	for p, o in pairs(espObjects) do
		local r = o.char and o.char:FindFirstChild("HumanoidRootPart")
		if r then
			local d = math.floor((r.Position - myRoot.Position).Magnitude)
			o.label.Text = p.Name .. " [" .. d .. "]"
		end
	end
end

-- Lists
local function clearList(list)
	for _, c in ipairs(list:GetChildren()) do
		if c:IsA("TextButton") or c:IsA("TextLabel") then c:Destroy() end
	end
end

local function paintAll()
	allBtn.BackgroundColor3 = espAll and GREEN or GRAY
	refreshTexts()
end

local function rebuildPlayerList()
	clearList(playersList)
	local any = false
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			any = true
			local b = makeButton(playersList, p.Name, UDim2.new(1, -4, 0, 20), UDim2.new(), selPlayers[p] and GREEN or GRAY)
			b.Activated:Connect(function()
				if espAll then espAll = false paintAll() end
				selPlayers[p] = not selPlayers[p]
				b.BackgroundColor3 = selPlayers[p] and GREEN or GRAY
				applyESP(p)
			end)
		end
	end
	if not any then
		local l = makeLabel(playersList, T("noPlayers"), 0, 20)
		l.Size = UDim2.new(1, -4, 0, 20)
	end
end

local function rebuildTeamList()
	clearList(teamsList)
	local any = false
	for _, t in ipairs(TeamsService:GetTeams()) do
		any = true
		local b = makeButton(teamsList, t.Name, UDim2.new(1, -4, 0, 20), UDim2.new(), selTeams[t] and GREEN or GRAY)
		b.Activated:Connect(function()
			if espAll then espAll = false paintAll() end
			selTeams[t] = not selTeams[t]
			b.BackgroundColor3 = selTeams[t] and GREEN or GRAY
			refreshESP()
		end)
	end
	if not any then
		local l = makeLabel(teamsList, T("noTeams"), 0, 20)
		l.Size = UDim2.new(1, -4, 0, 20)
	end
end

-- ========== Teleport ==========
local function getRoot()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function teleportTo(cf)
	local root = getRoot()
	if not root then return end
	root.CFrame = cf
	root.AssemblyLinearVelocity = Vector3.zero
end

-- The game's normal spawn for this player
local function getDefaultSpawn()
	local rl = player.RespawnLocation
	if rl and rl.Parent then
		return rl.CFrame + Vector3.new(0, rl.Size.Y / 2 + 3, 0)
	end
	local fallback
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("SpawnLocation") and d.Enabled then
			fallback = fallback or d
			if d.Neutral or d.TeamColor == player.TeamColor then
				return d.CFrame + Vector3.new(0, d.Size.Y / 2 + 3, 0)
			end
		end
	end
	if fallback then
		return fallback.CFrame + Vector3.new(0, fallback.Size.Y / 2 + 3, 0)
	end
	return nil
end

local function rebuildTpList()
	clearList(tpList)
	local any = false
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			any = true
			local b = makeButton(tpList, p.Name, UDim2.new(1, -4, 0, 20), UDim2.new(), GRAY)
			b.Activated:Connect(function()
				local tr = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if tr then teleportTo(tr.CFrame * CFrame.new(0, 2, 4)) end
			end)
		end
	end
	if not any then
		local l = makeLabel(tpList, T("noPlayers"), 0, 20)
		l.Size = UDim2.new(1, -4, 0, 20)
	end
end

local function hookPlayer(p)
	if p == player then return end
	track(p.CharacterAdded:Connect(function() applyESP(p) end))
	track(p:GetPropertyChangedSignal("Team"):Connect(function() applyESP(p) end))
end

for _, p in ipairs(Players:GetPlayers()) do hookPlayer(p) end
track(Players.PlayerAdded:Connect(function(p)
	hookPlayer(p)
	rebuildPlayerList()
	rebuildTpList()
	applyESP(p)
end))
track(Players.PlayerRemoving:Connect(function(p)
	clearESP(p)
	selPlayers[p] = nil
	task.defer(function()
		if not unloaded then rebuildPlayerList() rebuildTpList() end
	end)
end))
track(TeamsService.ChildAdded:Connect(function() rebuildTeamList() end))
track(TeamsService.ChildRemoved:Connect(function()
	task.defer(function()
		if not unloaded then rebuildTeamList() end
	end)
end))

rebuildPlayerList()
rebuildTeamList()
rebuildTpList()

-- ========== Reset everything / Unload ==========
local function resetAll()
	customSpawn = nil
	stopFly()
	setNoclip(false)
	setInfJump(false)
	espOn = false
	paintToggle(espBtn, false)
	espAll = true
	paintAll()
	selPlayers, selTeams = {}, {}
	rebuildPlayerList()
	rebuildTeamList()
	refreshESP()
	flyRow.onReset()
	resetWalk()
	resetJump()
end

local function unload()
	if unloaded then return end
	-- turn everything off first (fly, noclip, esp, speed, jump)
	resetAll()
	unloaded = true
	for p in pairs(espObjects) do clearESP(p) end
	for _, c in ipairs(conns) do c:Disconnect() end
	table.clear(conns)
	gui:Destroy()
end

-- ========== Button wiring ==========
flyBtn.Activated:Connect(function()
	if flying then stopFly() else startFly() end
end)

clipBtn.Activated:Connect(function() setNoclip(not noclip) end)

infBtn.Activated:Connect(function() setInfJump(not infJump) end)

setSpawnBtn.Activated:Connect(function()
	local root = getRoot()
	if root then
		customSpawn = root.Position
		refreshTexts()
	end
end)
tpSpawnBtn.Activated:Connect(function()
	local cf
	if customSpawn then
		cf = CFrame.new(customSpawn + Vector3.new(0, 1, 0))
	else
		cf = getDefaultSpawn()
	end
	if cf then teleportTo(cf) end
end)
resetSpawnBtn.Activated:Connect(function()
	customSpawn = nil
	refreshTexts()
end)

creditsBtn.Activated:Connect(function() creditsFrame.Visible = true end)
creditsBack.Activated:Connect(function() creditsFrame.Visible = false end)

resetMoveBtn.Activated:Connect(function()
	resetWalk()
	resetJump()
end)

espBtn.Activated:Connect(function()
	espOn = not espOn
	paintToggle(espBtn, espOn)
	refreshESP()
end)

allBtn.Activated:Connect(function()
	espAll = not espAll
	paintAll()
	refreshESP()
end)

playersTabBtn.Activated:Connect(function()
	playersList.Visible = true
	teamsList.Visible = false
	playersTabBtn.BackgroundColor3 = BLUE
	teamsTabBtn.BackgroundColor3 = GRAY
end)
teamsTabBtn.Activated:Connect(function()
	playersList.Visible = false
	teamsList.Visible = true
	playersTabBtn.BackgroundColor3 = GRAY
	teamsTabBtn.BackgroundColor3 = BLUE
end)

prevBtn.Activated:Connect(function() showPage(pageIndex - 1) end)
nextBtn.Activated:Connect(function() showPage(pageIndex + 1) end)

-- Language
local function setLang(l)
	lang = l
	enBtn.BackgroundColor3 = (l == "en") and GREEN or GRAY
	arBtn.BackgroundColor3 = (l == "ar") and GREEN or GRAY
	refreshTexts()
	rebuildPlayerList()
	rebuildTeamList()
	rebuildTpList()
end
enBtn.Activated:Connect(function() setLang("en") end)
arBtn.Activated:Connect(function() setLang("ar") end)

resetAllBtn.Activated:Connect(resetAll)

-- [X] asks for confirmation, then unloads the script (everything is turned off and removed)
closeBtn.Activated:Connect(function()
	confirmFrame.Visible = true
end)
yesBtn.Activated:Connect(unload)
noBtn.Activated:Connect(function()
	confirmFrame.Visible = false
end)

-- [-] hides the menu. Features keep running. The open button appears where you last left it (the middle of the screen the first time).
minBtn.Activated:Connect(function()
	panel.Visible = false
	openHolder.Visible = true
	clampFrame(openHolder, true)
end)

openBtn.Activated:Connect(function()
	if openDrag.moved then return end
	panel.Position = openHolder.Position
	panel.Visible = true
	openHolder.Visible = false
	clampFrame(panel, true)
end)

-- Keep both inside the screen when the screen size changes
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	clampFrame(panel, true)
	clampFrame(openHolder, true)
end)
task.defer(function()
	if unloaded then return end
	clampFrame(panel, true)
	clampFrame(openHolder, true)
end)

-- PC extras: E = up, Q = down
track(UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.E then verticalInput = 1
	elseif input.KeyCode == Enum.KeyCode.Q then verticalInput = -1 end
end))
track(UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.Q then
		verticalInput = 0
	end
end))

-- Keep custom WalkSpeed / JumpPower applied + update ESP distances
local acc = 0
track(RunService.Heartbeat:Connect(function(dt)
	local hum = getHum()
	if hum then
		if customWalk then hum.WalkSpeed = customWalk end
		if customJump then
			hum.UseJumpPower = true
			hum.JumpPower = customJump
		end
	end
	if espOn then
		acc += dt
		if acc >= 0.2 then
			acc = 0
			updateESPText()
		end
	end
end))

-- Character (re)spawn: fly stops on reset, other settings stay
local function onCharacter(char)
	cleanupFly()
	table.clear(noclipOrig)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum or unloaded then return end
	walkDefault = hum.WalkSpeed
	jumpDefault = hum.JumpPower
	useJPDefault = hum.UseJumpPower
	jumpHeightDefault = hum.JumpHeight
	if customWalk == nil then walkRow.set(walkDefault) end
	if customJump == nil then jumpRow.set(jumpDefault) end

end

-- Respawn at your custom spawn point (if you set one).
-- Teleports the moment your character exists and keeps you there for a moment,
-- so the game's normal spawn can not pull you back.
local function spawnTeleport(char)
	if not customSpawn then return end
	local root = char:WaitForChild("HumanoidRootPart", 10)
	if not root then return end
	local target = CFrame.new(customSpawn + Vector3.new(0, 1, 0))
	local t0 = os.clock()
	while os.clock() - t0 < 0.4 do
		if unloaded or not customSpawn or player.Character ~= char or not root.Parent then break end
		root.CFrame = target
		root.AssemblyLinearVelocity = Vector3.zero
		RunService.Heartbeat:Wait()
	end
end

track(player.CharacterAdded:Connect(spawnTeleport))
track(player.CharacterAdded:Connect(onCharacter))
if player.Character then task.spawn(onCharacter, player.Character) end
