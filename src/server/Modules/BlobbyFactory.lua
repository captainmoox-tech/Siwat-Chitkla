-- Builds Blobby models out of parts and picks random Blobbies by rarity.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))

local BlobbyFactory = {}

local defsById = {}
local defsByRarity = {}
for _, def in Config.Blobbies do
	defsById[def.Id] = def
	defsByRarity[def.Rarity] = defsByRarity[def.Rarity] or {}
	table.insert(defsByRarity[def.Rarity], def)
end

local rng = Random.new()

function BlobbyFactory.GetDef(id)
	return defsById[id]
end

function BlobbyFactory.SizeOf(def, level)
	local rarity = Config.Rarities[def.Rarity]
	return (3 + rarity.Order * 0.4) * (1 + Config.GrowSizePerLevel * ((level or 1) - 1))
end

function BlobbyFactory.GrowthMult(level)
	return 1 + Config.GrowIncomePerLevel * ((level or 1) - 1)
end

function BlobbyFactory.Count()
	return #Config.Blobbies
end

-- Normal (non-hybrid) Blobbies of a rarity order, cheapest first
local function poolOfOrder(order)
	local pool = {}
	for _, def in Config.Blobbies do
		local r = Config.Rarities[def.Rarity]
		if r.Order == order and not r.Hybrid then
			table.insert(pool, def)
		end
	end
	table.sort(pool, function(a, b)
		return a.Price < b.Price
	end)
	return pool
end

local recipes = {}
for _, f in Config.Fusions do
	recipes[f.A .. "+" .. f.B] = f.Result
	recipes[f.B .. "+" .. f.A] = f.Result
end

