-- Steal a Blobby: player UI (cash, shop, rebirth, notifications) and prompt filtering.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

---------------------------------------------------------------------
-- Show only the prompts that make sense for me
---------------------------------------------------------------------
local function filterPrompt(prompt)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local function apply()
		local role = prompt:GetAttribute("Role")
		local owner = prompt:GetAttribute("OwnerUserId")
		if role == "Steal" then
			prompt.Enabled = owner ~= player.UserId
		elseif role == "Sell" or role == "Lock" then
			prompt.Enabled = owner == player.UserId
		end
	end
	apply()
	prompt:GetAttributeChangedSignal("OwnerUserId"):Connect(apply)
end
for _, d in workspace:GetDescendants() do
	filterPrompt(d)
end
workspace.DescendantAdded:Connect(filterPrompt)

---------------------------------------------------------------------
-- UI helpers
---------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "BlobbyUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = parent
end

local function stroke(parent, thickness, color)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2
	s.Color = color or Color3.new(0, 0, 0)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function text(parent, props)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	for k, v in props do
		t[k] = v
	end
	local s = Instance.new("UIStroke")
	s.Thickness = 2
	s.Parent = t
	t.Parent = parent
	return t
end

local function gradient(parent, top, bottom, rotation)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = rotation or 90
	g.Parent = parent
	return g
end

local function button(parent, label, color, props)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = color
	b.Font = Enum.Font.FredokaOne
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = label
	for k, v in props or {} do
		b[k] = v
	end
	corner(b, 12)
	stroke(b, 3, color:Lerp(Color3.new(0, 0, 0), 0.55))
	gradient(b, Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))
	-- Squishy press animation
	local scale = Instance.new("UIScale")
	scale.Parent = b
	b.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.08), { Scale = 0.92 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.2), { Scale = 1 }):Play()
	end)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = b
	b.Parent = parent
	return b
end

local function panel(title, color)
	local frame = Instance.new("Frame")
	frame.Visible = false
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(0.42, 0.62)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(frame, 20)
	stroke(frame, 4, color)
	gradient(frame, Color3.fromRGB(70, 45, 110), Color3.fromRGB(30, 25, 55))
	local ratio = Instance.new("UISizeConstraint")
	ratio.MinSize = Vector2.new(300, 300)
	ratio.MaxSize = Vector2.new(560, 520)
	ratio.Parent = frame
	text(frame, {
		Text = title,
		Size = UDim2.new(1, -60, 0, 44),
		Position = UDim2.fromOffset(16, 8),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = color,
	})
	local close = button(frame, "X", Color3.fromRGB(220, 60, 60), {
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.new(1, -50, 0, 8),
	})
	close.MouseButton1Click:Connect(function()
		frame.Visible = false
	end)
	frame.Parent = gui
	return frame
end

---------------------------------------------------------------------
-- Top bar: cash and income
---------------------------------------------------------------------
local top = Instance.new("Frame")
top.AnchorPoint = Vector2.new(0.5, 0)
top.Position = UDim2.new(0.5, 0, 0, 6)
top.Size = UDim2.fromOffset(320, 100)
top.BackgroundColor3 = Color3.new(1, 1, 1)
top.BackgroundTransparency = 0.1
corner(top, 18)
gradient(top, Color3.fromRGB(70, 45, 110), Color3.fromRGB(30, 25, 55))
stroke(top, 3, Color3.fromRGB(110, 255, 120))
top.Parent = gui

local cashLabel = text(top, {
	Size = UDim2.new(1, -16, 0, 44),
	Position = UDim2.fromOffset(8, 4),
	TextColor3 = Color3.fromRGB(120, 255, 130),
	Text = "$0",
})
local incomeLabel = text(top, {
	Size = UDim2.new(1, -16, 0, 24),
	Position = UDim2.fromOffset(8, 48),
	Text = "+$0/s",
})

local infoLabel = text(top, {
	Font = Enum.Font.FredokaOne,
	Size = UDim2.new(1, -16, 0, 20),
	Position = UDim2.fromOffset(8, 74),
	TextColor3 = Color3.fromRGB(200, 220, 255),
	Text = "",
})

