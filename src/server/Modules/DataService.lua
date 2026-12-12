-- Loads and saves each player's progress with DataStores.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local DataService = {}

local STORE_NAME = "StealABlobby_Data_v1"
local AUTOSAVE_SECONDS = 90
local MAX_RECEIPTS = 50

local store
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[DataService] DataStores unavailable: " .. tostring(result))
	end
end

local profiles = {} -- [Player] = data
local saveDisabled = {} -- [Player] = true when the load failed (never overwrite real data)

local function defaultData()
	return {
		Cash = Config.StartCash,
		Rebirths = 0,
		Pads = {}, -- ["1"] = "Jellito"
		Receipts = {},
		TotalSteals = 0,
		Discovered = {}, -- ["Jellito"] = true
	}
end

local function keyFor(player)
	return "u_" .. player.UserId
end

function DataService.Load(player)
	local data = defaultData()
	if not store then
		saveDisabled[player] = true
		profiles[player] = data
		return data, false
	end

	local ok, stored
	for attempt = 1, 3 do
		ok, stored = pcall(function()
			return store:GetAsync(keyFor(player))
		end)
		if ok then
			break
		end
		task.wait(attempt)
	end

	if not ok then
		warn("[DataService] Load failed for " .. player.Name .. ": " .. tostring(stored))
		saveDisabled[player] = true
	elseif type(stored) == "table" then
		for k, v in stored do
			data[k] = v
		end
	end

	profiles[player] = data
	return data, ok
end

function DataService.Get(player)
	return profiles[player]
end

function DataService.All()
	return profiles
end

function DataService.AddReceipt(player, purchaseId)
	local data = profiles[player]
	if not data then
		return
	end
	table.insert(data.Receipts, purchaseId)
	while #data.Receipts > MAX_RECEIPTS do
		table.remove(data.Receipts, 1)
	end
end

function DataService.HasReceipt(player, purchaseId)
	local data = profiles[player]
	return data ~= nil and table.find(data.Receipts, purchaseId) ~= nil
end

function DataService.Save(player)
	local data = profiles[player]
	if not data or saveDisabled[player] or not store then
		return false
	end
	data.Cash = math.floor(data.Cash)
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			store:SetAsync(keyFor(player), data, { player.UserId })
		end)
		if ok then
			return true
		end
		warn("[DataService] Save failed for " .. player.Name .. " (try " .. attempt .. "): " .. tostring(err))
		task.wait(attempt)
	end
	return false
end

function DataService.Release(player)
	DataService.Save(player)
	profiles[player] = nil
	saveDisabled[player] = nil
end

function DataService.IsSaving(player)
	return not saveDisabled[player]
end

-- Autosave
task.spawn(function()
	while true do
		task.wait(AUTOSAVE_SECONDS)
		for player in profiles do
			task.spawn(DataService.Save, player)
		end
	end
end)

-- Save everyone when the server shuts down
game:BindToClose(function()
	-- Let gameplay hand back anything in flight (carried / runaway Blobbies) first
	if DataService.BeforeClose then
		pcall(DataService.BeforeClose)
	end
	local pending = 0
	for _, player in Players:GetPlayers() do
		if profiles[player] then
			pending += 1
			task.spawn(function()
				DataService.Save(player)
				pending -= 1
			end)
		end
	end
	local started = os.clock()
	while pending > 0 and os.clock() - started < 25 do
		task.wait(0.1)
	end
end)

return DataService
