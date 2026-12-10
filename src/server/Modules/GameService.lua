-- Core gameplay: bases, conveyor shop, income, stealing, locking, selling, rebirth.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))

local Modules = script.Parent
local DataService = require(Modules:WaitForChild("DataService"))
local BlobbyFactory = require(Modules:WaitForChild("BlobbyFactory"))

local GameService = {}

-- Set by MonetizationService: function(player) -> { [passKey] = true }
GameService.PassChecker = function()
	return {}
end

local map
local remotes = {}
local baseOf = {} -- [Player] = base
local passes = {} -- [Player] = { VIP = true, ... }
local carrying = {} -- [Player] = { Id, Owner, OwnerPad, Model }
local lastRebirth = {} -- [Player] = os.clock()
local luckyUntil = 0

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

local function multiplier(player)
	local data = DataService.Get(player)
	local m = 1 + (data and data.Rebirths or 0) * Config.RebirthBonus
	if GameService.HasPass(player, "VIP") then
		m *= 2
	end
	if player.MembershipType == Enum.MembershipType.Premium then
		m *= Config.PremiumBonus
	end
	return m
end

local function updateIncome(player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local sum = 0
	for _, id in data.Pads do
		local def = BlobbyFactory.GetDef(id)
		if def then
			sum += def.Income
		end
	end
	local income = sum * multiplier(player)
	player:SetAttribute("Income", income)
	player:SetAttribute("Multiplier", multiplier(player))
	return income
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
	player:SetAttribute("Rebirths", data.Rebirths)
	player:SetAttribute("RebirthCost", Config.RebirthCost(data.Rebirths))
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Rebirths.Value = data.Rebirths
		stats.Steals.Value = data.TotalSteals or 0
	end
	updateIncome(player)
end

local function walkSpeedFor(player)
	if carrying[player] then
		return Config.CarryWalkSpeed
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

local function spawnPadBlobby(player, padIndex, id)
	local base = baseOf[player]
	local def = BlobbyFactory.GetDef(id)
	if not base or not def or not base.Pads[padIndex] then
		return
	end
	clearPadModel(base, padIndex)

	local pad = base.Pads[padIndex]
	local size = BlobbyFactory.SizeOf(def)
	local model = BlobbyFactory.Create(def)
	-- Face the entrance so players see the faces
	model:PivotTo(pad.CFrame * CFrame.new(0, pad.Size.Y / 2 + size / 2, 0))
	model:SetAttribute("OwnerUserId", player.UserId)
	model.Parent = base.BlobbyFolder
	base.PadModels[padIndex] = model

	local body = model.PrimaryPart
	local steal = makePrompt(body, "Steal", player.UserId, "Steal", def.Name, Enum.KeyCode.E, 1.2)
	local sell = makePrompt(body, "Sell", player.UserId, "Sell " .. Format.Cash(def.Price * Config.SellRefund), def.Name, Enum.KeyCode.F, 1)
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
			t.Font = Enum.Font.GothamBold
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
	for key, id in data.Pads do
		local idx = tonumber(key)
		if idx and BlobbyFactory.GetDef(id) then
			spawnPadBlobby(player, idx, id)
		else
			data.Pads[key] = nil
		end
	end
end

local function lockBase(base, duration)
	local now = os.clock()
	base.LockedUntil = now + duration
	base.CooldownUntil = base.LockedUntil + Config.LockCooldown
	base.Barrier.Transparency = 0.5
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
	if now < base.LockedUntil then
		notify(player, "Already locked!", "info")
	elseif now < base.CooldownUntil then
		notify(player, "Lock ready in " .. Format.Time(base.CooldownUntil - now), "bad")
	else
		lockBase(base, Config.LockDuration)
		notify(player, "Base locked for " .. Format.Time(Config.LockDuration) .. "!", "good")
	end
end

---------------------------------------------------------------------
-- Buying from the conveyor
---------------------------------------------------------------------
local function spawnConveyorBlobby()
	local lucky = os.clock() < luckyUntil
	local def = BlobbyFactory.Roll(lucky)
	local size = BlobbyFactory.SizeOf(def)
	local model = BlobbyFactory.Create(def)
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
		local pad = findFreePad(player)
		if not pad then
			notify(player, "Your base is full! Sell a Blobby or get more slots.", "bad")
			return
		end
		sold = true
		setCash(player, data.Cash - def.Price)
		data.Pads[tostring(pad)] = def.Id
		model:Destroy()
		spawnPadBlobby(player, pad, def.Id)
		updateIncome(player)
		notify(player, "You got " .. def.Name .. "!", "good")
		local rarity = Config.Rarities[def.Rarity]
		if rarity.Order >= 5 then
			notify(nil, player.DisplayName .. " bought a " .. def.Rarity:upper() .. " " .. def.Name .. "! Go steal it!", "rare")
		end
	end)

	local rarity = Config.Rarities[def.Rarity]
	if rarity.Order >= 5 then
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

function GameService.StartLucky(player)
	luckyUntil = math.max(luckyUntil, os.clock()) + Config.LuckyDuration
	ReplicatedStorage:SetAttribute("LuckyUntil", workspace:GetServerTimeNow() + (luckyUntil - os.clock()))
	notify(nil, player.DisplayName .. " started LUCKY RAINBOW spawns for everyone!", "rare")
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
	local id = data.Pads[tostring(padIndex)]
	local def = id and BlobbyFactory.GetDef(id)
	if not def then
		return
	end
	data.Pads[tostring(padIndex)] = nil
	clearPadModel(base, padIndex)
	local refund = math.floor(def.Price * Config.SellRefund)
	setCash(player, data.Cash + refund)
	updateIncome(player)
	notify(player, "Sold " .. def.Name .. " for " .. Format.Cash(refund), "info")
