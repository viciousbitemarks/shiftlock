local ref = cloneref or function(x) return x end
local S = function(n) return ref(game:GetService(n)) end

local Plrs, Tw, UIS, RS, Wk, CG, Http =
	S("Players"), S("TweenService"), S("UserInputService"), S("RunService"), S("Workspace"), S("CoreGui"), S("HttpService")

local plr = Plrs.LocalPlayer
local DATA_KEY = "ShiftLockBtnPos_" .. plr.UserId

local function parentUI(g)
	if gethui then
		g.Parent = gethui(); return g
	elseif CG and CG:FindFirstChild("RobloxGui") then
		g.Parent = CG:FindFirstChild("RobloxGui"); return g
	elseif CG then
		g.Parent = CG; return g
	elseif plr and plr:FindFirstChildWhichIsA("PlayerGui") then
		g.Parent = plr:FindFirstChildWhichIsA("PlayerGui"); g.ResetOnSpawn = false; return g
	end
	return g
end

local function getParts()
	local c = plr.Character or plr.CharacterAdded:Wait()
	local hum = c:FindFirstChildOfClass("Humanoid") or c:WaitForChild("Humanoid")
	local hrp = c:FindFirstChild("HumanoidRootPart") or c:WaitForChild("HumanoidRootPart")
	return c, hum, hrp
end

local function lockMouse(v)
	if UIS.MouseEnabled then
		UIS.MouseBehavior = v and Enum.MouseBehavior.LockCenter or Enum.MouseBehavior.Default
	end
end

local rotCon, oldAR
local function faceCam(h, hrp, v)
	if rotCon then rotCon:Disconnect() rotCon = nil end
	if v then
		oldAR = h.AutoRotate
		h.AutoRotate = false
		rotCon = RS.RenderStepped:Connect(function()
			local cam = Wk.CurrentCamera
			if not (hrp and cam) then return end
			local lv = cam.CFrame.LookVector
			local flat = Vector3.new(lv.X, 0, lv.Z)
			if flat.Magnitude > 1e-4 then
				hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flat.Unit, Vector3.yAxis)
			end
		end)
	else
		if oldAR ~= nil then h.AutoRotate = oldAR end
	end
end

local function reapply(v)
	task.defer(function()
		local _, h, r = getParts()
		lockMouse(v)
		faceCam(h, r, v)
	end)
end

local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
gui.DisplayOrder = 10000
parentUI(gui)

local btn = Instance.new("ImageButton")
btn.Size = UDim2.fromOffset(62, 62)
btn.BackgroundTransparency = 1
btn.Image = "rbxasset://textures/ui/mouseLock_off.png"
btn.ImageColor3 = Color3.new(1, 1, 1)
btn.Parent = gui

-- Load saved position
local savedPos = nil
pcall(function()
	local data = plr:GetJoinData().TeleportData or game:GetService("ReplicatedStorage"):FindFirstChild("PlayerData") and game:GetService("ReplicatedStorage").PlayerData:FindFirstChild(plr.Name)
	if not data then
		local success, result = pcall(function()
			return Http:GetAsync("https://httpbin.org/uuid")
		end)
		if success then
			savedPos = nil
		else
			local raw = plr:GetAttribute(DATA_KEY)
			if raw then
				savedPos = Http:JSONDecode(raw)
			end
		end
	else
		savedPos = data[DATA_KEY]
	end
end)

if typeof(savedPos) == "UDim2" then
	btn.Position = savedPos
else
	btn.Position = UDim2.new(1, -80, 1, -120)
end

local on = false
local icOn = "rbxasset://textures/ui/mouseLock_on.png"
local icOff = "rbxasset://textures/ui/mouseLock_off.png"

local function apply(v)
	local _, h, r = getParts()
	on = v
	lockMouse(v)
	faceCam(h, r, v)
	btn.Image = v and icOn or icOff
	btn.ImageColor3 = v and Color3.fromRGB(0, 162, 255) or Color3.new(1, 1, 1)
end

btn.Activated:Connect(function()
	apply(not on)
end)

plr.CharacterAdded:Connect(function()
	reapply(on)
end)

Wk:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	reapply(on)
end)

-- One-way drag: hold for 5 seconds to lock position permanently and save
local drag = false
local dStart, pStart
local holdStartTime = nil
local locked = false

local function clampPos(pos)
	local scr = gui.AbsoluteSize
	local half = btn.AbsoluteSize / 2
	local x = math.clamp(pos.X.Offset, half.X + 8, scr.X - half.X - 8)
	local y = math.clamp(pos.Y.Offset, half.Y + 8, scr.Y - half.Y - 8)
	return UDim2.new(0, x, 0, y)
end

local function savePosition()
	pcall(function()
		plr:SetAttribute(DATA_KEY, Http:JSONEncode({X = {Scale = btn.Position.X.Scale, Offset = btn.Position.X.Offset}, Y = {Scale = btn.Position.Y.Scale, Offset = btn.Position.Y.Offset}}))
	end)
end

btn.InputBegan:Connect(function(i)
	if locked then return end
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		drag = true
		dStart = i.Position
		pStart = btn.Position
		holdStartTime = tick()
		i.Changed:Connect(function()
			if i.UserInputState == Enum.UserInputState.End then
				drag = false
				holdStartTime = nil
			end
		end)
	end
end)

btn.InputChanged:Connect(function(i)
	if locked or not drag then return end
	if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
		local delta = i.Position - dStart
		local newPos = UDim2.new(pStart.X.Scale, pStart.X.Offset + delta.X, pStart.Y.Scale, pStart.Y.Offset + delta.Y)
		btn.Position = clampPos(newPos)
		
		-- Check for 5-second hold
		if holdStartTime and tick() - holdStartTime >= 5 then
			locked = true
			drag = false
			holdStartTime = nil
			savePosition()
		end
	end
end)

btn.InputEnded:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		drag = false
		holdStartTime = nil
	end
end)

-- Save on position change (in case of manual move before lock)
btn:GetPropertyChangedSignal("Position"):Connect(function()
	if not locked then
		task.delay(1, savePosition) -- debounce
	end
end)
