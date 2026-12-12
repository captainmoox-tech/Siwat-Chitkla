-- Core gameplay: bases, conveyor shop, income, growing Blobbies, stealing, locking,
-- selling, rebirth, Fusion Lab, server events, and the friend boost.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))

local Modules = script.Parent
local DataService = require(Modules:WaitForChild("DataService"))
local BlobbyFactory = require(Modules:WaitForChild("BlobbyFactory"))
local Analytics = require(Modules:WaitForChild("Analytics"))

local GameService = {}

-- Set by MonetizationService: function(player) -> { [passKey] = true }
GameService.PassChecker = function()
	return {}
end

local map
local remotes = {}
local baseOf = {} -- [Player] = base
local passes = {} -- [Player] = { VIP = true, ... }
local carrying = {} -- [Player] = { Entry, Owner, OwnerPad, Model, StartedAt }
local friends = {} -- [Player] = { [Player] = true }
local lastAction = {} -- [Player] = os.clock() (rate limit for remotes)
local goldenUntil = 0
local activeEvent = nil -- "JellyRain" | "GoldenHour" | "BlackoutHeist"
local rng = Random.new()
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")

-- Short burst of sparkles at a position (buy, steal, fuse, rebirth)
local function burst(position, color, count)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.Position = position
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	e.LightEmission = 1
	e.Lifetime = NumberRange.new(0.6, 1.2)
	e.Speed = NumberRange.new(12, 22)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 4
	e.Acceleration = Vector3.new(0, -10, 0)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = p
	p.Parent = workspace
	e:Emit(count or 30)
	Debris:AddItem(p, 2)
end

local function burstAt(player, color, count)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		burst(root.Position, color, count)
	end
end

local function rollMood()
	local r = rng:NextNumber()
	for _, mood in Config.Moods do
		if r < mood.Chance then
			return mood.Key
		end
		r -= mood.Chance
	end
	return nil
end

---------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------
local function notify(player, text, kind)
	if player then
		remotes.Notify:FireClient(player, text, kind or "info")
	else
		remotes.Notify:FireAllClients(text, kind or "info")
	end
end
GameService.Notify = notify

local function rateLimited(player, seconds)
	local now = os.clock()
	if lastAction[player] and now - lastAction[player] < seconds then
		return true
	end
	lastAction[player] = now
	return false
end

local function getRoot(player)
	local char = player.Character
	if not char then
		return nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then
		return nil, nil
	end
	return root, hum
end

local function insideBase(base, position)
	local rel = base.Floor.CFrame:PointToObjectSpace(position)
	local size = base.Floor.Size
	return math.abs(rel.X) <= size.X / 2 and math.abs(rel.Z) <= size.Z / 2 and rel.Y > -5 and rel.Y < 30
end

-- Pad entries are { Id = "Jellito", Lvl = 1 }. Old saves stored just the id string.
local function toEntry(value)
	if type(value) == "string" then
		return { Id = value, Lvl = 1 }
	elseif type(value) == "table" and type(value.Id) == "string" then
		value.Lvl = math.clamp(tonumber(value.Lvl) or 1, 1, Config.MaxLevel)
		return value
	end
	return nil
end

function GameService.HasPass(player, key)
	return passes[player] ~= nil and passes[player][key] == true
end

local function maxPads(player)
	return Config.BasePads + (GameService.HasPass(player, "ExtraSlots") and Config.ExtraPads or 0)
end

local function findFreePad(player, preferred)
	local data = DataService.Get(player)
	if not data then
		return nil
	end
	if preferred and preferred <= maxPads(player) and not data.Pads[tostring(preferred)] then
		return preferred
	end
	for i = 1, maxPads(player) do
		if not data.Pads[tostring(i)] then
			return i
		end
	end
	return nil
end

local function friendCount(player)
	local n = 0
	for other in friends[player] or {} do
		if other.Parent then
			n += 1
		end
	end
	return math.min(n, Config.MaxFriendBonusCount)
end

local function multiplier(player)
	local data = DataService.Get(player)
	local m = 1 + (data and data.Rebirths or 0) * Config.RebirthBonus
	if GameService.HasPass(player, "VIP") then
		m *= 2
	end
	if player.MembershipType == Enum.MembershipType.Premium then
		m *= Config.PremiumBonus
	end
	m *= 1 + friendCount(player) * Config.FriendBonus
	if activeEvent == "GoldenHour" or os.clock() < goldenUntil then
		m *= 2
	end
	return m
end

local function updateIncome(player)
	local data = DataService.Get(player)
	if not data then
		return 0
	end
	local sum = 0
	local count = 0
	for _, entry in data.Pads do
		local def = BlobbyFactory.GetDef(entry.Id)
		if def and not entry.Trap then
			sum += def.Income * BlobbyFactory.GrowthMult(entry.Lvl)
			count += 1
		end
	end
	player:SetAttribute("BlobbyCount", count)
	local mult = multiplier(player)
	local income = sum * mult
	player:SetAttribute("Income", income)
	player:SetAttribute("Multiplier", mult)
	player:SetAttribute("Friends", friendCount(player))
	return income
end

local function updateAllIncome()
	for player in DataService.All() do
		updateIncome(player)
	end
end

local function setCash(player, amount)
	local data = DataService.Get(player)
	if not data then
		return
	end
	data.Cash = amount
	player:SetAttribute("Cash", amount)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Cash.Value = Format.Cash(amount)
	end
end

function GameService.AddCash(player, amount)
	local data = DataService.Get(player)
	if data then
		setCash(player, data.Cash + amount)
	end
end