end

---------------------------------------------------------------------
-- Stealing
---------------------------------------------------------------------
local function giveBlobby(player, id, preferredPad)
	local data = DataService.Get(player)
	if not data then
		return false
	end
	local pad = findFreePad(player, preferredPad)
	if not pad then
		return false
	end
	data.Pads[tostring(pad)] = id
	spawnPadBlobby(player, pad, id)
	updateIncome(player)
	return true
end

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

	local def = BlobbyFactory.GetDef(c.Id)
	local name = def and def.Name or c.Id
	local owner = c.Owner

	if outcome == "delivered" then
		if giveBlobby(thief, c.Id) then
			local data = DataService.Get(thief)
			data.TotalSteals = (data.TotalSteals or 0) + 1
			updateStats(thief)
			notify(thief, "You stole " .. name .. "!", "good")
			if owner.Parent then
				notify(owner, thief.DisplayName .. " stole your " .. name .. "!", "bad")
			end
			return
		end
		notify(thief, "Your base is full! " .. name .. " ran home.", "bad")
	end

	-- Return to the owner
	if owner.Parent and DataService.Get(owner) then
		if not giveBlobby(owner, c.Id, c.OwnerPad) then
			-- Owner base full (rare): refund the value instead
			GameService.AddCash(owner, def and def.Price or 0)
		end
		if outcome == "tagged" then
			notify(owner, "You saved your " .. name .. "!", "good")
			notify(thief, owner.DisplayName .. " caught you!", "bad")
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
	if os.clock() < base.LockedUntil then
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
	local id = ownerData.Pads[key]
	local def = id and BlobbyFactory.GetDef(id)
	if not def then
		return
	end

	ownerData.Pads[key] = nil
	clearPadModel(base, padIndex)
	updateIncome(owner)

	-- Carry it above the thief's head
	local model = BlobbyFactory.Create(def)
	local size = BlobbyFactory.SizeOf(def)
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

	carrying[thief] = { Id = id, Owner = owner, OwnerPad = padIndex, Model = model, StartedAt = os.clock() }
	thief:SetAttribute("Carrying", def.Name)
	hum.WalkSpeed = Config.CarryWalkSpeed
	notify(thief, "Run back to your base!", "info")
	notify(owner, thief.DisplayName .. " is stealing your " .. def.Name .. "! Touch them to get it back!", "bad")
end

---------------------------------------------------------------------
-- Rebirth
---------------------------------------------------------------------
local function handleRebirth(player)
	local now = os.clock()
	if lastRebirth[player] and now - lastRebirth[player] < 2 then
		return
	end
	lastRebirth[player] = now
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
	data.Pads = {}
	for padIndex in base.PadModels do
		clearPadModel(base, padIndex)
	end
	setCash(player, Config.StartCash)
	updateStats(player)
	notify(nil, player.DisplayName .. " reached Rebirth " .. data.Rebirths .. "!", "rare")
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
	setCash(player, data.Cash)
	updateStats(player)

	local base = assignBase(player)
	if base then
		refreshPadVisuals(player)
		loadBaseBlobbies(player)
		updateIncome(player)
	else
		notify(player, "Server is full of bases. Try another server!", "bad")
	end

	player.CharacterAdded:Connect(function(char)
		onCharacter(player, char)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end

	if not loadedOk then
		task.delay(3, function()
			notify(player, "Couldn't load your save. Progress this session won't be saved.", "bad")
		end)
	end
end

local function onPlayerRemoving(player)
	-- Anyone carrying this player's Blobby: give it back into their saved data
	for thief, c in carrying do
		if c.Owner == player then
			endCarry(thief, "ownerLeft")
		end
	end
	if carrying[player] then
		endCarry(player, "left")
	end
	releaseBase(player)
	DataService.Release(player)
	passes[player] = nil
	lastRebirth[player] = nil
end

function GameService.SetPass(player, key, owned)
	passes[player] = passes[player] or {}
	passes[player][key] = owned
	refreshPadVisuals(player)
	updateIncome(player)
	applyWalkSpeed(player)
end

---------------------------------------------------------------------
-- Start
---------------------------------------------------------------------
function GameService.Start(builtMap)
	map = builtMap
	local conveyorFolder = Instance.new("Folder")
	conveyorFolder.Name = "ConveyorBlobbies"
	conveyorFolder.Parent = map.Folder
	map.ConveyorFolder = conveyorFolder

	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	remotes.Notify = Instance.new("RemoteEvent")
	remotes.Notify.Name = "Notify"
	remotes.Notify.Parent = folder
	remotes.Rebirth = Instance.new("RemoteEvent")
	remotes.Rebirth.Name = "Rebirth"
	remotes.Rebirth.Parent = folder
	folder.Parent = ReplicatedStorage

	remotes.Rebirth.OnServerEvent:Connect(handleRebirth)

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

	-- Lock button labels and barrier
	task.spawn(function()
		while true do
			local now = os.clock()
			for _, base in map.Bases do
				if not base.Owner then
					base.LockText.Text = ""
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
					-- Owners must be actively moving to tag (stops AFK owners from blocking every steal)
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

		local now = os.clock()
		for _, base in map.Bases do
			if base.Owner and now < base.LockedUntil then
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