local luckyLabel = text(gui, {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 112),
	Size = UDim2.fromOffset(520, 34),
	TextColor3 = Color3.fromRGB(255, 120, 255),
	Visible = false,
})

local carryLabel = text(gui, {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -120),
	Size = UDim2.fromOffset(520, 44),
	TextColor3 = Color3.fromRGB(255, 220, 60),
	Visible = false,
})

local function refreshTop()
	cashLabel.Text = Format.Cash(player:GetAttribute("Cash") or 0)
	local income = player:GetAttribute("Income") or 0
	local mult = player:GetAttribute("Multiplier") or 1
	incomeLabel.Text = "+" .. Format.Cash(income) .. "/s   (x" .. string.format("%.1f", mult) .. ")"
	local friends = player:GetAttribute("Friends") or 0
	infoLabel.Text = "Index " .. (player:GetAttribute("IndexCount") or 0) .. "/" .. (player:GetAttribute("IndexTotal") or 0)
		.. (friends > 0 and ("   Friends +" .. friends * 25 .. "%") or "   Invite friends: +25% each")
	local carrying = player:GetAttribute("Carrying")
	carryLabel.Visible = carrying ~= nil
	if carrying then
		carryLabel.Text = "Carrying " .. carrying .. "! Run to your base!"
	end
end
for _, attr in { "Cash", "Income", "Multiplier", "Carrying", "Friends", "IndexCount", "IndexTotal" } do
	player:GetAttributeChangedSignal(attr):Connect(refreshTop)
end
refreshTop()

---------------------------------------------------------------------
-- Side buttons
---------------------------------------------------------------------
local side = Instance.new("Frame")
side.BackgroundTransparency = 1
side.AnchorPoint = Vector2.new(0, 0.5)
side.Position = UDim2.new(0, 10, 0.5, 0)
side.Size = UDim2.fromOffset(130, 210)
side.Parent = gui
local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding = UDim.new(0, 10)
sideLayout.Parent = side

local shopButton = button(side, "SHOP", Color3.fromRGB(255, 170, 30), { Size = UDim2.fromOffset(130, 60) })
local rebirthButton = button(side, "REBIRTH", Color3.fromRGB(150, 80, 255), { Size = UDim2.fromOffset(130, 60) })
local trapButton = button(side, "GOO TRAP", Color3.fromRGB(70, 200, 70), { Size = UDim2.fromOffset(130, 60) })
trapButton.LayoutOrder = 3
local function refreshTrap()
	local cost = Config.TrapCost(player:GetAttribute("Rebirths") or 0)
	trapButton.Text = "GOO TRAP\n" .. Format.Cash(cost)
end
player:GetAttributeChangedSignal("Rebirths"):Connect(refreshTrap)
refreshTrap()
trapButton.MouseButton1Click:Connect(function()
	Remotes.PlaceTrap:FireServer()
end)

-- Green goo splat when you grab a Goo Trap
local goo = Instance.new("Frame")
goo.Size = UDim2.fromScale(1, 1)
goo.BackgroundColor3 = Color3.fromRGB(80, 230, 80)
goo.BackgroundTransparency = 1
goo.ZIndex = 50
goo.Parent = gui
local gooText = text(goo, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.4),
	Size = UDim2.fromOffset(600, 90),
	Text = "GOO'D!",
	TextColor3 = Color3.fromRGB(230, 255, 230),
	TextTransparency = 1,
	ZIndex = 51,
})
local gooStroke = gooText:FindFirstChildOfClass("UIStroke")
gooStroke.Transparency = 1
player:GetAttributeChangedSignal("GooedAt"):Connect(function()
	gooStroke.Transparency = 0
	TweenService:Create(gooStroke, TweenInfo.new(2.5), { Transparency = 1 }):Play()
	goo.BackgroundTransparency = 0.25
	gooText.TextTransparency = 0
	TweenService:Create(goo, TweenInfo.new(2.5), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(gooText, TweenInfo.new(2.5), { TextTransparency = 1 }):Play()
end)

---------------------------------------------------------------------
-- Shop
---------------------------------------------------------------------
local shop = panel("SHOP", Color3.fromRGB(255, 170, 30))
local list = Instance.new("ScrollingFrame")
list.BackgroundTransparency = 1
list.Position = UDim2.fromOffset(12, 60)
list.Size = UDim2.new(1, -24, 1, -72)
list.ScrollBarThickness = 8
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = shop
local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 8)
listLayout.Parent = list

