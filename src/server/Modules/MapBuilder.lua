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
	t.Font = Enum.Font.GothamBlack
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
		Color = color,
		Material = Enum.Material.SmoothPlastic,
	}, folder)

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
		Color = Color3.fromRGB(40, 40, 50),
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
		Color = Color3.fromRGB(110, 200, 90),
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
	-- Entry tunnel arch
	part({
		Name = "Tunnel",
		Size = Vector3.new(8, 14, CONVEYOR_WIDTH + 6),
		Position = Vector3.new(-CONVEYOR_LENGTH / 2 + 4, 7, 0),
		Color = Color3.fromRGB(140, 80, 255),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.2,
		CanCollide = false,
	}, folder)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "CenterSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.Position = Vector3.new(0, 0.5, 20)
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(255, 255, 255)
	spawn.Parent = folder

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

	-- Bright, cheerful lighting
	Lighting.ClockTime = 14
	Lighting.Brightness = 2.5
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 160)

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
