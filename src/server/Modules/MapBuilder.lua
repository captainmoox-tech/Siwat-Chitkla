-- Builds the whole map from code: ground, conveyor, and 8 player bases.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local MapBuilder = {}

local BASE_COLORS = {
	Color3.fromRGB(255, 120, 120),
	Color3.fromRGB(120, 180, 255),
	Color3.fromRGB(140, 230, 140),
	Color3.fromRGB(255, 210, 110),
	Color3.fromRGB(200, 140, 255),
	Color3.fromRGB(255, 160, 220),
	Color3.fromRGB(120, 230, 220),
	Color3.fromRGB(255, 170, 100),
}

local CONVEYOR_LENGTH = 280
local CONVEYOR_WIDTH = 12
local FLOOR_SIZE = Vector3.new(64, 1, 44)
local BASE_X = { -120, -40, 40, 120 }
local BASE_Z = 75

local function part(props, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function billboard(adornee, text, offsetY, sizeX, sizeY)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(sizeX or 260, sizeY or 60)
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.MaxDistance = 150
	gui.Adornee = adornee
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Text = text
	local s = Instance.new("UIStroke")
	s.Thickness = 3
	s.Parent = t
	t.Parent = gui
	gui.Parent = adornee
	return t
end

local function light(parent, color, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness or 1
	l.Shadows = false
	l.Parent = parent
	return l
end

local function sparkles(parent, color, rate)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.8
	e.Rate = rate
	e.Lifetime = NumberRange.new(1, 2)
	e.Speed = NumberRange.new(1, 3)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = parent
	return e
end

local function decor(props, parent)
	props.CanCollide = props.CanCollide or false
	props.CanQuery = false
	props.CanTouch = false
	return part(props, parent)
end

local function buildBase(index, x, zSign, parent)
	local folder = Instance.new("Folder")
	folder.Name = "Base" .. index
	folder.Parent = parent

	local color = BASE_COLORS[index]
	-- Floor faces the conveyor. Local -Z points toward the conveyor (the entrance).
	local center = Vector3.new(x, 0.5, BASE_Z * zSign)
	local floorCFrame = CFrame.lookAt(center, Vector3.new(x, 0.5, 0))

	local floor = part({
		Name = "Floor",
		Size = FLOOR_SIZE,
		CFrame = floorCFrame,
		Color = color:Lerp(Color3.new(1, 1, 1), 0.45),
		Material = Enum.Material.SmoothPlastic,
	}, folder)

	-- Glowing border around the floor
	for _, edge in {
		{ Vector3.new(FLOOR_SIZE.X + 1, 0.3, 1), CFrame.new(0, 0.55, -FLOOR_SIZE.Z / 2) },
		{ Vector3.new(FLOOR_SIZE.X + 1, 0.3, 1), CFrame.new(0, 0.55, FLOOR_SIZE.Z / 2) },
		{ Vector3.new(1, 0.3, FLOOR_SIZE.Z + 1), CFrame.new(-FLOOR_SIZE.X / 2, 0.55, 0) },
		{ Vector3.new(1, 0.3, FLOOR_SIZE.Z + 1), CFrame.new(FLOOR_SIZE.X / 2, 0.55, 0) },
	} do
		decor({ Name = "Trim", Size = edge[1], CFrame = floorCFrame * edge[2], Color = color, Material = Enum.Material.Neon }, folder)
	end

	-- Back and side walls (entrance stays open toward the conveyor)
	local wallH = 8
	part({
		Name = "BackWall",
		Size = Vector3.new(FLOOR_SIZE.X, wallH, 1),
		CFrame = floorCFrame * CFrame.new(0, wallH / 2, FLOOR_SIZE.Z / 2),
		Color = color:Lerp(Color3.new(0, 0, 0), 0.25),
		Material = Enum.Material.SmoothPlastic,
	}, folder)
	for _, side in { -1, 1 } do
		part({
			Name = "SideWall",
			Size = Vector3.new(1, wallH, FLOOR_SIZE.Z),
			CFrame = floorCFrame * CFrame.new(side * FLOOR_SIZE.X / 2, wallH / 2, 0),
			Color = color:Lerp(Color3.new(0, 0, 0), 0.25),
			Material = Enum.Material.SmoothPlastic,
		}, folder)
	end

	-- Candy-striped corner pillars with glowing orbs
	for _, corner in { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) } do
		local base = floorCFrame * CFrame.new(corner.X * FLOOR_SIZE.X / 2, 0, corner.Y * FLOOR_SIZE.Z / 2)
		for seg = 0, 4 do
			decor({
				Name = "Pillar",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(2, 2.4, 2.4),
				CFrame = base * CFrame.new(0, 1 + seg * 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
				Color = seg % 2 == 0 and Color3.new(1, 1, 1) or color,
				Material = Enum.Material.SmoothPlastic,
				CanCollide = true,
			}, folder)
		end
		local orb = decor({
			Name = "Orb",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(3, 3, 3),
			CFrame = base * CFrame.new(0, 11.5, 0),
			Color = color,
			Material = Enum.Material.Neon,
		}, folder)
		light(orb, color, 18, 1.2)
	end

	decor({
		Name = "WallCap",
		Size = Vector3.new(FLOOR_SIZE.X + 1, 0.8, 1.6),
		CFrame = floorCFrame * CFrame.new(0, wallH + 0.4, FLOOR_SIZE.Z / 2),
		Color = color,
		Material = Enum.Material.Neon,
	}, folder)
	for _, side in { -1, 1 } do
		decor({
			Name = "WallCap",
			Size = Vector3.new(1.6, 0.8, FLOOR_SIZE.Z + 1),
			CFrame = floorCFrame * CFrame.new(side * FLOOR_SIZE.X / 2, wallH + 0.4, 0),
			Color = color,
			Material = Enum.Material.Neon,
		}, folder)
	end

	-- Pads: rows of 5. Rows 1-2 are standard, row 3 needs the Extra Slots pass.
	local padsFolder = Instance.new("Folder")
	padsFolder.Name = "Pads"
	padsFolder.Parent = folder
	local pads = {}
	local total = Config.BasePads + Config.ExtraPads
	for i = 1, total do
		local row = math.ceil(i / 5)
		local col = (i - 1) % 5 + 1
		local localX = (col - 3) * 11
		local localZ = -4 + (row - 1) * 10
		local pad = part({
			Name = "Pad" .. i,
			Size = Vector3.new(8, 0.4, 8),
			CFrame = floorCFrame * CFrame.new(localX, 0.7, localZ),
			Color = Color3.fromRGB(245, 245, 245),
			Material = Enum.Material.SmoothPlastic,
		}, padsFolder)
		pad:SetAttribute("PadIndex", i)
		decor({
			Name = "PadRim",
			Size = Vector3.new(9, 0.3, 9),
			CFrame = floorCFrame * CFrame.new(localX, 0.6, localZ),
			Color = color,
			Material = Enum.Material.Neon,
		}, padsFolder)
		pads[i] = pad
	end

	-- Lock button near the entrance
	local lockButton = part({
		Name = "LockButton",
		Size = Vector3.new(4, 1.5, 4),
		CFrame = floorCFrame * CFrame.new(FLOOR_SIZE.X / 2 - 5, 1.25, -FLOOR_SIZE.Z / 2 + 5),
		Color = Color3.fromRGB(255, 70, 70),
		Material = Enum.Material.Neon,
	}, folder)
	local lockText = billboard(lockButton, "LOCK BASE", 4, 200, 50)
	local lockPrompt = Instance.new("ProximityPrompt")
	lockPrompt.Name = "LockPrompt"
	lockPrompt.ActionText = "Lock Base"
	lockPrompt.ObjectText = "Blocks thieves"
	lockPrompt.HoldDuration = 0.3
	lockPrompt.MaxActivationDistance = 10
	lockPrompt.RequiresLineOfSight = false
	lockPrompt:SetAttribute("Role", "Lock")
	lockPrompt:SetAttribute("OwnerUserId", 0)
	lockPrompt.Parent = lockButton

	-- Sign
	local signPost = part({
		Name = "Sign",
		Size = Vector3.new(16, 4, 1),
		CFrame = floorCFrame * CFrame.new(0, wallH + 2, FLOOR_SIZE.Z / 2),
		Color = color:Lerp(Color3.new(0, 0, 0), 0.5),
		Material = Enum.Material.SmoothPlastic,
	}, folder)
	local signText = billboard(signPost, "Empty Base", 4, 320, 70)

	-- Force field shown while locked
	local barrier = part({
		Name = "Barrier",
		Size = Vector3.new(FLOOR_SIZE.X + 1, 20, FLOOR_SIZE.Z + 1),
		CFrame = floorCFrame * CFrame.new(0, 10, 0),
		Color = Color3.fromRGB(255, 60, 60),
		Material = Enum.Material.ForceField,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	}, folder)

	local blobbyFolder = Instance.new("Folder")
	blobbyFolder.Name = "Blobbies"
	blobbyFolder.Parent = folder

	return {
		Index = index,
		Folder = folder,
		BlobbyFolder = blobbyFolder,
		Floor = floor,
		Pads = pads,
		LockButton = lockButton,
		LockPrompt = lockPrompt,
		LockText = lockText,
		SignText = signText,
		Barrier = barrier,
		SpawnCFrame = floorCFrame * CFrame.new(0, 4, -FLOOR_SIZE.Z / 2 + 6),
		EntranceCFrame = floorCFrame * CFrame.new(0, 4, -FLOOR_SIZE.Z / 2 - 8),
		Owner = nil,
		LockedUntil = 0,
		CooldownUntil = 0,
		PadModels = {},
	}
end

local CANDY = {
	Color3.fromRGB(255, 120, 180),
	Color3.fromRGB(120, 200, 255),
	Color3.fromRGB(255, 220, 90),
	Color3.fromRGB(170, 130, 255),
	Color3.fromRGB(120, 235, 170),
	Color3.fromRGB(255, 160, 100),
}

local function setupLighting()
	Lighting.ClockTime = 15.5
	Lighting.Brightness = 3
	Lighting.Ambient = Color3.fromRGB(90, 80, 110)
	Lighting.OutdoorAmbient = Color3.fromRGB(170, 160, 190)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.GlobalShadows = true
	for _, child in Lighting:GetChildren() do
		if child:IsA("PostEffect") or child:IsA("Atmosphere") then
			child:Destroy()
		end
	end
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.25
	atmosphere.Offset = 0.1
	atmosphere.Color = Color3.fromRGB(255, 215, 240)
	atmosphere.Decay = Color3.fromRGB(190, 150, 255)
	atmosphere.Glare = 0.3
	atmosphere.Haze = 1
	atmosphere.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.35
	bloom.Size = 24
	bloom.Threshold = 1.7
	bloom.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Saturation = 0.18
	cc.Contrast = 0.08
	cc.TintColor = Color3.fromRGB(255, 248, 252)
	cc.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.05
	rays.Spread = 0.6
	rays.Parent = Lighting
end

-- Keep decorations out of the play areas
local function isFree(x, z)
	return math.abs(x) > 168 or math.abs(z) > 108
end

local function lollipop(pos, rng, parent)
	local h = rng:NextNumber(10, 18)
	local color = CANDY[rng:NextInteger(1, #CANDY)]
	decor({
		Name = "Stick",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h, 1.2, 1.2),
		CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 250, 245),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
	}, parent)
	local r = rng:NextNumber(7, 11)
	local candy = decor({
		Name = "Candy",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.6, r, r),
		CFrame = CFrame.new(pos + Vector3.new(0, h + r / 2 - 1, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
		Color = color,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = true,
	}, parent)
	decor({
		Name = "Swirl",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.8, r * 0.55, r * 0.55),
		CFrame = candy.CFrame,
		Color = Color3.new(1, 1, 1),
		Material = Enum.Material.SmoothPlastic,
	}, parent)
end

local function gumdrop(pos, rng, parent)
	local r = rng:NextNumber(5, 10)
	decor({
		Name = "Gumdrop",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * r,
		Position = pos + Vector3.new(0, r * 0.2, 0),
		Color = CANDY[rng:NextInteger(1, #CANDY)],
		Material = Enum.Material.Glass,
		Transparency = 0.15,
		CanCollide = true,
	}, parent)
end

local function cloud(pos, rng, parent)
	for i = 1, 4 do
		local r = rng:NextNumber(14, 24)
		decor({
			Name = "Cloud",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * r,
			Position = pos + Vector3.new((i - 2.5) * 10, rng:NextNumber(-2, 3), rng:NextNumber(-5, 5)),
			Color = Color3.fromRGB(255, 250, 255),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.1,
			CastShadow = false,
		}, parent)
	end
end

local function decorate(parent)
	local folder = Instance.new("Folder")
	folder.Name = "Decor"
	folder.Parent = parent
	local rng = Random.new(7)
	local placed = 0
	local tries = 0
	while placed < 46 and tries < 2000 do
		tries += 1
		local x, z = rng:NextNumber(-212, 212), rng:NextNumber(-142, 142)
		if isFree(x, z) then
			placed += 1
			if placed % 3 == 0 then
				gumdrop(Vector3.new(x, 0, z), rng, folder)
			else
				lollipop(Vector3.new(x, 0, z), rng, folder)
			end
		end
	end
	for _ = 1, 10 do
		cloud(Vector3.new(rng:NextNumber(-200, 200), rng:NextNumber(70, 100), rng:NextNumber(-150, 150)), rng, folder)
	end

	-- Walkways between the conveyor and the bases
	for _, z in { -42, 42 } do
		decor({
			Name = "Walkway",
			Size = Vector3.new(330, 0.2, 14),
			Position = Vector3.new(0, 0.1, z),
			Color = Color3.fromRGB(255, 225, 240),
			Material = Enum.Material.SmoothPlastic,
		}, folder)
	end

	-- Rainbow fence + invisible walls around the world
	local fenceColors = { CANDY[1], CANDY[3], CANDY[5], CANDY[2], CANDY[4] }
	local n = 0
	for x = -216, 216, 18 do
		for _, z in { -146, 146 } do
			n += 1
			decor({ Name = "Post", Size = Vector3.new(2, 6, 2), Position = Vector3.new(x, 3, z), Color = fenceColors[n % 5 + 1], Material = Enum.Material.SmoothPlastic, CanCollide = true }, folder)
		end
	end
	for z = -128, 128, 18 do
		for _, x in { -216, 216 } do
			n += 1
			decor({ Name = "Post", Size = Vector3.new(2, 6, 2), Position = Vector3.new(x, 3, z), Color = fenceColors[n % 5 + 1], Material = Enum.Material.SmoothPlastic, CanCollide = true }, folder)
		end
	end
	for _, wall in {
		{ Vector3.new(440, 60, 2), Vector3.new(0, 30, -149) },
		{ Vector3.new(440, 60, 2), Vector3.new(0, 30, 149) },
		{ Vector3.new(2, 60, 300), Vector3.new(-219, 30, 0) },
		{ Vector3.new(2, 60, 300), Vector3.new(219, 30, 0) },
	} do
		part({ Name = "Boundary", Size = wall[1], Position = wall[2], Transparency = 1, CanQuery = false, CastShadow = false }, folder)
	end
end

local function decorateConveyor(parent)
	-- Glowing chevrons on the belt show the direction
	for x = -CONVEYOR_LENGTH / 2 + 14, CONVEYOR_LENGTH / 2 - 10, 14 do
		for _, side in { -1, 1 } do
			decor({
				Name = "Chevron",
				Size = Vector3.new(0.6, 0.1, 5),
				CFrame = CFrame.new(x, 1.02, side * 1.6) * CFrame.Angles(0, math.rad(-side * 35), 0),
				Color = Color3.fromRGB(120, 230, 255),
				Material = Enum.Material.Neon,
			}, parent)
		end
	end
	-- Neon strips on the rails
	for _, side in { -1, 1 } do
		decor({
			Name = "RailGlow",
			Size = Vector3.new(CONVEYOR_LENGTH, 0.3, 0.5),
			Position = Vector3.new(0, 2.1, side * (CONVEYOR_WIDTH / 2 + 0.5)),
			Color = Color3.fromRGB(255, 120, 200),
			Material = Enum.Material.Neon,
		}, parent)
	end
	-- Candy-cane shop arch at the start of the belt
	local archX = -CONVEYOR_LENGTH / 2 + 4
	for _, side in { -1, 1 } do
		for seg = 0, 6 do
			decor({
				Name = "Cane",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(2.4, 3, 3),
				CFrame = CFrame.new(archX, 1.2 + seg * 2.4, side * (CONVEYOR_WIDTH / 2 + 3)) * CFrame.Angles(0, 0, math.rad(90)),
				Color = seg % 2 == 0 and Color3.fromRGB(255, 70, 90) or Color3.new(1, 1, 1),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = true,
			}, parent)
		end
	end
	local top = decor({
		Name = "ArchTop",
		Size = Vector3.new(3, 3, CONVEYOR_WIDTH + 9),
		Position = Vector3.new(archX, 18, 0),
		Color = Color3.fromRGB(255, 120, 200),
		Material = Enum.Material.Neon,
	}, parent)
	billboard(top, "BLOBBY SHOP", 5, 360, 70)
end

function MapBuilder.Build()
	local folder = Instance.new("Folder")
	folder.Name = "Map"
	folder.Parent = workspace

	-- Remove the default baseplate if the place has one
	local old = workspace:FindFirstChild("Baseplate")
	if old then
		old:Destroy()
	end

	part({
		Name = "Ground",
		Size = Vector3.new(440, 2, 300),
		Position = Vector3.new(0, -1, 0),
		Color = Color3.fromRGB(140, 220, 120),
		Material = Enum.Material.Grass,
	}, folder)

	-- Conveyor along the X axis
	local conveyor = part({
		Name = "Conveyor",
		Size = Vector3.new(CONVEYOR_LENGTH, 1, CONVEYOR_WIDTH),
		Position = Vector3.new(0, 0.5, 0),
		Color = Color3.fromRGB(45, 45, 55),
		Material = Enum.Material.DiamondPlate,
	}, folder)
	for _, side in { -1, 1 } do
		part({
			Name = "Rail",
			Size = Vector3.new(CONVEYOR_LENGTH, 1.5, 1),
			Position = Vector3.new(0, 1.25, side * (CONVEYOR_WIDTH / 2 + 0.5)),
			Color = Color3.fromRGB(255, 200, 40),
			Material = Enum.Material.SmoothPlastic,
		}, folder)
	end
	decorateConveyor(folder)
	decorate(folder)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "CenterSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.Position = Vector3.new(0, 0.5, 20)
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(255, 170, 215)
	spawn.Material = Enum.Material.Neon
	spawn.Parent = folder
	decor({
		Name = "Plaza",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, 24, 24),
		CFrame = CFrame.new(0, 0.15, 20) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 235, 245),
		Material = Enum.Material.SmoothPlastic,
	}, folder)

	-- Fusion Lab (across the conveyor from the spawn)
	local labCenter = Vector3.new(0, 0, -30)
	part({
		Name = "LabFloor",
		Size = Vector3.new(22, 1, 22),
		Position = labCenter + Vector3.new(0, 0.5, 0),
		Color = Color3.fromRGB(40, 40, 60),
		Material = Enum.Material.DiamondPlate,
	}, folder)
	local tank = part({
		Name = "FusionTank",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(12, 9, 9),
		CFrame = CFrame.new(labCenter + Vector3.new(0, 7, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(40, 230, 210),
		Material = Enum.Material.Glass,
		Transparency = 0.35,
	}, folder)
	for _, side in { -1, 1 } do
		part({
			Name = "Ring",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1, 10.5, 10.5),
			CFrame = CFrame.new(labCenter + Vector3.new(0, 7 + side * 6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 120, 255),
			Material = Enum.Material.Neon,
		}, folder)
	end
	billboard(tank, "FUSION LAB", 9, 300, 60)
	light(tank, Color3.fromRGB(80, 255, 230), 26, 2)
	local bubbles = sparkles(tank, Color3.fromRGB(150, 255, 240), 12)
	bubbles.Speed = NumberRange.new(2, 5)
	bubbles.Acceleration = Vector3.new(0, 4, 0)
	local fusionPrompt = Instance.new("ProximityPrompt")
	fusionPrompt.Name = "FusionPrompt"
	fusionPrompt.ActionText = "Open Fusion Lab"
	fusionPrompt.ObjectText = "Merge 2 Blobbies"
	fusionPrompt.HoldDuration = 0
	fusionPrompt.MaxActivationDistance = 14
	fusionPrompt.RequiresLineOfSight = false
	fusionPrompt.Parent = tank

	local eventFolder = Instance.new("Folder")
	eventFolder.Name = "EventBlobbies"
	eventFolder.Parent = folder

	local bases = {}
	local i = 0
	for _, zSign in { 1, -1 } do
		for _, x in BASE_X do
			i += 1
			bases[i] = buildBase(i, x, zSign, folder)
		end
	end

	setupLighting()

	local topY = conveyor.Position.Y + conveyor.Size.Y / 2
	return {
		Folder = folder,
		Bases = bases,
		FusionPrompt = fusionPrompt,
		EventFolder = eventFolder,
		ConveyorStart = Vector3.new(-CONVEYOR_LENGTH / 2 + 2, topY, 0),
		ConveyorEnd = Vector3.new(CONVEYOR_LENGTH / 2 - 2, topY, 0),
	}
end

return MapBuilder