local function addShopItem(item, order)
	local id = item.Kind == "Pass" and Config.GamePasses[item.Key] or Config.Products[item.Key]
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -10, 0, 70)
	row.BackgroundColor3 = Color3.fromRGB(55, 55, 75)
	corner(row, 10)
	row.Parent = list
	text(row, {
		Text = item.Title,
		Size = UDim2.new(0.62, 0, 0, 32),
		Position = UDim2.fromOffset(10, 4),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	text(row, {
		Text = item.Desc,
		Font = Enum.Font.FredokaOne,
		Size = UDim2.new(0.62, 0, 0, 24),
		Position = UDim2.fromOffset(10, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(210, 210, 230),
	})
	local buy = button(row, id == 0 and "Soon" or "...", Color3.fromRGB(60, 200, 90), {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.new(0.32, 0, 0, 50),
	})
	if id == 0 then
		buy.BackgroundColor3 = Color3.fromRGB(110, 110, 120)
		return
	end
	task.spawn(function()
		local infoType = item.Kind == "Pass" and Enum.InfoType.GamePass or Enum.InfoType.Product
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfo(id, infoType)
		end)
		if ok and info and info.PriceInRobux then
			buy.Text = "R$ " .. info.PriceInRobux
		else
			buy.Text = "Buy"
		end
	end)
	buy.MouseButton1Click:Connect(function()
		if item.Kind == "Pass" then
			MarketplaceService:PromptGamePassPurchase(player, id)
		else
			MarketplaceService:PromptProductPurchase(player, id)
		end
	end)
end
for i, item in Config.ShopItems do
	addShopItem(item, i)
end

---------------------------------------------------------------------
-- Rebirth
---------------------------------------------------------------------
local rebirth = panel("REBIRTH", Color3.fromRGB(170, 110, 255))
local rebirthInfo = text(rebirth, {
	Font = Enum.Font.FredokaOne,
	Size = UDim2.new(1, -40, 0, 130),
	Position = UDim2.fromOffset(20, 64),
	TextWrapped = true,
	Text = "",
})
local barBack = Instance.new("Frame")
barBack.Size = UDim2.new(1, -40, 0, 26)
barBack.Position = UDim2.fromOffset(20, 210)
barBack.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
corner(barBack, 8)
barBack.Parent = rebirth
local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = Color3.fromRGB(170, 110, 255)
corner(barFill, 8)
barFill.Parent = barBack
local doRebirth = button(rebirth, "REBIRTH!", Color3.fromRGB(150, 80, 255), {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -16),
	Size = UDim2.new(0.6, 0, 0, 60),
})

local function refreshRebirth()
	local reb = player:GetAttribute("Rebirths") or 0
	local cost = player:GetAttribute("RebirthCost") or Config.RebirthCost(reb)
	local cash = player:GetAttribute("Cash") or 0
	local nowMult = 1 + reb * Config.RebirthBonus
	local nextMult = 1 + (reb + 1) * Config.RebirthBonus
	rebirthInfo.Text = string.format(
		"Rebirth %d\nCash boost: x%.1f -> x%.1f\nCost: %s\n(Resets your cash and Blobbies)",
		reb,
		nowMult,
		nextMult,
		Format.Cash(cost)
	)
	barFill.Size = UDim2.fromScale(math.clamp(cash / cost, 0, 1), 1)
end
for _, attr in { "Cash", "Rebirths", "RebirthCost" } do
	player:GetAttributeChangedSignal(attr):Connect(function()
		if rebirth.Visible then
			refreshRebirth()
		end
	end)
end
doRebirth.MouseButton1Click:Connect(function()
	Remotes.Rebirth:FireServer()
end)

shopButton.MouseButton1Click:Connect(function()
	rebirth.Visible = false
	shop.Visible = not shop.Visible
end)
rebirthButton.MouseButton1Click:Connect(function()
	shop.Visible = false
	refreshRebirth()
	rebirth.Visible = not rebirth.Visible
end)

---------------------------------------------------------------------
-- Notifications
---------------------------------------------------------------------
local toastHolder = Instance.new("Frame")
toastHolder.BackgroundTransparency = 1
toastHolder.AnchorPoint = Vector2.new(0.5, 0)
toastHolder.Position = UDim2.new(0.5, 0, 0, 150)
toastHolder.Size = UDim2.fromOffset(520, 300)
toastHolder.Parent = gui
local toastLayout = Instance.new("UIListLayout")
toastLayout.Padding = UDim.new(0, 6)
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.Parent = toastHolder

local KIND_COLORS = {
	info = Color3.fromRGB(255, 255, 255),
	good = Color3.fromRGB(120, 255, 130),
	bad = Color3.fromRGB(255, 110, 110),
	rare = Color3.fromRGB(255, 120, 255),
}

Remotes.Notify.OnClientEvent:Connect(function(message, kind)
	local t = text(toastHolder, {
		Text = message,
		Size = UDim2.new(1, 0, 0, 32),
		TextColor3 = KIND_COLORS[kind] or KIND_COLORS.info,
	})
	if #toastHolder:GetChildren() > 7 then
		for _, child in toastHolder:GetChildren() do
			if child:IsA("TextLabel") and child ~= t then
				child:Destroy()
				break
			end
		end
	end
	task.delay(4, function()
		if t.Parent then
			local tween = TweenService:Create(t, TweenInfo.new(0.5), { TextTransparency = 1 })
			tween:Play()
			tween.Completed:Wait()
			t:Destroy()
		end
	end)
end)

---------------------------------------------------------------------
-- Lucky timer
---------------------------------------------------------------------
RunService.Heartbeat:Connect(function()
	local eventTitle = ReplicatedStorage:GetAttribute("EventTitle")
	local eventEnds = ReplicatedStorage:GetAttribute("EventEndsAt")
	if eventTitle and eventEnds then
		local left = eventEnds - workspace:GetServerTimeNow()
		if left > 0 then
			luckyLabel.Visible = true
			luckyLabel.TextColor3 = Color3.fromRGB(255, 220, 60)
			luckyLabel.Text = eventTitle .. "  " .. Format.Time(left) .. "  -  " .. (ReplicatedStorage:GetAttribute("EventDesc") or "")
			return
		end
	end
	luckyLabel.TextColor3 = Color3.fromRGB(255, 120, 255)
	local untilTime = ReplicatedStorage:GetAttribute("LuckyUntil")
	if untilTime then
		local left = untilTime - workspace:GetServerTimeNow()
		if left > 0 then
			luckyLabel.Visible = true
			luckyLabel.Text = "SERVER GOLDEN HOUR (2x cash): " .. Format.Time(left)
			return
		end
	end
	luckyLabel.Visible = false
end)

---------------------------------------------------------------------
-- Fusion Lab
---------------------------------------------------------------------
local fusion = panel("FUSION LAB", Color3.fromRGB(40, 230, 210))
local fusionHint = text(fusion, {
	Font = Enum.Font.FredokaOne,
	Size = UDim2.new(1, -24, 0, 22),
	Position = UDim2.fromOffset(12, 54),
	TextColor3 = Color3.fromRGB(200, 255, 250),
	Text = "Pick 2. Each combo always makes the same Blobby. Find the 7 SECRET ones!",
})
local fusionList = Instance.new("ScrollingFrame")
fusionList.BackgroundTransparency = 1
fusionList.Position = UDim2.fromOffset(12, 82)
fusionList.Size = UDim2.new(1, -24, 1, -160)
fusionList.ScrollBarThickness = 8
fusionList.AutomaticCanvasSize = Enum.AutomaticSize.Y
fusionList.CanvasSize = UDim2.new()
fusionList.Parent = fusion
local fusionGrid = Instance.new("UIGridLayout")
fusionGrid.CellSize = UDim2.new(0.5, -6, 0, 54)
fusionGrid.CellPadding = UDim2.fromOffset(6, 6)
fusionGrid.SortOrder = Enum.SortOrder.LayoutOrder
fusionGrid.Parent = fusionList
local fuseButton = button(fusion, "Pick 2", Color3.fromRGB(110, 110, 120), {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -12),
	Size = UDim2.new(0.7, 0, 0, 56),
})