local function updateStats(player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local found = 0
	for _ in data.Discovered do
		found += 1
	end
	player:SetAttribute("Rebirths", data.Rebirths)
	player:SetAttribute("RebirthCost", Config.RebirthCost(data.Rebirths))
	player:SetAttribute("IndexCount", found)
	player:SetAttribute("IndexTotal", BlobbyFactory.Count())
	player:SetAttribute("Steals", data.TotalSteals or 0)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Rebirths.Value = data.Rebirths
		stats.Steals.Value = data.TotalSteals or 0
	end
	updateIncome(player)
end

local function discover(player, id)
	local data = DataService.Get(player)
	local def = BlobbyFactory.GetDef(id)
	if not data or not def or data.Discovered[id] then
		return
	end
	data.Discovered[id] = true
	updateStats(player)
	local found = player:GetAttribute("IndexCount") or 0
	notify(player, "New in your Index: " .. def.Name .. " (" .. found .. "/" .. BlobbyFactory.Count() .. ")", "good")
end

local function walkSpeedFor(player)
	local c = carrying[player]
	if c then
		return math.max(Config.MinCarrySpeed, Config.CarryWalkSpeed - (c.Entry.Lvl - 1) * Config.CarrySlowPerLevel)
	end
	return GameService.HasPass(player, "Speed") and Config.SpeedPassWalkSpeed or Config.NormalWalkSpeed
end

local function applyWalkSpeed(player)
	local _, hum = getRoot(player)
	if hum then
		hum.WalkSpeed = walkSpeedFor(player)
	end
end

---------------------------------------------------------------------
-- Pad Blobbies
---------------------------------------------------------------------
local handleSteal, handleSell

local function makePrompt(parent, role, ownerId, action, objectText, key, hold)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = objectText
	prompt.KeyboardKeyCode = key
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Role", role)
	prompt:SetAttribute("OwnerUserId", ownerId)
	prompt.Parent = parent
	return prompt
end

local function clearPadModel(base, padIndex)
	local model = base.PadModels[padIndex]
	if model then
		model:Destroy()
		base.PadModels[padIndex] = nil
	end
end

local function sellValue(entry)
	if entry.Trap then
		return 0
	end
	local def = BlobbyFactory.GetDef(entry.Id)
	return math.floor(def.Price * Config.SellRefund * BlobbyFactory.GrowthMult(entry.Lvl))
end

local function spawnPadBlobby(player, padIndex, entry)
	local base = baseOf[player]
	local def = BlobbyFactory.GetDef(entry.Id)
	if not base or not def or not base.Pads[padIndex] then
		return
	end
	clearPadModel(base, padIndex)

	local pad = base.Pads[padIndex]
	local size = BlobbyFactory.SizeOf(def, entry.Lvl)
	local model = BlobbyFactory.Create(def, entry.Lvl, { Mood = entry.Mood, Homesick = entry.Home ~= nil })
	model:PivotTo(pad.CFrame * CFrame.new(0, pad.Size.Y / 2 + size / 2, 0))
	model:SetAttribute("OwnerUserId", player.UserId)
	model.Parent = base.BlobbyFolder
	base.PadModels[padIndex] = model
	CollectionService:AddTag(model.PrimaryPart, "PadBlobby")
	burst(model.PrimaryPart.Position, Config.Rarities[def.Rarity].Color, 18)

	local body = model.PrimaryPart
	local label = def.Name .. " Lv" .. entry.Lvl
	local steal = makePrompt(body, "Steal", player.UserId, "Steal", label, Enum.KeyCode.E, 1.2)
	local sell = makePrompt(body, "Sell", player.UserId, entry.Trap and "Remove Trap" or ("Sell " .. Format.Cash(sellValue(entry))), entry.Trap and "Your Goo Trap" or label, Enum.KeyCode.F, 1)
	steal.Triggered:Connect(function(thief)
		handleSteal(thief, player, padIndex)
	end)
	sell.Triggered:Connect(function(who)
		handleSell(who, padIndex)
	end)
end

local function refreshPadVisuals(player)
	local base = baseOf[player]
	if not base then
		return
	end
	local limit = maxPads(player)
	for i, pad in base.Pads do
		local unlocked = i <= limit
		pad.Color = unlocked and Color3.fromRGB(245, 245, 245) or Color3.fromRGB(70, 70, 80)
		local tag = pad:FindFirstChild("LockedTag")
		if not unlocked and not tag then
			tag = Instance.new("BillboardGui")
			tag.Name = "LockedTag"
			tag.Size = UDim2.fromOffset(120, 40)
			tag.StudsOffset = Vector3.new(0, 2, 0)
			tag.MaxDistance = 60
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(1, 1)
			t.Font = Enum.Font.FredokaOne
			t.TextScaled = true
			t.TextColor3 = Color3.new(1, 1, 1)
			t.Text = "Extra Slots pass"
			t.Parent = tag
			tag.Parent = pad
		elseif unlocked and tag then
			tag:Destroy()
		end
	end
end

local function giveBlobby(player, entry, preferredPad)
	local data = DataService.Get(player)
	if not data then
		return false
	end
	local pad = findFreePad(player, preferredPad)
	if not pad then
		return false
	end
	data.Pads[tostring(pad)] = entry
	spawnPadBlobby(player, pad, entry)
	updateIncome(player)
	if not entry.Trap then
		discover(player, entry.Id)
	end
	return true
end

---------------------------------------------------------------------
-- Bases
---------------------------------------------------------------------
local function assignBase(player)
	for _, base in map.Bases do
		if not base.Owner then
			base.Owner = player
			baseOf[player] = base
			base.SignText.Text = player.DisplayName .. "'s Base"
			base.LockPrompt:SetAttribute("OwnerUserId", player.UserId)
			player:SetAttribute("BaseIndex", base.Index)
			return base
		end
	end
	return nil
end

local function releaseBase(player)
	local base = baseOf[player]
	if not base then
		return
	end
	for padIndex in base.PadModels do
		clearPadModel(base, padIndex)
	end
	base.Owner = nil
	base.LockedUntil = 0
	base.CooldownUntil = 0
	base.Barrier.Transparency = 1
	base.SignText.Text = "Empty Base"
	base.LockPrompt:SetAttribute("OwnerUserId", 0)
	baseOf[player] = nil
	for _, pad in base.Pads do
		local tag = pad:FindFirstChild("LockedTag")
		if tag then
			tag:Destroy()
		end
	end
end

local function loadBaseBlobbies(player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	for key, value in data.Pads do
		local idx = tonumber(key)
		local entry = toEntry(value)
		if idx and entry and BlobbyFactory.GetDef(entry.Id) then
			data.Pads[key] = entry
			data.Discovered[entry.Id] = true
			spawnPadBlobby(player, idx, entry)
		else
			data.Pads[key] = nil
		end
	end
end

local function lockBase(base, duration)
	local now = os.clock()
	base.LockedUntil = now + duration
	base.CooldownUntil = base.LockedUntil + Config.LockCooldown
end

function GameService.ApplyShield(player)
	local base = baseOf[player]
	assert(base, "player has no base")
	lockBase(base, Config.ShieldDuration)
	notify(player, "Shield up for " .. Format.Time(Config.ShieldDuration) .. "!", "good")
end

local function handleLock(player, base)
	if base.Owner ~= player then
		return
	end
	local now = os.clock()
	if activeEvent == "BlackoutHeist" then
		notify(player, "Locks don't work during the Blackout Heist!", "bad")
	elseif now < base.LockedUntil then
		notify(player, "Already locked!", "info")
	elseif now < base.CooldownUntil then
		notify(player, "Lock ready in " .. Format.Time(base.CooldownUntil - now), "bad")
	else
		lockBase(base, Config.LockDuration)
		notify(player, "Base locked for " .. Format.Time(Config.LockDuration) .. "!", "good")
	end
end

local function isLocked(base)
	return activeEvent ~= "BlackoutHeist" and os.clock() < base.LockedUntil
end

---------------------------------------------------------------------
-- Buying from the conveyor
---------------------------------------------------------------------
local function spawnConveyorBlobby()
	local def = BlobbyFactory.Roll(false)
	local size = BlobbyFactory.SizeOf(def, 1)
	local model = BlobbyFactory.Create(def, 1)
	local lift = Vector3.new(0, size / 2, 0)
	local startPos = map.ConveyorStart + lift
	local endPos = map.ConveyorEnd + lift
	model:PivotTo(CFrame.lookAt(startPos, endPos))
	model.Parent = map.ConveyorFolder

	local body = model.PrimaryPart
	local prompt = makePrompt(body, "Buy", 0, "Buy " .. Format.Cash(def.Price), def.Name .. " (" .. def.Rarity .. ")", Enum.KeyCode.E, 0)
	prompt.MaxActivationDistance = 14

	local sold = false
	prompt.Triggered:Connect(function(player)
		if sold then
			return
		end
		local data = DataService.Get(player)
		if not data or not baseOf[player] then
			return
		end
		if data.Cash < def.Price then
			notify(player, "Need " .. Format.Cash(def.Price - data.Cash) .. " more!", "bad")
			return
		end
		if not findFreePad(player) then
			notify(player, "Your base is full! Sell or fuse a Blobby.", "bad")
			return
		end
		sold = true
		setCash(player, data.Cash - def.Price)
		model:Destroy()
		giveBlobby(player, { Id = def.Id, Lvl = 1, Mood = rollMood() })
		Analytics.Cash(player, "Sink", def.Price, data.Cash, "Shop", "Blobby_" .. def.Id)
		Analytics.Step(player, data, 2)
		burstAt(player, Color3.fromRGB(110, 255, 120), 25)
		notify(player, "You got " .. def.Name .. "!", "good")
		if Config.Rarities[def.Rarity].Order >= 5 then
			notify(nil, player.DisplayName .. " bought a " .. def.Rarity:upper() .. " " .. def.Name .. "! Go steal it!", "rare")
		end
	end)

	if Config.Rarities[def.Rarity].Order >= 5 then
		notify(nil, "A " .. def.Rarity:upper() .. " " .. def.Name .. " is on the conveyor!", "rare")
	end

	local tween = TweenService:Create(
		body,
		TweenInfo.new(Config.ConveyorTravelTime, Enum.EasingStyle.Linear),
		{ CFrame = CFrame.lookAt(endPos, endPos + (endPos - startPos).Unit) }
	)
	tween.Completed:Connect(function()
		if model.Parent then
			model:Destroy()
		end
	end)
	tween:Play()
end

function GameService.StartGoldenBoost(player)
	goldenUntil = math.max(goldenUntil, os.clock()) + Config.GoldenBoostDuration
	ReplicatedStorage:SetAttribute("LuckyUntil", workspace:GetServerTimeNow() + (goldenUntil - os.clock()))
	notify(nil, player.DisplayName .. " started a SERVER GOLDEN HOUR: 2x cash for everyone!", "rare")
	updateAllIncome()
	local endsAt = goldenUntil
	task.delay(goldenUntil - os.clock() + 0.1, function()
		if goldenUntil == endsAt then
			updateAllIncome()
		end
	end)
end

---------------------------------------------------------------------
-- Selling
---------------------------------------------------------------------
handleSell = function(player, padIndex)
	if carrying[player] then
		return
	end
	local base = baseOf[player]
	local data = DataService.Get(player)
	if not base or not data then
		return
	end
	local model = base.PadModels[padIndex]
	if not model or model:GetAttribute("OwnerUserId") ~= player.UserId then
		return
	end
	local entry = data.Pads[tostring(padIndex)]
	local def = entry and BlobbyFactory.GetDef(entry.Id)
	if not def then
		return
	end
	local refund = sellValue(entry)
	data.Pads[tostring(padIndex)] = nil
	clearPadModel(base, padIndex)
	setCash(player, data.Cash + refund)
	updateIncome(player)
	if entry.Trap then
		notify(player, "Goo Trap removed.", "info")
	else
		notify(player, "Sold " .. def.Name .. " for " .. Format.Cash(refund), "info")
	end
end

---------------------------------------------------------------------
-- Stealing
---------------------------------------------------------------------
local function endCarry(thief, outcome)
	local c = carrying[thief]
	if not c then
		return
	end
	carrying[thief] = nil
	if c.Model then
		c.Model:Destroy()
	end
	thief:SetAttribute("Carrying", nil)
	applyWalkSpeed(thief)
	if c.Highlight then
		c.Highlight:Destroy()
	end

	local def = BlobbyFactory.GetDef(c.Entry.Id)
	local name = def and def.Name or c.Entry.Id
	local owner = c.Owner

	if outcome == "delivered" then
		if c.Entry.Home == thief.UserId then
			-- Stole back a Blobby that was taken from them: it's happy to be home
			c.Entry.Home, c.Entry.HomeName, c.Entry.HomeUntil = nil, nil, nil
		elseif owner.Parent and owner ~= thief then
			c.Entry.Home = owner.UserId
			c.Entry.HomeName = owner.DisplayName
			c.Entry.HomeUntil = os.time() + Config.HomesickDuration
		end
		if giveBlobby(thief, c.Entry) then
			local data = DataService.Get(thief)
			data.TotalSteals = (data.TotalSteals or 0) + 1
			updateStats(thief)
			Analytics.Step(thief, data, 3)
			burstAt(thief, Color3.fromRGB(255, 220, 60), 45)
			Analytics.Event(thief, "Steal", 1)
			notify(thief, "You stole " .. name .. " (Lv" .. c.Entry.Lvl .. ")!", "good")
			if owner.Parent then
				notify(owner, thief.DisplayName .. " stole your " .. name .. "!", "bad")
			end
			if c.Entry.Lvl >= Config.MaxLevel or (def and Config.Rarities[def.Rarity].Order >= 5) then
				notify(nil, thief.DisplayName .. " pulled off a BIG heist: " .. name .. "!", "rare")
			end
			return
		end
		notify(thief, "Your base is full! " .. name .. " ran home.", "bad")
	end
	c.Entry.Home, c.Entry.HomeName, c.Entry.HomeUntil = nil, nil, nil

	-- Return to the owner
	if owner.Parent and DataService.Get(owner) then
		if not giveBlobby(owner, c.Entry, c.OwnerPad) then
			GameService.AddCash(owner, def and def.Price or 0)
		end
		if outcome == "tagged" then
			notify(owner, "You saved your " .. name .. "!", "good")
			notify(thief, owner.DisplayName .. " caught you!", "bad")
		elseif outcome == "slipped" then
			notify(nil, name .. " slipped out of " .. thief.DisplayName .. "'s hands and waddled home to " .. owner.DisplayName .. "!", "rare")
		end
	end
end

handleSteal = function(thief, owner, padIndex)
	if thief == owner or carrying[thief] then
		return
	end
	local base = baseOf[owner]
	local ownerData = DataService.Get(owner)
	if not base or not ownerData or base.Owner ~= owner then
		return
	end
	if not baseOf[thief] then
		notify(thief, "You need a base to steal!", "bad")
		return
	end
	if not findFreePad(thief) then
		notify(thief, "Your base is full! Sell or fuse a Blobby first.", "bad")
		return
	end
	if isLocked(base) then
		notify(thief, "That base is locked!", "bad")
		return
	end
	local root, hum = getRoot(thief)
	if not root then
		return
	end
	local head = thief.Character:FindFirstChild("Head")
	if not head then
		return
	end
	local key = tostring(padIndex)
	local entry = ownerData.Pads[key]
	local def = entry and BlobbyFactory.GetDef(entry.Id)
	if not def then
		return
	end

	ownerData.Pads[key] = nil
	clearPadModel(base, padIndex)
	updateIncome(owner)

	if entry.Trap then
		-- GOO TRAP! The "Blobby" was a fake.
		burst(root.Position, Color3.fromRGB(90, 255, 90), 120)
		thief:SetAttribute("GooedAt", os.clock())
		hum.WalkSpeed = 6
		root.AssemblyLinearVelocity = Vector3.new(0, 90, 0)
		notify(nil, thief.DisplayName .. " got GOO'D by " .. owner.DisplayName .. "'s Trap Blobby!", "rare")
		notify(owner, "Your Goo Trap got " .. thief.DisplayName .. "!", "good")
		Analytics.Event(owner, "TrapTriggered", 1)
		task.delay(1.2, function()
			if thief.Character and map then
				local spawnPart = map.Folder:FindFirstChild("CenterSpawn")
				if spawnPart then
					thief.Character:PivotTo(spawnPart.CFrame * CFrame.new(0, 4, 0))
				end
			end
		end)
		task.delay(Config.GooSlowTime, function()
			if thief.Parent then
				applyWalkSpeed(thief)
			end
		end)
		return
	end

	-- Carry it above the thief's head
	local model = BlobbyFactory.Create(def, entry.Lvl)
	local size = BlobbyFactory.SizeOf(def, entry.Lvl)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.Massless = true
		end
	end
	model:PivotTo(head.CFrame * CFrame.new(0, head.Size.Y / 2 + size / 2 + 0.5, 0))
	local w = Instance.new("WeldConstraint")
	w.Part0 = head
	w.Part1 = model.PrimaryPart
	w.Parent = model.PrimaryPart
	model.Parent = thief.Character

	local c = { Entry = entry, Owner = owner, OwnerPad = padIndex, Model = model, StartedAt = os.clock() }
	carrying[thief] = c
	if entry.Mood == "Snitch" then
		local h = Instance.new("Highlight")
		h.FillColor = Color3.fromRGB(255, 80, 80)
		h.OutlineColor = Color3.new(1, 1, 1)
		h.FillTransparency = 0.6
		h.Parent = thief.Character
		c.Highlight = h
		notify(nil, def.Name .. ": \"HELP!! " .. thief.DisplayName .. " is stealing me from " .. owner.DisplayName .. "!\"", "rare")
	elseif entry.Mood == "Clingy" then
		task.spawn(function()
			task.wait(Config.ClingyGrace)
			while carrying[thief] == c do
				if rng:NextNumber() < Config.ClingySlipChance then
					endCarry(thief, "slipped")
					break
				end
				task.wait(Config.ClingySlipInterval)
			end
		end)
	end
	thief:SetAttribute("Carrying", def.Name .. " Lv" .. entry.Lvl)
	hum.WalkSpeed = walkSpeedFor(thief)
	notify(thief, "Run back to your base!", "info")
	notify(owner, thief.DisplayName .. " is stealing your " .. def.Name .. "! Touch them to get it back!", "bad")
end

---------------------------------------------------------------------
-- Growing Blobbies
---------------------------------------------------------------------
local function growTick()
	for player, data in DataService.All() do
		if baseOf[player] then
			local grew = false
			for key, entry in data.Pads do
				if entry.Lvl < Config.MaxLevel and not entry.Trap then
					entry.Lvl += 1
					grew = true
					spawnPadBlobby(player, tonumber(key), entry)
					if entry.Lvl == Config.MaxLevel then
						local def = BlobbyFactory.GetDef(entry.Id)
						notify(player, "Your " .. def.Name .. " reached MAX SIZE! Guard it!", "rare")
					end
				end
			end
			if grew then
				updateIncome(player)
			end
		end
	end
end

---------------------------------------------------------------------
-- Fusion Lab
---------------------------------------------------------------------
local function openFusion(player)
	local data = DataService.Get(player)
	if not data or not baseOf[player] then
		return
	end
	local list = {}
	for key, entry in data.Pads do
		local def = BlobbyFactory.GetDef(entry.Id)
		if def and not entry.Trap then
			table.insert(list, {
				Pad = tonumber(key),
				Id = entry.Id,
				Name = def.Name,
				Rarity = def.Rarity,
				Lvl = entry.Lvl,
				Price = def.Price,
			})
		end
	end
	table.sort(list, function(a, b)
		return a.Pad < b.Pad
	end)
	remotes.OpenFusion:FireClient(player, list, Config.FusionCostRate)
end

local function handleFuse(player, padA, padB)
	if rateLimited(player, 1) then
		return
	end
	if type(padA) ~= "number" or type(padB) ~= "number" or padA == padB then
		return
	end
	local data = DataService.Get(player)
	local base = baseOf[player]
	if not data or not base or carrying[player] then
		return
	end
	local keyA, keyB = tostring(padA), tostring(padB)
	local a, b = data.Pads[keyA], data.Pads[keyB]
	local defA = a and BlobbyFactory.GetDef(a.Id)
	local defB = b and BlobbyFactory.GetDef(b.Id)
	if not defA or not defB or a.Trap or b.Trap then
		notify(player, "Those Blobbies aren't in your base anymore.", "bad")
		return
	end
	local cost = math.floor((defA.Price + defB.Price) * Config.FusionCostRate)
	if data.Cash < cost then
		notify(player, "Fusion costs " .. Format.Cash(cost), "bad")
		return
	end
	local result, secret = BlobbyFactory.Fuse(a.Id, b.Id)
	if not result then
		return
	end
	setCash(player, data.Cash - cost)
	data.Pads[keyA] = nil
	data.Pads[keyB] = nil
	clearPadModel(base, padA)
	clearPadModel(base, padB)

	local firstTime = not data.Discovered[result.Id]
	giveBlobby(player, { Id = result.Id, Lvl = 1, Mood = rollMood() }, padA)
	Analytics.Cash(player, "Sink", cost, data.Cash, "Gameplay", "Fusion")
	Analytics.Step(player, data, 4)
	burstAt(player, secret and Color3.fromRGB(255, 120, 255) or Color3.fromRGB(80, 255, 230), secret and 80 or 40)
	if secret then
		Analytics.Event(player, "SecretFusion_" .. result.Id, 1)
	end
	if secret then
		notify(player, "SECRET RECIPE! You made " .. result.Name .. "!", "rare")
		if firstTime then
			notify(nil, player.DisplayName .. " discovered the secret Blobby " .. result.Name .. "!", "rare")
		end
	else
		notify(player, "Fusion made a " .. result.Rarity .. " " .. result.Name .. "!", "good")
	end
end

---------------------------------------------------------------------
-- Server events
---------------------------------------------------------------------
local function dropRainBlobby()
	local def = BlobbyFactory.Roll(true)
	local size = BlobbyFactory.SizeOf(def, 1)
	local model = BlobbyFactory.Create(def, 1)
	local side = rng:NextInteger(0, 1) == 0 and -1 or 1
	local x = rng:NextNumber(-150, 150)
	local z = side * rng:NextNumber(14, 46)
	local ground = Vector3.new(x, size / 2, z)
	model:PivotTo(CFrame.new(ground + Vector3.new(0, 90, 0)))
	model.Parent = map.EventFolder

	local body = model.PrimaryPart
	local prompt = makePrompt(body, "Buy", 0, "Grab (FREE)", def.Name, Enum.KeyCode.E, 0.3)
	prompt.MaxActivationDistance = 12
	local taken = false
	prompt.Triggered:Connect(function(player)
		if taken or not DataService.Get(player) or not baseOf[player] then
			return
		end
		if not findFreePad(player) then
			notify(player, "Your base is full!", "bad")
			return
		end
		taken = true
		model:Destroy()
		giveBlobby(player, { Id = def.Id, Lvl = 1, Mood = rollMood() })
		notify(player, "You caught a free " .. def.Name .. "!", "good")
	end)

	TweenService:Create(body, TweenInfo.new(3, Enum.EasingStyle.Bounce), { CFrame = CFrame.new(ground) }):Play()
	task.delay(25, function()
		if model.Parent then
			model:Destroy()
		end
	end)
end

local savedLighting
local function setBlackout(on)
	if on then
		savedLighting = { Lighting.ClockTime, Lighting.Brightness, Lighting.OutdoorAmbient }
		Lighting.ClockTime = 0
		Lighting.Brightness = 0.6
		Lighting.OutdoorAmbient = Color3.fromRGB(40, 40, 70)
	elseif savedLighting then
		Lighting.ClockTime, Lighting.Brightness, Lighting.OutdoorAmbient = table.unpack(savedLighting)
	end
end

local lastEvent
local function runEvent(key)
	local info = Config.Events[key]
	notify(nil, info.Title .. " starts in " .. Config.EventWarning .. " seconds!", "rare")
	task.wait(Config.EventWarning)

	activeEvent = key
	ReplicatedStorage:SetAttribute("EventTitle", info.Title)
	ReplicatedStorage:SetAttribute("EventDesc", info.Desc)
	ReplicatedStorage:SetAttribute("EventEndsAt", workspace:GetServerTimeNow() + info.Duration)
	notify(nil, info.Title .. "! " .. info.Desc, "rare")

	if key == "GoldenHour" then
		updateAllIncome()
		task.wait(info.Duration)
	elseif key == "BlackoutHeist" then
		setBlackout(true)
		task.wait(info.Duration)
		setBlackout(false)
	elseif key == "JellyRain" then
		local ends = os.clock() + info.Duration
		while os.clock() < ends do
			dropRainBlobby()
			task.wait(1.5)
		end
	end

	activeEvent = nil
	ReplicatedStorage:SetAttribute("EventTitle", nil)
	ReplicatedStorage:SetAttribute("EventDesc", nil)
	ReplicatedStorage:SetAttribute("EventEndsAt", nil)
	if key == "GoldenHour" then
		updateAllIncome()
	end
	notify(nil, info.Title .. " is over!", "info")
end

local function pickEvent()
	local keys = {}
	for key in Config.Events do
		if key ~= lastEvent then
			table.insert(keys, key)
		end
	end
	local key = keys[rng:NextInteger(1, #keys)]
	lastEvent = key
	return key
end

---------------------------------------------------------------------
-- Rebirth
---------------------------------------------------------------------
local function handleRebirth(player)
	if rateLimited(player, 2) then
		return
	end
	local data = DataService.Get(player)
	local base = baseOf[player]
	if not data or not base or carrying[player] then
		return
	end
	local cost = Config.RebirthCost(data.Rebirths)
	if data.Cash < cost then
		notify(player, "Rebirth needs " .. Format.Cash(cost), "bad")
		return
	end
	data.Rebirths += 1
	Analytics.Cash(player, "Sink", cost, Config.StartCash, "Gameplay", "Rebirth")
	Analytics.Step(player, data, 5)
	burstAt(player, Color3.fromRGB(255, 200, 60), 90)
	Analytics.Event(player, "Rebirth", data.Rebirths)
	data.Pads = {}
	for padIndex in base.PadModels do
		clearPadModel(base, padIndex)
	end
	setCash(player, Config.StartCash)
	updateStats(player)
	notify(nil, player.DisplayName .. " reached Rebirth " .. data.Rebirths .. "!", "rare")
end

---------------------------------------------------------------------
-- Friends
---------------------------------------------------------------------
local function linkFriends(player)
	friends[player] = friends[player] or {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local ok, isFriend = pcall(function()
				return player:IsFriendsWith(other.UserId)
			end)
			if ok and isFriend then
				friends[player][other] = true
				friends[other] = friends[other] or {}
				friends[other][player] = true
				updateIncome(other)
				notify(other, "Your friend " .. player.DisplayName .. " joined! +25% cash", "good")
				notify(player, "Playing with " .. other.DisplayName .. ": +25% cash!", "good")
			end
		end
	end
	updateIncome(player)
end

local function unlinkFriends(player)
	for other in friends[player] or {} do
		if friends[other] then
			friends[other][player] = nil
			if other.Parent then
				updateIncome(other)
			end
		end
	end
	friends[player] = nil
end

---------------------------------------------------------------------
-- Players
---------------------------------------------------------------------
local function onCharacter(player, char)
	local hum = char:WaitForChild("Humanoid", 10)
	local root = char:WaitForChild("HumanoidRootPart", 10)
	if not hum or not root then
		return
	end
	hum.WalkSpeed = walkSpeedFor(player)
	hum.Died:Connect(function()
		if carrying[player] then
			endCarry(player, "died")
		end
	end)
	local base = baseOf[player]
	if base then
		task.wait()
		char:PivotTo(base.SpawnCFrame)
	end
end

local function onPlayerAdded(player)
	local data, loadedOk = DataService.Load(player)
	if not player.Parent then
		DataService.Release(player)
		return
	end
	data.Discovered = type(data.Discovered) == "table" and data.Discovered or {}
	-- First-timers (never bought a Blobby) get the How to Play guide opened for them.
	player:SetAttribute("NewPlayer", not (type(data.Onb) == "table" and data.Onb["2"]))
	Analytics.Step(player, data, 1)

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local cash = Instance.new("StringValue")
	cash.Name = "Cash"
	cash.Parent = stats
	local reb = Instance.new("IntValue")
	reb.Name = "Rebirths"
	reb.Parent = stats
	local steals = Instance.new("IntValue")
	steals.Name = "Steals"
	steals.Parent = stats
	stats.Parent = player

	passes[player] = GameService.PassChecker(player) or {}
	if RunService:IsStudio() and not loadedOk then
		data.Cash = math.max(data.Cash, 1000000) -- test money, Studio only
	end
	setCash(player, data.Cash)

	local base = assignBase(player)
	if base then
		refreshPadVisuals(player)
		loadBaseBlobbies(player)
	else
		notify(player, "Server is full of bases. Try another server!", "bad")
	end
	updateStats(player)

	player.CharacterAdded:Connect(function(char)
		onCharacter(player, char)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end

	task.spawn(linkFriends, player)

	task.delay(4, function()
		if not player.Parent then
			return
		end
		notify(player, "Tip: invite friends! Each friend here gives +25% cash.", "info")
		if not loadedOk then
			notify(player, "Couldn't load your save. Progress this session won't be saved.", "bad")
		end
	end)
end

local function onPlayerRemoving(player)
	for thief, c in carrying do
		if c.Owner == player then
			endCarry(thief, "ownerLeft")
		end
	end
	if carrying[player] then
		endCarry(player, "left")
	end
	unlinkFriends(player)
	releaseBase(player)
	DataService.Release(player)
	passes[player] = nil
	lastAction[player] = nil
end

function GameService.SetPass(player, key, owned)
	passes[player] = passes[player] or {}
	passes[player][key] = owned
	refreshPadVisuals(player)
	updateIncome(player)
	applyWalkSpeed(player)
end

---------------------------------------------------------------------
-- Homesick Blobbies: stolen Blobbies sometimes waddle back to their old owner
---------------------------------------------------------------------
local function clearHome(entry)
	entry.Home, entry.HomeName, entry.HomeUntil = nil, nil, nil
end

local walkingHome = {} -- [model] = function that settles the walker right now

local function walkHome(thief, entry, fromPos, owner)
	local def = BlobbyFactory.GetDef(entry.Id)
	local ownerBase = baseOf[owner]
	if not def or not ownerBase then
		return false
	end
	local size = BlobbyFactory.SizeOf(def, entry.Lvl)
	local model = BlobbyFactory.Create(def, entry.Lvl, { Homesick = true })
	local tag = model.PrimaryPart:FindFirstChild("Tag")
	local target = ownerBase.EntranceCFrame.Position
	local startPos = Vector3.new(fromPos.X, size / 2 + 0.5, fromPos.Z)
	local endPos = Vector3.new(target.X, size / 2 + 0.5, target.Z)
	model:PivotTo(CFrame.lookAt(startPos, endPos))
	model.Parent = map.EventFolder
	if tag then
		tag.StudsOffset += Vector3.new(0, 1, 0)
	end
	notify(nil, def.Name .. " misses " .. owner.DisplayName .. " and is waddling home! Grab it!", "rare")

	local done = false
	local prompt = makePrompt(model.PrimaryPart, "Grab", 0, "Grab", def.Name .. " (homesick)", Enum.KeyCode.E, 0.5)
	prompt.Triggered:Connect(function(grabber)
		if done or not baseOf[grabber] or carrying[grabber] then
			return
		end
		if not findFreePad(grabber) then
			notify(grabber, "Your base is full!", "bad")
			return
		end
		done = true
		walkingHome[model] = nil
		model:Destroy()
		if grabber == owner then
			clearHome(entry)
			notify(nil, owner.DisplayName .. " caught their runaway " .. def.Name .. "! Reunited!", "good")
		else
			entry.Home, entry.HomeName = owner.UserId, owner.DisplayName
			entry.HomeUntil = os.time() + Config.HomesickDuration
			notify(nil, grabber.DisplayName .. " snatched the runaway " .. def.Name .. "!", "rare")
		end
		giveBlobby(grabber, entry)
		burstAt(grabber, Color3.fromRGB(140, 200, 255), 30)
	end)

	local function settle()
		if done then
			return
		end
		done = true
		walkingHome[model] = nil
		model:Destroy()
		clearHome(entry)
		if owner.Parent and baseOf[owner] and giveBlobby(owner, entry) then
			notify(nil, def.Name .. " made it all the way home to " .. owner.DisplayName .. "!", "good")
			burstAt(owner, Color3.fromRGB(140, 200, 255), 40)
		elseif thief.Parent and baseOf[thief] and giveBlobby(thief, entry) then
			notify(thief, def.Name .. " couldn't get home, so it came back to you.", "info")
		else
			-- Nowhere to go (both bases full or gone): never lose it, pay its value instead
			local payee = (owner.Parent and DataService.Get(owner)) and owner or ((thief.Parent and DataService.Get(thief)) and thief or nil)
			if payee then
				GameService.AddCash(payee, def.Price or 0)
				notify(payee, "No room for " .. def.Name .. ", so you got its value in cash.", "info")
			end
		end
	end
	walkingHome[model] = settle

	task.spawn(function()
		local t0 = os.clock()
		while not done and model.Parent do
			local a = math.clamp((os.clock() - t0) / Config.HomesickWalkTime, 0, 1)
			local pos = startPos:Lerp(endPos, a) + Vector3.new(0, math.abs(math.sin(os.clock() * 9)) * size * 0.25, 0)
			model:PivotTo(CFrame.lookAt(pos, endPos + Vector3.new(0, pos.Y - endPos.Y, 0)))
			if a >= 1 then
				break
			end
			task.wait(0.05)
		end
		settle()
	end)
	return true
end

local function homesickTick()
	local now = os.time()
	for player, data in DataService.All() do
		local base = baseOf[player]
		if base then
			for key, entry in data.Pads do
				if entry.Home and not carrying[player] then
					local owner = Players:GetPlayerByUserId(entry.Home)
					if now > (entry.HomeUntil or 0) or not owner or not baseOf[owner] then
						clearHome(entry)
						spawnPadBlobby(player, tonumber(key), entry)
						local def = BlobbyFactory.GetDef(entry.Id)
						if def then
							notify(player, def.Name .. " stopped crying. It loves its new home!", "good")
						end
					elseif rng:NextNumber() < Config.HomesickChance and BlobbyFactory.GetDef(entry.Id) then
						local pad = base.Pads[tonumber(key)]
						local fromPos = pad and pad.Position or base.SpawnCFrame.Position
						data.Pads[key] = nil
						clearPadModel(base, tonumber(key))
						updateIncome(player)
						walkHome(player, entry, fromPos, owner)
						notify(player, "Oh no! Your stolen Blobby ran away to its old home!", "bad")
					end
				end
			end
		end
	end
end

---------------------------------------------------------------------
-- Goo Traps: a fake Blobby that splats thieves
---------------------------------------------------------------------
local TRAP_BAIT = {}
for _, def in Config.Blobbies do
	local r = Config.Rarities[def.Rarity]
	if r.Order >= 4 and r.Weight > 0 and not r.Hybrid then
		table.insert(TRAP_BAIT, def.Id)
	end
end

local function trapCost(data)
	return Config.TrapCost(data.Rebirths or 0)
end

local function handlePlaceTrap(player)
	if rateLimited(player, 1) then
		return
	end
	local data = DataService.Get(player)
	if not data or not baseOf[player] or carrying[player] then
		return
	end
	local traps = 0
	for _, entry in data.Pads do
		if entry.Trap then
			traps += 1
		end
	end
	if traps >= Config.MaxTraps then
		notify(player, "You already have " .. Config.MaxTraps .. " Goo Traps out!", "bad")
		return
	end
	local cost = trapCost(data)
	if data.Cash < cost then
		notify(player, "A Goo Trap costs " .. Format.Cash(cost), "bad")
		return
	end
	if not findFreePad(player) or #TRAP_BAIT == 0 then
		notify(player, "Your base is full!", "bad")
		return
	end
	setCash(player, data.Cash - cost)
	giveBlobby(player, { Id = TRAP_BAIT[rng:NextInteger(1, #TRAP_BAIT)], Lvl = rng:NextInteger(3, 8), Trap = true })
	Analytics.Cash(player, "Sink", cost, data.Cash, "Gameplay", "GooTrap")
	notify(player, "Goo Trap placed! It looks like a juicy Blobby. Wait for a thief...", "good")
end

---------------------------------------------------------------------
-- Start
---------------------------------------------------------------------
local function newRemote(folder, name)
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = folder
	remotes[name] = r
	return r
end

function GameService.Start(builtMap)
	map = builtMap
	DataService.BeforeClose = function()
		for thief in carrying do
			endCarry(thief, "left")
		end
		for _, settle in walkingHome do
			settle()
		end
	end
	local conveyorFolder = Instance.new("Folder")
	conveyorFolder.Name = "ConveyorBlobbies"
	conveyorFolder.Parent = map.Folder
	map.ConveyorFolder = conveyorFolder

	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	newRemote(folder, "Notify")
	newRemote(folder, "Rebirth")
	newRemote(folder, "OpenFusion")
	newRemote(folder, "Fuse")
	newRemote(folder, "PlaceTrap")
	folder.Parent = ReplicatedStorage

	remotes.Rebirth.OnServerEvent:Connect(handleRebirth)
	remotes.Fuse.OnServerEvent:Connect(handleFuse)
	remotes.PlaceTrap.OnServerEvent:Connect(handlePlaceTrap)
	map.FusionPrompt.Triggered:Connect(openFusion)

	for _, base in map.Bases do
		base.LockPrompt.Triggered:Connect(function(player)
			handleLock(player, base)
		end)
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	-- Conveyor
	task.spawn(function()
		while true do
			spawnConveyorBlobby()
			task.wait(Config.ConveyorSpawnInterval)
		end
	end)

	-- Income every second
	task.spawn(function()
		while true do
			task.wait(1)
			for player, data in DataService.All() do
				local income = player:GetAttribute("Income") or 0
				if income > 0 then
					setCash(player, data.Cash + income)
				end
			end
		end
	end)

	-- Homesick Blobbies
	task.spawn(function()
		while true do
			task.wait(Config.HomesickTick)
			homesickTick()
		end
	end)

	-- Growing Blobbies
	task.spawn(function()
		while true do
			task.wait(Config.GrowInterval)
			growTick()
		end
	end)

	-- Server events
	task.spawn(function()
		task.wait(Config.FirstEventDelay)
		while true do
			runEvent(pickEvent())
			task.wait(Config.EventInterval)
		end
	end)

	-- Lock button labels and barrier
	task.spawn(function()
		while true do
			local now = os.clock()
			for _, base in map.Bases do
				if not base.Owner then
					base.LockText.Text = ""
					base.Barrier.Transparency = 1
				elseif activeEvent == "BlackoutHeist" then
					base.LockText.Text = "BLACKOUT!"
					base.Barrier.Transparency = 1
				elseif now < base.LockedUntil then
					base.LockText.Text = "LOCKED " .. Format.Time(base.LockedUntil - now)
					base.Barrier.Transparency = 0.5
				else
					base.Barrier.Transparency = 1
					if now < base.CooldownUntil then
						base.LockText.Text = "Ready in " .. Format.Time(base.CooldownUntil - now)
					else
						base.LockText.Text = "LOCK BASE"
					end
				end
			end
			task.wait(0.5)
		end
	end)

	-- Thief delivery, tagging, and keeping intruders out of locked bases
	local accum = 0
	RunService.Heartbeat:Connect(function(dt)
		accum += dt
		if accum < 0.15 then
			return
		end
		accum = 0

		for thief, c in carrying do
			local root = getRoot(thief)
			if not root then
				endCarry(thief, "died")
			else
				local myBase = baseOf[thief]
				if myBase and insideBase(myBase, root.Position) then
					endCarry(thief, "delivered")
				elseif c.Owner.Parent then
					-- Owners must be moving to tag (stops AFK owners from blocking every steal)
					local ownerRoot, ownerHum = getRoot(c.Owner)
					if
						ownerRoot
						and os.clock() - c.StartedAt > 1
						and ownerHum.MoveDirection.Magnitude > 0.1
						and (ownerRoot.Position - root.Position).Magnitude <= Config.TagDistance
					then
						endCarry(thief, "tagged")
					end
				end
			end
		end

		for _, base in map.Bases do
			if base.Owner and isLocked(base) then
				for _, player in Players:GetPlayers() do
					if player ~= base.Owner then
						local root = getRoot(player)
						if root and insideBase(base, root.Position) then
							player.Character:PivotTo(base.EntranceCFrame)
						end
					end
				end
			end
		end
	end)
end

return GameService