-- Returns the resulting def and whether it was a secret recipe
function BlobbyFactory.Fuse(idA, idB)
	local secret = recipes[idA .. "+" .. idB]
	if secret and defsById[secret] then
		return defsById[secret], true
	end
	local a, b = defsById[idA], defsById[idB]
	local order = math.max(Config.Rarities[a.Rarity].Order, Config.Rarities[b.Rarity].Order)
	local target = math.min(order + 1, 7)
	local pool = poolOfOrder(target)
	while #pool == 0 and target > 1 do
		target -= 1
		pool = poolOfOrder(target)
	end
	-- Same pair always gives the same result
	local seed = 0
	for _, id in { idA, idB } do
		for i = 1, #id do
			seed += string.byte(id, i)
		end
	end
	local def = pool[seed % #pool + 1]
	return def, false
end

function BlobbyFactory.Roll(lucky)
	local total = 0
	local weights = {}
	for name, rarity in Config.Rarities do
		if defsByRarity[name] then
			local w = rarity.Weight
			if w <= 0 then
				continue
			end
			if lucky and rarity.Order >= 3 then
				w *= Config.LuckyWeightMultiplier
			end
			weights[name] = w
			total += w
		end
	end
	local pick = rng:NextNumber() * total
	for name, w in weights do
		pick -= w
		if pick <= 0 then
			local list = defsByRarity[name]
			return list[rng:NextInteger(1, #list)]
		end
	end
	local list = defsByRarity.Common
	return list[1]
end

local function newPart(props)
	local p = Instance.new("Part")
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = true
	p.CastShadow = true
	for k, v in props do
		p[k] = v
	end
	return p
end

local function weld(a, b)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

local function label(parent, text, color, size, order)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, 0, size)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.LayoutOrder = order
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Parent = t
	t.Parent = parent
	return t
end

-- Creates a Blobby model. The Body is anchored; other parts are welded to it.
function BlobbyFactory.Create(def, level, extra)
	extra = extra or {}
	level = level or 1
	local rarity = Config.Rarities[def.Rarity]
	local size = BlobbyFactory.SizeOf(def, level)

	local model = Instance.new("Model")
	model.Name = def.Id
	model:SetAttribute("BlobbyId", def.Id)

	local body = newPart({
		Name = "Body",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size, size, size),
		Color = rarity.Color,
		Material = rarity.Material,
		Transparency = rarity.Material == Enum.Material.Glass and 0.2 or 0,
		Anchored = true,
	})
	body.Parent = model
	model.PrimaryPart = body
	if rarity.Rainbow then
		CollectionService:AddTag(body, "RainbowBlobby")
	end

	-- Eyes face the body's front (-Z)
	for _, side in { -1, 1 } do
		local eye = newPart({
			Name = "Eye",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * size * 0.3,
			Color = Color3.new(1, 1, 1),
			Material = Enum.Material.SmoothPlastic,
			Massless = true,
		})
		eye.CFrame = body.CFrame * CFrame.new(side * size * 0.2, size * 0.15, -size * 0.38)
		eye.Parent = model
		weld(body, eye)

		local pupil = newPart({
			Name = "Pupil",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * size * 0.15,
			Color = Color3.new(0.05, 0.05, 0.05),
			Material = Enum.Material.SmoothPlastic,
			Massless = true,
		})
		pupil.CFrame = eye.CFrame * CFrame.new(0, 0, -size * 0.1)
		pupil.Parent = model
		weld(body, pupil)
	end

	-- Shine highlight, blush cheeks and a little mouth make them look like jelly toys
	local shine = newPart({
		Name = "Shine",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * size * 0.22,
		Color = Color3.new(1, 1, 1),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.25,
		Massless = true,
	})
	shine.CFrame = body.CFrame * CFrame.new(-size * 0.22, size * 0.32, -size * 0.25)
	shine.Parent = model
	weld(body, shine)
	for _, side in { -1, 1 } do
		local cheek = newPart({
			Name = "Cheek",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * size * 0.14,
			Color = Color3.fromRGB(255, 120, 160),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.2,
			Massless = true,
		})
		cheek.CFrame = body.CFrame * CFrame.new(side * size * 0.3, -size * 0.04, -size * 0.38)
		cheek.Parent = model
		weld(body, cheek)
	end
	local mouth = newPart({
		Name = "Mouth",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * size * 0.1,
		Color = Color3.fromRGB(60, 20, 30),
		Material = Enum.Material.SmoothPlastic,
		Massless = true,
	})
	mouth.CFrame = body.CFrame * CFrame.new(0, -size * 0.1, -size * 0.46)
	mouth.Parent = model
	weld(body, mouth)

	-- Rarer Blobbies glow and sparkle more
	if rarity.Order >= 3 then
		local glow = Instance.new("PointLight")
		glow.Color = rarity.Color
		glow.Range = size * 2 + 4
		glow.Brightness = rarity.Order >= 5 and 1.5 or 0.8
		glow.Shadows = false
		glow.Parent = body
	end
	if rarity.Order >= 4 then
		local fx = Instance.new("ParticleEmitter")
		fx.Name = "Sparkles"
		fx.Color = ColorSequence.new(rarity.Rainbow and Color3.fromRGB(255, 160, 255) or rarity.Color)
		fx.LightEmission = 1
		fx.Rate = (rarity.Order - 3) * 4
		fx.Lifetime = NumberRange.new(0.8, 1.6)
		fx.Speed = NumberRange.new(1, 3)
		fx.SpreadAngle = Vector2.new(180, 180)
		fx.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.12), NumberSequenceKeypoint.new(1, 0) })
		fx.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		fx.Parent = body
	end

	-- Crown for Legendary and above
	if rarity.Order >= 5 then
		local crown = newPart({
			Name = "Crown",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(size * 0.25, size * 0.5, size * 0.5),
			Color = Color3.fromRGB(255, 215, 0),
			Material = Enum.Material.Neon,
			Massless = true,
		})
		crown.CFrame = body.CFrame * CFrame.new(0, size * 0.55, 0) * CFrame.Angles(0, 0, math.rad(90))
		crown.Parent = model
		weld(body, crown)
	end

	-- Name tag
	local gui = Instance.new("BillboardGui")
	gui.Name = "Tag"
	gui.Size = UDim2.fromOffset(180, 110)
	gui.StudsOffset = Vector3.new(0, size / 2 + 2, 0)
	gui.MaxDistance = 90
	gui.Adornee = body
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = gui
	label(gui, def.Name, Color3.new(1, 1, 1), 24, 1)
	label(gui, def.Rarity, rarity.Rainbow and Color3.fromRGB(255, 120, 255) or rarity.Color, 18, 2)
	label(gui, Format.Cash(def.Income * BlobbyFactory.GrowthMult(level)) .. "/s", Color3.fromRGB(110, 255, 120), 20, 3)
	if level > 1 then
		local maxed = level >= Config.MaxLevel
		label(gui, maxed and "MAX SIZE" or ("Lv " .. level), maxed and Color3.fromRGB(255, 90, 90) or Color3.fromRGB(255, 230, 120), 18, 4)
	end
	if extra.Homesick then
		label(gui, "Homesick :(", Color3.fromRGB(140, 200, 255), 18, 5)
	elseif extra.Mood then
		label(gui, extra.Mood, extra.Mood == "Snitch" and Color3.fromRGB(255, 160, 90) or Color3.fromRGB(255, 150, 220), 18, 5)
	end
	gui.Parent = body

	return model
end

-- Animate Secret (rainbow) Blobbies
task.spawn(function()
	while true do
		local hue = (os.clock() * 0.25) % 1
		local color = Color3.fromHSV(hue, 0.75, 1)
		for _, part in CollectionService:GetTagged("RainbowBlobby") do
			part.Color = color
		end
		task.wait(0.1)
	end
end)

return BlobbyFactory