local selected = {}
local fusionItems = {}
local fusionRate = 0.1

local function refreshFuse()
	if #selected == 2 then
		local cost = math.floor((selected[1].Price + selected[2].Price) * fusionRate)
		fuseButton.Text = "FUSE! (" .. Format.Cash(cost) .. ")"
		fuseButton.BackgroundColor3 = Color3.fromRGB(40, 200, 180)
	else
		fuseButton.Text = "Pick " .. (2 - #selected) .. " more"
		fuseButton.BackgroundColor3 = Color3.fromRGB(110, 110, 120)
	end
end

Remotes.OpenFusion.OnClientEvent:Connect(function(list, rate)
	fusionRate = rate or fusionRate
	for _, child in fusionList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	selected = {}
	fusionItems = list
	if #list < 2 then
		fusionHint.Text = "You need at least 2 Blobbies in your base!"
	else
		fusionHint.Text = "Pick 2. Each combo always makes the same Blobby. Find the 7 SECRET ones!"
	end
	for i, item in list do
		local b = button(fusionList, item.Name .. " Lv" .. item.Lvl, Color3.fromRGB(60, 60, 85), { LayoutOrder = i })
		b.MouseButton1Click:Connect(function()
			local at = table.find(selected, item)
			if at then
				table.remove(selected, at)
				b.BackgroundColor3 = Color3.fromRGB(60, 60, 85)
			elseif #selected < 2 then
				table.insert(selected, item)
				b.BackgroundColor3 = Color3.fromRGB(40, 200, 180)
			end
			refreshFuse()
		end)
	end
	refreshFuse()
	shop.Visible = false
	rebirth.Visible = false
	fusion.Visible = true
end)

fuseButton.MouseButton1Click:Connect(function()
	if #selected == 2 then
		Remotes.Fuse:FireServer(selected[1].Pad, selected[2].Pad)
		fusion.Visible = false
	end
end)

---------------------------------------------------------------------
-- Blobbies on pads gently bob and sway (visual only, runs on this client)
---------------------------------------------------------------------
local CollectionService = game:GetService("CollectionService")
local bobbing = {} -- [BasePart] = { Home = CFrame, Phase = number }

local function track(body)
	if body:IsA("BasePart") then
		bobbing[body] = { Home = body.CFrame, Phase = math.random() * math.pi * 2 }
	end
end
for _, body in CollectionService:GetTagged("PadBlobby") do
	track(body)
end
CollectionService:GetInstanceAddedSignal("PadBlobby"):Connect(track)
CollectionService:GetInstanceRemovedSignal("PadBlobby"):Connect(function(body)
	bobbing[body] = nil
end)

RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	local t = os.clock()
	for body, info in bobbing do
		if not body.Parent then
			bobbing[body] = nil
		elseif (info.Home.Position - camPos).Magnitude < 160 then
			local size = body.Size.Y
			local y = math.abs(math.sin(t * 2.2 + info.Phase)) * size * 0.12
			local sway = math.sin(t * 1.3 + info.Phase) * 0.12
			body.CFrame = info.Home * CFrame.new(0, y, 0) * CFrame.Angles(0, sway, 0)
		end
	end
end)
