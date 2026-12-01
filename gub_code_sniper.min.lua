-- GUB CODE SNIPER
local cloneref = cloneref or function(o) return o end
local function svc(name)
local ok, s = pcall(function() return game:GetService(name) end)
if not ok or not s then return nil end
local ok2, r = pcall(cloneref, s)
if ok2 and r then return r end
return s
end
local Players = svc("Players")
local ReplicatedStorage = svc("ReplicatedStorage")
local RunService = svc("RunService")
local UserInputService = svc("UserInputService")
local HttpService = svc("HttpService")
local TweenService = svc("TweenService")
local CoreGui = svc("CoreGui")
local player = Players.LocalPlayer
if not player then
Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
player = Players.LocalPlayer
end
local playerGui = player:WaitForChild("PlayerGui")
local env = (typeof(getgenv) == "function" and getgenv()) or _G
if env.GubSniperStop then pcall(env.GubSniperStop) end
if env.CursedRedeemerStop then pcall(env.CursedRedeemerStop) end
local getupvalues = (debug and debug.getupvalues) or getupvalues
local getconns = getconnections or (debug and debug.getconnections)
local setupv = (debug and debug.setupvalue) or setupvalue
local CONFIG_FILE = "gub_code_sniper.json"
local cfg = {
sniper = true,
autoSubmit = true,
submitAfter = 3,
retypeInvalid = false,
redeemDelay = 0.05,
}
pcall(function()
if type(isfile) == "function" and type(readfile) == "function" and isfile(CONFIG_FILE) then
local decoded = HttpService:JSONDecode(readfile(CONFIG_FILE))
if type(decoded) == "table" then
for key, value in pairs(cfg) do
local got = decoded[key]
if type(got) == type(value) then cfg[key] = got end
end
cfg.submitAfter = math.clamp(math.floor(tonumber(cfg.submitAfter) or 3), 1, 5)
cfg.redeemDelay = math.clamp(tonumber(cfg.redeemDelay) or 0.05, 0.01, 3.00)
end
end
end)
local function saveConfig()
if type(writefile) ~= "function" then return end
pcall(function() writefile(CONFIG_FILE, HttpService:JSONEncode(cfg)) end)
end
local UI_NAME = "GubCodeSniper"
local UI = {}
local conns = {}
local stopEverything
local _seen = {}
local _capturedParts = {}
local _lastBox = nil
local _focused = nil
local _lastWatchedBox = nil
local _lastNonBlankText = ""
local _boxTextConn, _boxAncestryConn
local _pendingText, _pendingBox, _pendingUntil, _pendingToken = nil, nil, 0, 0
local _solvedCount = 0
local _askedCount = 0
local GUI
local logRich, clearLog
local setStatus
local typeAndSubmitCode, appendToBox, clearCapture
local rememberPending, clearPending, handleFeedback
local applyPowerVisual
local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function stripRich(s)
if type(s) ~= "string" then return tostring(s) end
return (s:gsub("<[^>]->", ""))
end
local function upperClean(s)
return (tostring(s or ""):upper():gsub("%s+", ""):gsub("[%?%.%,!\"'`\n\r]", ""))
end
local function isOurGui(instance)
local node = instance
for _ = 1, 12 do
if not node then break end
if node.Name == UI_NAME then return true end
node = node.Parent
end
return false
end
local function isVisibleChain(inst)
local node = inst
while node do
if node:IsA("GuiObject") and not node.Visible then return false end
if node:IsA("ScreenGui") then return node.Enabled end
node = node.Parent
end
return true
end
local function findAllTextBoxes(pg)
local boxes = {}
for _, gui in ipairs(pg:GetChildren()) do
if gui:IsA("ScreenGui") and gui.Enabled and not isOurGui(gui) then
for _, d in ipairs(gui:GetDescendants()) do
if d:IsA("TextBox") and not isOurGui(d) then boxes[#boxes + 1] = d end
end
end
end
return boxes
end
local function findCodeButtons(pg)
local btns = {}
for _, gui in ipairs(pg:GetChildren()) do
if gui:IsA("ScreenGui") and gui.Enabled and not isOurGui(gui) then
for _, d in ipairs(gui:GetDescendants()) do
if (d:IsA("TextButton") or d:IsA("ImageButton")) and not isOurGui(d) then
local n = d.Name:lower()
local pn = (d.Parent and d.Parent.Name or ""):lower()
if (n:find("code") or n:find("redeem") or pn:find("code") or pn:find("redeem"))
and isVisibleChain(d) then
btns[#btns + 1] = d
end
end
end
end
end
return btns
end
local function fireConnections(signal, ...)
if typeof(getconns) ~= "function" then return false end
local ok, connections = pcall(getconns, signal)
if not ok or type(connections) ~= "table" then return false end
local args = table.pack(...)
local fired = false
for _, connection in ipairs(connections) do
local fireOk = pcall(function()
if connection.Enabled ~= false then
if args.n > 0 then connection:Fire(table.unpack(args, 1, args.n))
else connection:Fire() end
end
end)
fired = fired or fireOk
end
return fired
end
local function clickButton(btn)
if not btn then return false end
local methods = {}
methods[#methods+1] = function() btn.MouseButton1Click:Fire() end
methods[#methods+1] = function() btn.Activated:Fire() end
if typeof(firesignal) == "function" then
methods[#methods+1] = function() firesignal(btn.MouseButton1Click) end
methods[#methods+1] = function() firesignal(btn.Activated) end
end
if typeof(getconns) == "function" then
methods[#methods+1] = function()
local ok, cs = pcall(getconns, btn.MouseButton1Click)
if ok and type(cs) == "table" then
for _, c in ipairs(cs) do pcall(function() c:Fire() end) end
end
local ok2, cs2 = pcall(getconns, btn.Activated)
if ok2 and type(cs2) == "table" then
for _, c in ipairs(cs2) do pcall(function() c:Fire() end) end
end
end
end
if typeof(fireclick) == "function" then
methods[#methods+1] = function() fireclick(btn) end
end
local anyOk = false
for _, fn in ipairs(methods) do
local ok = pcall(fn)
anyOk = anyOk or ok
end
return anyOk
end
local function fireBoxFocusLost(box)
if not box then return false end
local anyFired = false
if typeof(firesignal) == "function" then
local ok = pcall(firesignal, box.FocusLost, true)
anyFired = anyFired or ok
end
if typeof(getconns) == "function" then
local ok, cs = pcall(getconns, box.FocusLost)
if ok and type(cs) == "table" then
for _, c in ipairs(cs) do
local fn
pcall(function() fn = c.Function end)
if fn and typeof(getupvalues) == "function" and typeof(setupv) == "function" then
local uOk, ups = pcall(getupvalues, fn)
if uOk and type(ups) == "table" then
for i, v in pairs(ups) do
if type(v) == "boolean" and v == true then
pcall(setupv, fn, i, false)
end
end
end
end
local fOk = pcall(function()
if c.Enabled ~= false then c:Fire(true) end
end)
anyFired = anyFired or fOk
end
end
end
return anyFired
end
local function releaseFocus(box)
pcall(function() box:ReleaseFocus(false) end)
pcall(function()
local vim = game:GetService("VirtualInputManager")
if vim then
vim:SendMouseButtonEvent(0, 0, 0, true, game, 0)
task.wait(0.03)
vim:SendMouseButtonEvent(0, 0, 0, false, game, 0)
end
end)
pcall(function() box:ReleaseFocus(false) end)
end
local RedeemCache = { box = nil, button = nil, frame = nil }
local function writeCodeToBox(box, code)
if not box then return false end
pcall(function()
box.Text = code
end)
return box.Text == code
end
local function cacheStillValid()
local box, frame = RedeemCache.box, RedeemCache.frame
return box and box.Parent and frame and frame.Parent
end
local function currentCodeBox()
if cacheStillValid() then return RedeemCache.box end
local pg = playerGui or player:FindFirstChildOfClass("PlayerGui")
if not pg then return nil end
local codesGui = pg:FindFirstChild("Codes")
if codesGui then
local codesFrame = codesGui:FindFirstChild("Codes") or codesGui
local redeem = codesFrame and codesFrame:FindFirstChild("CodeRedeem")
local exact = redeem and redeem:FindFirstChild("TextBox")
if exact and exact:IsA("TextBox") then
RedeemCache.box = exact
RedeemCache.frame = codesFrame
return exact
end
for _, d in ipairs(codesGui:GetDescendants()) do
if d:IsA("TextBox") and not isOurGui(d) then
RedeemCache.box = d
RedeemCache.frame = codesFrame
return d
end
end
end
for _, box in ipairs(findAllTextBoxes(pg)) do
if isVisibleChain(box) then return box end
end
return nil
end
local function findSubmitButton(box)
if not box then return nil end
local names = { "submit", "redeem", "claim", "confirm", "enter", "send", "apply", "ok", "use", "go", "check" }
local node = box.Parent
for _ = 1, 8 do
if not node then break end
for _, d in ipairs(node:GetDescendants()) do
if (d:IsA("TextButton") or d:IsA("ImageButton")) and not isOurGui(d) and d ~= box then
local n = d.Name:lower()
local txt = ""
pcall(function() txt = tostring(d.Text):lower() end)
for _, key in ipairs(names) do
if (n:find(key) or txt:find(key)) and isVisibleChain(d) then return d end
end
end
end
node = node.Parent
end
return nil
end
typeAndSubmitCode = function(code)
if not player then return false, "no LP" end
local pg = player:FindFirstChildOfClass("PlayerGui")
if not pg then return false, "no PlayerGui" end
code = tostring(code or "")
if code == "" then return false, "empty code" end
local codesGui = pg:FindFirstChild("Codes")
if codesGui then
if codesGui:IsA("ScreenGui") then
codesGui.Enabled = true
end
local codesFrame = codesGui:FindFirstChild("Codes") or codesGui
if codesFrame then
if codesFrame:IsA("GuiObject") then
codesFrame.Visible = true
end
local cur = codesFrame
while cur and cur ~= codesGui do
if cur:IsA("GuiObject") then cur.Visible = true end
cur = cur.Parent
end
local box = nil
for _, d in ipairs(codesFrame:GetDescendants()) do
if d:IsA("TextBox") and not isOurGui(d) then
box = d
break
end
end
local submitBtn = nil
for _, d in ipairs(codesFrame:GetDescendants()) do
if (d:IsA("TextButton") or d:IsA("ImageButton")) and not isOurGui(d) then
local n = d.Name:lower()
local txt = ""
pcall(function() txt = d.Text:lower() end)
if n:find("submit") or txt:find("submit") or n:find("redeem") or txt:find("redeem")
or n:find("claim") or txt:find("confirm") or n:find("enter") then
submitBtn = d
break
end
end
end
if not submitBtn then
for _, d in ipairs(codesFrame:GetDescendants()) do
if (d:IsA("TextButton") or d:IsA("ImageButton")) and not isOurGui(d) then
local n = d.Name:lower()
if not n:find("close") and not n:find("x") and not n:find("toggle") then
submitBtn = d
break
end
end
end
end
if box then
if rememberPending then rememberPending(box, code, true) end
writeCodeToBox(box, code)
task.wait(math.max(0.01, tonumber(cfg.redeemDelay) or 0.05))
if submitBtn then
clickButton(submitBtn)
end
fireBoxFocusLost(box)
return true, "submitted via PlayerGui.Codes.Codes"
end
end
end
local function tryOpenPanel()
local btns = findCodeButtons(pg)
for _, btn in ipairs(btns) do
clickButton(btn)
task.wait(0.05)
end
return #btns > 0
end
tryOpenPanel()
task.wait(0.3)
local box = nil
local deadline = tick() + 3
while tick() < deadline do
local allBoxes = findAllTextBoxes(pg)
for _, d in ipairs(allBoxes) do
if isVisibleChain(d) then
local n = d.Name:lower()
local pn = (d.Parent and d.Parent.Name or ""):lower()
if n:find("code") or pn:find("code") or n:find("redeem") or pn:find("redeem")
or n:find("input") or pn:find("input") or n:find("textbox") or n:find("enter") then
box = d
break
end
end
end
if not box then
for _, d in ipairs(allBoxes) do
if isVisibleChain(d) then box = d; break end
end
end
if box then break end
task.wait(0.1)
end
if not box then return false, "no codebox visible" end
if rememberPending then rememberPending(box, code, true) end
writeCodeToBox(box, code)
task.wait(math.max(0.01, tonumber(cfg.redeemDelay) or 0.05))
local redeemBtn = nil
local searchNames = {"submit","redeem","claim","confirm","enter","send","apply","ok","use","go","check"}
local p = box.Parent
for _ = 1, 8 do
if not p then break end
for _, d in ipairs(p:GetDescendants()) do
if (d:IsA("TextButton") or d:IsA("ImageButton")) and not isOurGui(d) and d ~= box then
local n = d.Name:lower()
local txt = ""
pcall(function() txt = d.Text:lower() end)
for _, sn in ipairs(searchNames) do
if n:find(sn) or txt:find(sn) then
if isVisibleChain(d) then
redeemBtn = d
break
end
end
end
if redeemBtn then break end
end
end
if redeemBtn then break end
p = p.Parent
end
if redeemBtn then
clickButton(redeemBtn)
end
fireBoxFocusLost(box)
return true, "fallback methods used"
end
local DOVE_IMAGE = "rbxassetid://93797490951814"
local T = {
bg = Color3.fromRGB(6, 10, 24),
bg2 = Color3.fromRGB(13, 24, 56),
bgDeep = Color3.fromRGB(5, 9, 20),
panel = Color3.fromRGB(14, 26, 58),
row = Color3.fromRGB(21, 38, 80),
rowHover = Color3.fromRGB(31, 56, 112),
line = Color3.fromRGB(40, 70, 140),
accent = Color3.fromRGB(52, 132, 255),
accent2 = Color3.fromRGB(64, 214, 255),
deep = Color3.fromRGB(28, 78, 205),
text = Color3.fromRGB(236, 245, 255),
sub = Color3.fromRGB(122, 156, 214),
ok = Color3.fromRGB(72, 232, 168),
err = Color3.fromRGB(255, 96, 116),
warn = Color3.fromRGB(255, 208, 104),
off = Color3.fromRGB(40, 56, 100),
}
local LOG = {
dim = "rgb(122,156,214)",
white = "rgb(236,245,255)",
ok = "rgb(72,232,168)",
err = "rgb(255,96,116)",
warn = "rgb(255,208,104)",
acc = "rgb(64,214,255)",
}
local function colorOf(logColor, fallback)
local r, g, b = tostring(logColor or ""):match("rgb%((%d+),(%d+),(%d+)%)")
if r then return Color3.fromRGB(tonumber(r), tonumber(g), tonumber(b)) end
return fallback
end
local function new(class, props, parent)
local inst = Instance.new(class)
for key, value in pairs(props or {}) do inst[key] = value end
if parent then inst.Parent = parent end
return inst
end
local function tw(inst, props, time, style, direction)
local tween = TweenService:Create(inst,
TweenInfo.new(time or 0.18, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), props)
tween:Play()
return tween
end
local function loopTween(inst, props, time)
local tween = TweenService:Create(inst,
TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), props)
tween:Play()
return tween
end
local function spin(gradient, seconds)
TweenService:Create(gradient,
TweenInfo.new(seconds, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
end
local function corner(inst, radius)
return new("UICorner", { CornerRadius = UDim.new(0, radius) }, inst)
end
local function stroke(inst, color, thickness, transparency)
return new("UIStroke", {
Color = color, Thickness = thickness or 1, Transparency = transparency or 0,
ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
}, inst)
end
local function bindClick(button, callback)
local last = 0
local function fire()
if tick() - last < 0.16 then return end
last = tick()
callback()
end
button.Activated:Connect(fire)
button.MouseButton1Click:Connect(fire)
end
local function pressFx(button)
local scale = new("UIScale", { Scale = 1 }, button)
local function release() tw(scale, { Scale = 1 }, 0.18, Enum.EasingStyle.Back) end
button.MouseButton1Down:Connect(function() tw(scale, { Scale = 0.94 }, 0.07) end)
button.MouseButton1Up:Connect(release)
button.MouseLeave:Connect(release)
end
local function primaryButton(parent, text, size, position)
local b = new("TextButton", {
Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(1, 1, 1),
BorderSizePixel = 0, Size = size, Position = position or UDim2.new(),
}, parent)
corner(b, 8)
new("UIGradient", { Color = ColorSequence.new(T.accent2, T.deep), Rotation = 20 }, b)
local st = stroke(b, T.accent2, 1, 0.5)
new("TextLabel", {
Text = text, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.new(1, 1, 1),
BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2,
}, b)
b.MouseEnter:Connect(function() tw(st, { Transparency = 0, Thickness = 2 }, 0.12) end)
b.MouseLeave:Connect(function() tw(st, { Transparency = 0.5, Thickness = 1 }, 0.12) end)
pressFx(b)
return b
end
local function softButton(parent, text, size, position)
local b = new("TextButton", {
Text = text, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = T.text,
AutoButtonColor = false, BackgroundColor3 = T.row, BorderSizePixel = 0,
Size = size, Position = position or UDim2.new(),
}, parent)
corner(b, 8)
local st = stroke(b, T.accent, 1, 0.6)
b.MouseEnter:Connect(function() tw(b, { BackgroundColor3 = T.rowHover }, 0.12); tw(st, { Transparency = 0.1 }, 0.12) end)
b.MouseLeave:Connect(function() tw(b, { BackgroundColor3 = T.row }, 0.12); tw(st, { Transparency = 0.6 }, 0.12) end)
pressFx(b)
return b
end
local function styledBox(parent, placeholder, size, position)
local box = new("TextBox", {
Text = "", PlaceholderText = placeholder, PlaceholderColor3 = T.sub, TextColor3 = T.text,
Font = Enum.Font.GothamMedium, TextSize = 13, ClearTextOnFocus = false,
TextXAlignment = Enum.TextXAlignment.Left, BackgroundColor3 = T.bgDeep, BorderSizePixel = 0,
Size = size, Position = position or UDim2.new(),
}, parent)
corner(box, 8)
new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 8) }, box)
local st = stroke(box, T.accent, 1, 0.65)
box.Focused:Connect(function() tw(st, { Transparency = 0, Thickness = 2 }, 0.15) end)
box.FocusLost:Connect(function() tw(st, { Transparency = 0.65, Thickness = 1 }, 0.15) end)
return box
end
local function buildUI()
pcall(function()
for _, name in ipairs({ UI_NAME, "CursedHub_CodeRedeemer" }) do
local old = playerGui:FindFirstChild(name)
if old then old:Destroy() end
local oldCore = CoreGui and CoreGui:FindFirstChild(name)
if oldCore then oldCore:Destroy() end
end
end)
GUI = new("ScreenGui", {
Name = UI_NAME, ResetOnSpawn = false, IgnoreGuiInset = true,
DisplayOrder = 9999999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)
local Master = new("Frame", {
Name = "Master", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
}, GUI)
local function screenSize()
local s = Master.AbsoluteSize
if s.X < 50 or s.Y < 50 then
local cam = workspace.CurrentCamera
s = cam and cam.ViewportSize or Vector2.new(800, 400)
end
return s
end
local function fitSize()
local s = screenSize()
return math.clamp(s.X - 24, 260, 340), math.clamp(s.Y - 24, 240, 460)
end
local winW, winH = fitSize()
local screen = screenSize()
local winPos = Vector2.new(screen.X / 2, screen.Y / 2)
local miniPos = Vector2.new(60, 90)
local minimized = false
local function clampWin(p)
local s = screenSize()
local xLo = 80 - winW / 2
local xHi = math.max(xLo, s.X - 80 + winW / 2)
local yLo = winH / 2
local yHi = math.max(yLo, s.Y - 40 + winH / 2)
return Vector2.new(math.clamp(p.X, xLo, xHi), math.clamp(p.Y, yLo, yHi))
end
local function clampMini(p)
local s = screenSize()
return Vector2.new(math.clamp(p.X, 30, math.max(30, s.X - 30)), math.clamp(p.Y, 30, math.max(30, s.Y - 30)))
end
local function makeDraggable(handle, getPos, setPos, onTap)
handle.InputBegan:Connect(function(input)
if input.UserInputType ~= Enum.UserInputType.MouseButton1
and input.UserInputType ~= Enum.UserInputType.Touch then return end
local startInput = input.Position
local startPos = getPos()
local moved = false
local moveConn = UserInputService.InputChanged:Connect(function(changed)
if changed.UserInputType == Enum.UserInputType.MouseMovement
or changed.UserInputType == Enum.UserInputType.Touch then
local d = changed.Position - startInput
if d.Magnitude > 5 then moved = true end
if moved then setPos(Vector2.new(startPos.X + d.X, startPos.Y + d.Y)) end
end
end)
local endConn
endConn = input.Changed:Connect(function()
if input.UserInputState == Enum.UserInputState.End then
moveConn:Disconnect()
endConn:Disconnect()
if not moved and onTap then onTap() end
end
end)
end)
end
local Holder = new("Frame", {
Name = "Holder", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, BorderSizePixel = 0,
Size = UDim2.fromOffset(winW, winH), Position = UDim2.fromOffset(winPos.X, winPos.Y),
}, Master)
local HolderScale = new("UIScale", { Scale = 0.01 }, Holder)
for i = 1, 4 do
local base = 0.82 + i * 0.035
local g = new("Frame", {
Name = "Glow" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
Size = UDim2.new(1, i * 7, 1, i * 7), BackgroundColor3 = (i > 2) and T.accent or T.accent2,
BackgroundTransparency = base, BorderSizePixel = 0, ZIndex = 1,
}, Holder)
corner(g, 14 + i * 5)
loopTween(g, { BackgroundTransparency = math.min(0.99, base + 0.07) }, 1.6 + i * 0.35)
end
local Main = new("Frame", {
Name = "Main", Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.bg, BorderSizePixel = 0,
ClipsDescendants = true, Active = true, ZIndex = 2,
}, Holder)
corner(Main, 14)
new("UIGradient", { Color = ColorSequence.new(T.bg2, T.bg), Rotation = 90 }, Main)
local MainStroke = stroke(Main, Color3.new(1, 1, 1), 1.6, 0)
local strokeGrad = new("UIGradient", {
Color = ColorSequence.new({
ColorSequenceKeypoint.new(0, T.deep),
ColorSequenceKeypoint.new(0.5, T.accent2),
ColorSequenceKeypoint.new(1, T.deep),
}),
}, MainStroke)
spin(strokeGrad, 5)
local function orb(size, color, transparency, pos, dx, dy, seconds)
local o = new("Frame", {
Size = UDim2.fromOffset(size, size), Position = pos, BackgroundColor3 = color,
BackgroundTransparency = transparency, BorderSizePixel = 0,
}, Main)
corner(o, size / 2)
loopTween(o, { Position = UDim2.new(pos.X.Scale, pos.X.Offset + dx, pos.Y.Scale, pos.Y.Offset + dy) }, seconds)
end
orb(190, T.accent, 0.9, UDim2.fromOffset(-60, 40), 50, 30, 6)
orb(160, T.accent2, 0.93, UDim2.new(1, -110, 1, -140), -40, -30, 7)
local Header = new("Frame", {
Name = "Header", Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, Active = true,
}, Main)
local divider = new("Frame", {
Size = UDim2.new(1, -24, 0, 1), Position = UDim2.new(0, 12, 1, -1),
BackgroundColor3 = T.accent2, BorderSizePixel = 0,
}, Header)
new("UIGradient", {
Transparency = NumberSequence.new({
NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.1), NumberSequenceKeypoint.new(1, 1),
}),
}, divider)
local doveGlow = new("Frame", {
AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(30, 25), Size = UDim2.fromOffset(38, 38),
BackgroundColor3 = T.accent2, BackgroundTransparency = 0.8, BorderSizePixel = 0,
}, Header)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, doveGlow)
loopTween(doveGlow, { BackgroundTransparency = 0.93, Size = UDim2.fromOffset(46, 46) }, 1.4)
local dove = new("ImageLabel", {
Name = "Dove", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(30, 26),
Size = UDim2.fromOffset(30, 30), BackgroundTransparency = 1, Image = DOVE_IMAGE,
ScaleType = Enum.ScaleType.Fit,
}, Header)
loopTween(dove, { Position = UDim2.fromOffset(30, 22) }, 1.3)
local Title = new("TextLabel", {
Text = "GUB CODE SNIPER", Font = Enum.Font.GothamBlack, TextSize = 15, TextColor3 = Color3.new(1, 1, 1),
BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
Position = UDim2.fromOffset(58, 7), Size = UDim2.new(1, -140, 0, 20),
}, Header)
local titleGrad = new("UIGradient", {
Color = ColorSequence.new({
ColorSequenceKeypoint.new(0, T.accent2),
ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
ColorSequenceKeypoint.new(1, T.accent),
}),
Offset = Vector2.new(-0.6, 0),
}, Title)
loopTween(titleGrad, { Offset = Vector2.new(0.6, 0) }, 2.2)
UI.LiveDot = new("Frame", {
Position = UDim2.fromOffset(58, 30), Size = UDim2.fromOffset(7, 7),
BackgroundColor3 = T.ok, BorderSizePixel = 0,
}, Header)
corner(UI.LiveDot, 4)
loopTween(UI.LiveDot, { BackgroundTransparency = 0.65 }, 0.8)
UI.SubTitle = new("TextLabel", {
Text = "SNIPE ENGINE  •  LISTENING", Font = Enum.Font.GothamMedium, TextSize = 10, TextColor3 = T.sub,
BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
Position = UDim2.fromOffset(71, 26), Size = UDim2.new(1, -150, 0, 14),
}, Header)
local function headerButton(xOffset)
local b = new("TextButton", {
Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(28, 28),
Position = UDim2.new(1, xOffset, 0, 11), BackgroundColor3 = T.row, BorderSizePixel = 0,
}, Header)
corner(b, 8)
local st = stroke(b, T.accent, 1, 0.55)
b.MouseEnter:Connect(function() tw(b, { BackgroundColor3 = T.rowHover }, 0.12); tw(st, { Transparency = 0.05 }, 0.12) end)
b.MouseLeave:Connect(function() tw(b, { BackgroundColor3 = T.row }, 0.12); tw(st, { Transparency = 0.55 }, 0.12) end)
pressFx(b)
return b
end
local MinBtn = headerButton(-72)
local minBar = new("Frame", {
AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
Size = UDim2.fromOffset(12, 2), BackgroundColor3 = T.text, BorderSizePixel = 0,
}, MinBtn)
corner(minBar, 1)
local CloseBtn = headerButton(-38)
new("TextLabel", {
Text = "×", Font = Enum.Font.GothamBold, TextSize = 20, TextColor3 = T.err,
BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
}, CloseBtn)
local Body = new("ScrollingFrame", {
Name = "Body", BackgroundTransparency = 1, BorderSizePixel = 0,
Position = UDim2.fromOffset(8, 56), Size = UDim2.new(1, -16, 1, -64),
CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
ScrollBarThickness = 3, ScrollBarImageColor3 = T.accent,
ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Never,
}, Main)
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, Body)
new("UIPadding", { PaddingBottom = UDim.new(0, 6), PaddingRight = UDim.new(0, 5) }, Body)
local function card(order, title)
local c = new("Frame", {
BackgroundColor3 = T.panel, BackgroundTransparency = 0.25, BorderSizePixel = 0,
Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order,
}, Body)
corner(c, 10)
stroke(c, T.accent, 1, 0.75)
new("UIPadding", {
PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9),
PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10),
}, c)
new("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, c)
if title then
new("TextLabel", {
Text = title, Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = T.accent2,
BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
Size = UDim2.new(1, 0, 0, 12), LayoutOrder = 0,
}, c)
end
return c
end
local statusCard = card(1, "STATUS")
UI.StatusText = new("TextLabel", {
Text = "ready", Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = T.text,
BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 1,
}, statusCard)
local modulesCard = card(2, "MODULES")
local function makeToggle(order, label, key, onChange)
local row = new("TextButton", {
Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
Size = UDim2.new(1, 0, 0, 30), LayoutOrder = order,
}, modulesCard)
new("TextLabel", {
Text = label, Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = T.text,
BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
Size = UDim2.new(1, -52, 1, 0),
}, row)
local track = new("Frame", {
Size = UDim2.fromOffset(42, 22), Position = UDim2.new(1, -42, 0.5, -11),
BackgroundColor3 = T.off, BorderSizePixel = 0,
}, row)
corner(track, 11)
local trackStroke = stroke(track, T.accent2, 1, 1)
local knob = new("Frame", {
Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(3, 3),
BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
}, track)
corner(knob, 8)
local function apply()
local on = cfg[key]
tw(track, { BackgroundColor3 = on and T.accent or T.off }, 0.18)
tw(trackStroke, { Transparency = on and 0.1 or 1 }, 0.18)
tw(knob, { Position = on and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3) }, 0.22, Enum.EasingStyle.Back)
end
bindClick(row, function()
cfg[key] = not cfg[key]
apply()
saveConfig()
if onChange then onChange(cfg[key]) end
end)
apply()
end
local tuningCard = card(3, "TUNING")
local function settingRow(order, label)
local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 52), LayoutOrder = order }, tuningCard)
new("TextLabel", {
Text = label, Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = T.sub,
BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 14),
}, f)
return f
end
local piecesFrame = settingRow(1, "Pieces before submit")
local pieceRow = new("Frame", {
BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 30),
}, piecesFrame)
new("UIListLayout", {
FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder,
}, pieceRow)
local pieceButtons = {}
local function refreshPieces()
for n, item in pairs(pieceButtons) do
local on = (n == cfg.submitAfter)
tw(item.btn, { BackgroundColor3 = on and T.accent or T.row }, 0.15)
tw(item.stroke, { Transparency = on and 0.05 or 1 }, 0.15)
end
end
for n = 1, 5 do
local b = new("TextButton", {
Text = tostring(n), Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = T.text,
AutoButtonColor = false, BackgroundColor3 = T.row, BorderSizePixel = 0,
Size = UDim2.new(0.2, -4, 1, 0), LayoutOrder = n,
}, pieceRow)
corner(b, 8)
pieceButtons[n] = { btn = b, stroke = stroke(b, T.accent2, 1.5, 1) }
pressFx(b)
bindClick(b, function()
cfg.submitAfter = n
clearCapture()
refreshPieces()
saveConfig()
end)
end
refreshPieces()
local delayFrame = settingRow(2, "Redeem delay")
local stepRow = new("Frame", {
BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 30),
}, delayFrame)
local DELAYS = { 0.01, 0.02, 0.03, 0.05, 0.08, 0.1, 0.15, 0.25, 0.5, 1, 2, 3 }
local function delayIndex()
local best, bestDiff = 1, math.huge
for i, v in ipairs(DELAYS) do
local d = math.abs(v - cfg.redeemDelay)
if d < bestDiff then best, bestDiff = i, d end
end
return best
end
local minus = softButton(stepRow, "-", UDim2.fromOffset(40, 30))
local plus = softButton(stepRow, "+", UDim2.fromOffset(40, 30), UDim2.new(1, -40, 0, 0))
local delayLabel = new("TextLabel", {
Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = T.accent2, BackgroundTransparency = 1,
Position = UDim2.fromOffset(44, 0), Size = UDim2.new(1, -88, 1, 0),
}, stepRow)
local function refreshDelay() delayLabel.Text = string.format("%.2f s", cfg.redeemDelay) end
refreshDelay()
bindClick(minus, function()
cfg.redeemDelay = DELAYS[math.max(1, delayIndex() - 1)]
refreshDelay(); saveConfig()
end)
bindClick(plus, function()
cfg.redeemDelay = DELAYS[math.min(#DELAYS, delayIndex() + 1)]
refreshDelay(); saveConfig()
end)
local manualCard = card(4, "MANUAL REDEEM")
local manualRow = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 1 }, manualCard)
UI.CodeBox = styledBox(manualRow, "enter code...", UDim2.new(1, -84, 1, 0))
UI.CodeRedeemBtn = primaryButton(manualRow, "REDEEM", UDim2.fromOffset(76, 34), UDim2.new(1, -76, 0, 0))
local logCard = card(5, nil)
local logHead = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 1 }, logCard)
new("TextLabel", {
Text = "LOG", Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = T.accent2,
BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -60, 1, 0),
}, logHead)
UI.ClearBtn = softButton(logHead, "clear", UDim2.fromOffset(52, 22), UDim2.new(1, -52, 0, 0))
UI.ClearBtn.TextSize = 10
UI.Console = new("ScrollingFrame", {
BackgroundColor3 = T.bgDeep, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 130), LayoutOrder = 2,
CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
ScrollBarThickness = 3, ScrollBarImageColor3 = T.accent,
}, logCard)
corner(UI.Console, 8)
new("UIPadding", {
PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6),
PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
}, UI.Console)
local ConsoleText = new("TextLabel", {
Text = '<font color="' .. LOG.acc .. '">gub code sniper ready</font>', RichText = true,
Font = Enum.Font.Code, TextSize = 11, TextColor3 = T.sub, TextWrapped = true,
TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
}, UI.Console)
local logLines = {}
local MAX_LOG = 160
local function scrollToBottom()
task.defer(function()
task.wait()
if not UI.Console or not UI.Console.Parent then return end
UI.Console.CanvasPosition = Vector2.new(0, math.max(0, UI.Console.AbsoluteCanvasSize.Y - UI.Console.AbsoluteSize.Y))
end)
end
logRich = function(line)
logLines[#logLines + 1] = line
if #logLines > MAX_LOG then table.remove(logLines, 1) end
ConsoleText.Text = table.concat(logLines, "\n")
scrollToBottom()
end
clearLog = function()
logLines = {}
ConsoleText.Text = '<font color="' .. LOG.dim .. '">cleared</font>'
UI.Console.CanvasPosition = Vector2.new(0, 0)
end
setStatus = function(msg, color)
logRich('<font color="' .. (color or LOG.dim) .. '">' .. tostring(msg) .. "</font>")
if UI.StatusText then
UI.StatusText.Text = tostring(msg)
UI.StatusText.TextColor3 = colorOf(color, T.text)
UI.StatusText.TextTransparency = 0.65
tw(UI.StatusText, { TextTransparency = 0 }, 0.35)
end
end
applyPowerVisual = function()
local on = cfg.sniper
tw(UI.LiveDot, { BackgroundColor3 = on and T.ok or T.off }, 0.2)
UI.SubTitle.Text = on and "SNIPE ENGINE  •  LISTENING" or "SNIPE ENGINE  •  PAUSED"
end
bindClick(UI.ClearBtn, function()
clearLog()
end)
makeToggle(1, "Code sniper", "sniper", function(on)
applyPowerVisual()
setStatus(on and "sniper enabled" or "sniper paused", on and LOG.ok or LOG.warn)
end)
makeToggle(2, "Auto submit", "autoSubmit")
makeToggle(3, "Retype invalid code", "retypeInvalid")
local Mini = new("Frame", {
Name = "Mini", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(56, 56),
Position = UDim2.fromOffset(miniPos.X, miniPos.Y), BackgroundTransparency = 1,
BorderSizePixel = 0, Visible = false,
}, Master)
local MiniScale = new("UIScale", { Scale = 0.01 }, Mini)
for i = 1, 3 do
local base = 0.8 + i * 0.05
local g = new("Frame", {
AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
Size = UDim2.new(1, i * 8, 1, i * 8), BackgroundColor3 = T.accent2,
BackgroundTransparency = base, BorderSizePixel = 0, ZIndex = 1,
}, Mini)
corner(g, 28 + i * 4)
loopTween(g, { BackgroundTransparency = math.min(0.99, base + 0.08) }, 1.2 + i * 0.3)
end
local MiniBody = new("Frame", {
Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.bg2, BorderSizePixel = 0, ZIndex = 2, ClipsDescendants = true,
}, Mini)
corner(MiniBody, 28)
local miniStroke = stroke(MiniBody, Color3.new(1, 1, 1), 2, 0)
local miniGrad = new("UIGradient", {
Color = ColorSequence.new({
ColorSequenceKeypoint.new(0, T.deep),
ColorSequenceKeypoint.new(0.5, T.accent2),
ColorSequenceKeypoint.new(1, T.deep),
}),
}, miniStroke)
spin(miniGrad, 4)
local miniDove = new("ImageLabel", {
AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(38, 38),
BackgroundTransparency = 1, Image = DOVE_IMAGE, ScaleType = Enum.ScaleType.Fit, ZIndex = 3,
}, MiniBody)
loopTween(miniDove, { Position = UDim2.fromScale(0.5, 0.44) }, 1.2)
local MiniHit = new("TextButton", {
Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5, AutoButtonColor = false,
}, MiniBody)
local function minimize()
if minimized then return end
minimized = true
miniPos = clampMini(Vector2.new(winPos.X - winW / 2 + 28, winPos.Y - winH / 2 + 28))
Mini.Position = UDim2.fromOffset(miniPos.X, miniPos.Y)
tw(HolderScale, { Scale = 0.01 }, 0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
task.delay(0.22, function()
if not minimized then return end
Holder.Visible = false
Mini.Visible = true
MiniScale.Scale = 0.01
tw(MiniScale, { Scale = 1 }, 0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end)
end
local function restore()
if not minimized then return end
minimized = false
winPos = clampWin(Vector2.new(miniPos.X + winW / 2 - 28, miniPos.Y + winH / 2 - 28))
Holder.Position = UDim2.fromOffset(winPos.X, winPos.Y)
tw(MiniScale, { Scale = 0.01 }, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
task.delay(0.18, function()
if minimized then return end
Mini.Visible = false
Holder.Visible = true
HolderScale.Scale = 0.01
tw(HolderScale, { Scale = 1 }, 0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end)
end
bindClick(MinBtn, minimize)
bindClick(CloseBtn, function()
tw(HolderScale, { Scale = 0.01 }, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
task.delay(0.2, function() if stopEverything then stopEverything() end end)
end)
makeDraggable(Header, function() return winPos end, function(p)
winPos = clampWin(p)
Holder.Position = UDim2.fromOffset(winPos.X, winPos.Y)
end)
makeDraggable(MiniHit, function() return miniPos end, function(p)
miniPos = clampMini(p)
Mini.Position = UDim2.fromOffset(miniPos.X, miniPos.Y)
end, restore)
Master:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
winW, winH = fitSize()
Holder.Size = UDim2.fromOffset(winW, winH)
winPos = clampWin(winPos)
Holder.Position = UDim2.fromOffset(winPos.X, winPos.Y)
miniPos = clampMini(miniPos)
Mini.Position = UDim2.fromOffset(miniPos.X, miniPos.Y)
end)
tw(HolderScale, { Scale = 1 }, 0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
applyPowerVisual()
end
buildUI()
clearCapture = function() _capturedParts = {} end
local function clearBoxWatchers()
if _boxTextConn then pcall(function() _boxTextConn:Disconnect() end) end
if _boxAncestryConn then pcall(function() _boxAncestryConn:Disconnect() end) end
_boxTextConn, _boxAncestryConn, _lastWatchedBox = nil, nil, nil
end
local function watchBox(box)
if not box or _lastWatchedBox == box then return end
clearBoxWatchers()
_lastWatchedBox = box
if box.Text ~= "" then _lastNonBlankText = box.Text end
_boxTextConn = box:GetPropertyChangedSignal("Text"):Connect(function()
if box.Text == "" then clearCapture() else _lastNonBlankText = box.Text end
end)
_boxAncestryConn = box.AncestryChanged:Connect(function(_, parent)
if not parent then clearCapture() clearBoxWatchers() end
end)
end
clearPending = function()
_pendingToken += 1
_pendingText, _pendingBox, _pendingUntil = nil, nil, 0
end
rememberPending = function(box, text, replaceExisting)
if not text or text == "" then return end
if not replaceExisting and _pendingText and os.clock() <= _pendingUntil then return end
_pendingToken += 1
local token = _pendingToken
_pendingText, _pendingBox = text, box
_pendingUntil = os.clock() + 8
task.delay(8, function()
if token == _pendingToken then clearPending() end
end)
end
local function restoreRejected(box, text)
if not cfg.retypeInvalid or not text or text == "" then return false end
RunService.Heartbeat:Wait()
local target = currentCodeBox() or box
if not target or not isVisibleChain(target) then return false end
local ok = pcall(function() target.Text = text end)
if ok then
_lastBox = target
watchBox(target)
end
return ok
end
handleFeedback = function(text, sourceObject)
if not _pendingText then return end
if os.clock() > _pendingUntil then clearPending() return end
if sourceObject and sourceObject:IsDescendantOf(GUI) then return end
local lower = tostring(text or ""):lower()
local rejected = lower:find("invalid code", 1, true)
or lower:find("code is invalid", 1, true)
or lower:find("expired", 1, true)
or lower:find("already redeemed", 1, true)
or lower:find("already used", 1, true)
or lower:find("doesn't exist", 1, true)
or lower:find("does not exist", 1, true)
or lower:find("not found", 1, true)
or lower:find("rejected", 1, true)
or lower:find("wrong code", 1, true)
or lower:find("code failed", 1, true)
local accepted = lower:find("code redeemed", 1, true)
or lower:find("redeemed successfully", 1, true)
or lower:find("successfully redeemed", 1, true)
or lower:find("code accepted", 1, true)
or lower:find("reward claimed", 1, true)
or lower:find("code claimed", 1, true)
or lower:find("success", 1, true)
or lower == "redeemed"
if not rejected and not accepted then return end
local previousText, previousBox = _pendingText, _pendingBox
if accepted and not rejected then
clearPending()
setStatus("VALID  •  " .. previousText, LOG.ok)
return
end
local restored = false
if cfg.retypeInvalid then
restored = restoreRejected(previousBox, previousText)
end
clearPending()
if restored then
setStatus("INVALID  •  " .. previousText .. "  (retyped)", LOG.warn)
else
setStatus("INVALID  •  " .. previousText, LOG.err)
end
end
appendToBox = function(text)
if not text or text == "" then return end
if _lastWatchedBox and not isVisibleChain(_lastWatchedBox) then
clearCapture()
clearBoxWatchers()
end
local box = currentCodeBox()
_capturedParts[#_capturedParts + 1] = text
local combined = table.concat(_capturedParts)
local count = #_capturedParts
if UI.CodeBox then
UI.CodeBox.Text = combined
end
if box then
_lastBox = box
watchBox(box)
local wasFocused = UserInputService:GetFocusedTextBox() == box
pcall(function() box.Text = combined end)
if wasFocused then
pcall(function()
local caret = #combined + 1
box.CursorPosition = caret
box.SelectionStart = caret
end)
end
end
logRich('<font color="' .. LOG.dim .. '">code ' .. count .. "/" .. cfg.submitAfter
.. ': </font><font color="' .. LOG.ok .. '">' .. combined .. "</font>")
if count >= cfg.submitAfter then
_capturedParts = {}
if cfg.autoSubmit then
rememberPending(box, combined, true)
local ok, message = typeAndSubmitCode(combined)
if ok then
setStatus("SUBMITTED  •  " .. combined .. "  (checking...)", LOG.white)
else
local restored = restoreRejected(box, combined)
clearPending()
if restored then
setStatus("FAILED  •  " .. combined .. "  (retyped)", LOG.warn)
else
setStatus("FAILED  •  " .. combined .. "  (" .. tostring(message) .. ")", LOG.err)
end
end
end
end
end
local function manualRedeemFromMenu()
local code = trim(UI.CodeBox.Text)
if code == "" then
setStatus("type a code first", LOG.warn)
return
end
local ok, message = typeAndSubmitCode(code)
if ok then
setStatus("SUBMITTED  •  " .. code .. "  (checking...)", LOG.white)
logRich('<font color="' .. LOG.dim .. '">manual redeem: </font><font color="' .. LOG.ok .. '">' .. code .. "</font>")
else
setStatus("FAILED  •  " .. code .. "  (" .. tostring(message) .. ")", LOG.err)
end
end
bindClick(UI.CodeRedeemBtn, manualRedeemFromMenu)
conns[#conns + 1] = UI.CodeBox.FocusLost:Connect(function(enterPressed)
if enterPressed then manualRedeemFromMenu() end
end)
local function tokenize(text)
local words = {}
for word in text:gmatch("[%w_]+") do words[#words + 1] = word end
return words
end
local function onAnnouncement(...)
local text = trim(stripRich(tostring((...) or "")))
if text == "" then return end
if text:find("%s") then return end
for _, word in ipairs(tokenize(text)) do
if word ~= "" and not _seen[word] then
_seen[word] = true
task.delay(1.25, function() _seen[word] = nil end)
appendToBox(word)
end
end
end
local function resolveNotifyRemote()
if _G.PhiNotifyRemote then return _G.PhiNotifyRemote end
local ok, controller = pcall(function()
if not ReplicatedStorage then return nil end
local controllers = ReplicatedStorage:FindFirstChild("Controllers")
local notification = controllers and controllers:FindFirstChild("NotificationController", true)
if notification then return require(notification) end
return nil
end)
if ok and type(controller) == "table" and type(controller.Start) == "function"
and typeof(getupvalues) == "function" then
local valuesOk, values = pcall(getupvalues, controller.Start)
if valuesOk and type(values) == "table" then
for _, value in pairs(values) do
if typeof(value) == "Instance"
and (value:IsA("RemoteEvent") or value:IsA("UnreliableRemoteEvent")) then
return value
end
end
end
end
local getinfo = debug and (debug.getinfo or debug.info)
local packages = ReplicatedStorage and ReplicatedStorage:FindFirstChild("Packages")
local net = packages and packages:FindFirstChild("Net")
if net and getinfo and getconns then
for _, d in ipairs(net:GetDescendants()) do
if d:IsA("RemoteEvent") then
local okConns, connections = pcall(getconns, d.OnClientEvent)
if okConns and type(connections) == "table" then
for _, connection in ipairs(connections) do
local fnOk, fn = pcall(function() return connection.Function end)
if fnOk and type(fn) == "function" then
local infoOk, info = pcall(getinfo, fn)
if infoOk and info
and tostring(info.short_src or info.source or ""):find("NotificationController", 1, true) then
return d
end
end
end
end
end
end
end
return nil
end
local listenConn
task.spawn(function()
local remote = resolveNotifyRemote()
if remote and (remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent")) then
listenConn = remote.OnClientEvent:Connect(function(...)
if not cfg.sniper then return end
pcall(onAnnouncement, ...)
end)
logRich('<font color="' .. LOG.dim .. '">listener attached: ' .. remote.Name .. "</font>")
else
UI.LiveDot.BackgroundColor3 = T.err
logRich('<font color="' .. LOG.err .. '">no notify remote, use the box below</font>')
end
end)
local function watchFeedbackObject(obj)
if not (obj:IsA("TextLabel") or obj:IsA("TextButton")) then return end
if isOurGui(obj) then return end
handleFeedback(obj.Text or "", obj)
obj:GetPropertyChangedSignal("Text"):Connect(function()
handleFeedback(obj.Text or "", obj)
end)
end
for _, obj in ipairs(playerGui:GetDescendants()) do pcall(watchFeedbackObject, obj) end
conns[#conns + 1] = playerGui.DescendantAdded:Connect(function(obj)
task.wait(0.04)
pcall(watchFeedbackObject, obj)
end)
conns[#conns + 1] = UserInputService.TextBoxFocused:Connect(function(box)
if box:IsDescendantOf(GUI) then return end
if box ~= currentCodeBox() then return end
_focused, _lastBox = box, box
watchBox(box)
end)
conns[#conns + 1] = UserInputService.TextBoxFocusReleased:Connect(function(box)
if box:IsDescendantOf(GUI) then return end
local codeBox = currentCodeBox()
if box ~= codeBox and box ~= _lastBox then return end
if cfg.retypeInvalid then
local submitted = box.Text ~= "" and box.Text or _lastNonBlankText
rememberPending(box, submitted, false)
end
if _focused == box then _focused = nil end
end)
local stopped = false
stopEverything = function()
if stopped then return end
stopped = true
if listenConn then
pcall(function() listenConn:Disconnect() end)
listenConn = nil
end
for _, connection in ipairs(conns) do
pcall(function() connection:Disconnect() end)
end
clearBoxWatchers()
if GUI then pcall(function() GUI:Destroy() end) end
end
env.GubSniperStop = stopEverything
setStatus("gub code sniper loaded", LOG.acc)
print("[GUB CODE SNIPER] loaded")
