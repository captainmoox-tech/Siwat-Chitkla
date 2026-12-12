-- Steal a Blobby: game settings
-- Change numbers here to balance the game. Server and client both read this file.

local Config = {}

---------------------------------------------------------------------
-- MONETIZATION IDS (fill these in after creating them in Creator Hub)
-- Leave as 0 until created. A 0 means "not set up yet" and the shop
-- shows that item as unavailable.
---------------------------------------------------------------------
Config.GamePasses = {
	VIP = 0, -- 2x cash forever
	Speed = 0, -- faster walking
	ExtraSlots = 0, -- +5 pads in your base
}

Config.Products = {
	Shield = 0, -- instant 2-minute base lock (ignores cooldown)
	GoldenBoost = 0, -- 5 minutes of 2x cash for the whole server
	CashPack = 0, -- 10 minutes of your income (at least $10K)
}

-- What the shop shows. SuggestedRobux is only a note for you when you
-- set prices in Creator Hub; the real price comes from Roblox.
Config.ShopItems = {
	{ Kind = "Pass", Key = "VIP", Title = "VIP", Desc = "2x cash forever", SuggestedRobux = 199 },
	{ Kind = "Pass", Key = "ExtraSlots", Title = "+5 Base Slots", Desc = "Hold 15 Blobbies instead of 10", SuggestedRobux = 149 },
	{ Kind = "Pass", Key = "Speed", Title = "Speedy Shoes", Desc = "Run 50% faster (great for stealing)", SuggestedRobux = 99 },
	{ Kind = "Product", Key = "Shield", Title = "Instant Shield", Desc = "Lock your base for 2 minutes, right now", SuggestedRobux = 29 },
	{ Kind = "Product", Key = "GoldenBoost", Title = "Server Golden Hour", Desc = "2x cash for EVERYONE here for 5 minutes", SuggestedRobux = 79 },
	{ Kind = "Product", Key = "CashPack", Title = "Cash Pack", Desc = "Instantly get 10 minutes of income", SuggestedRobux = 49 },
}

---------------------------------------------------------------------
-- GAMEPLAY
---------------------------------------------------------------------
Config.StartCash = 100
Config.BasePads = 10
Config.ExtraPads = 5

Config.LockDuration = 60 -- seconds the free lock lasts
Config.LockCooldown = 60 -- seconds after a lock ends before you can lock again
Config.ShieldDuration = 120

Config.ConveyorSpawnInterval = 2.5
Config.ConveyorTravelTime = 28

Config.NormalWalkSpeed = 16
Config.SpeedPassWalkSpeed = 24
Config.CarryWalkSpeed = 12
Config.TagDistance = 7 -- owner gets the Blobby back by touching the thief

Config.SellRefund = 0.5
Config.RebirthBonus = 0.5 -- each rebirth adds +0.5x cash
Config.PremiumBonus = 1.1 -- Roblox Premium members earn 10% more
Config.GoldenBoostDuration = 300
Config.LuckyWeightMultiplier = 8

function Config.RebirthCost(rebirths)
	return math.floor(50000 * (rebirths + 1) ^ 2)
end

---------------------------------------------------------------------
-- RARITIES AND BLOBBIES
---------------------------------------------------------------------
Config.Rarities = {
	Common = { Order = 1, Weight = 55, Color = Color3.fromRGB(190, 190, 200), Material = Enum.Material.SmoothPlastic },
	Uncommon = { Order = 2, Weight = 25, Color = Color3.fromRGB(90, 210, 100), Material = Enum.Material.SmoothPlastic },
	Rare = { Order = 3, Weight = 12, Color = Color3.fromRGB(70, 140, 255), Material = Enum.Material.SmoothPlastic },
	Epic = { Order = 4, Weight = 5.5, Color = Color3.fromRGB(170, 80, 255), Material = Enum.Material.Glass },
	Legendary = { Order = 5, Weight = 2, Color = Color3.fromRGB(255, 200, 40), Material = Enum.Material.Neon },
	Mythic = { Order = 6, Weight = 0.45, Color = Color3.fromRGB(255, 60, 120), Material = Enum.Material.Neon },
	Secret = { Order = 7, Weight = 0.05, Color = Color3.fromRGB(255, 255, 255), Material = Enum.Material.Neon, Rainbow = true },
	-- Hybrids never spawn on the conveyor. They only come from the Fusion Lab.
	Hybrid = { Order = 6, Weight = 0, Color = Color3.fromRGB(40, 230, 210), Material = Enum.Material.Neon, Hybrid = true },
}

Config.Blobbies = {
	{ Id = "Jellito", Name = "Jellito", Rarity = "Common", Price = 25, Income = 1 },
	{ Id = "Blubbo", Name = "Blubbo", Rarity = "Common", Price = 50, Income = 2 },
	{ Id = "SquishySam", Name = "Squishy Sam", Rarity = "Common", Price = 90, Income = 3 },
	{ Id = "Wobblet", Name = "Wobblet", Rarity = "Uncommon", Price = 250, Income = 7 },
	{ Id = "GloopDog", Name = "Gloop Dog", Rarity = "Uncommon", Price = 400, Income = 10 },
	{ Id = "BouncyBoba", Name = "Bouncy Boba", Rarity = "Rare", Price = 1200, Income = 25 },
	{ Id = "SlimeoRomeo", Name = "Slimeo Romeo", Rarity = "Rare", Price = 2000, Income = 40 },
	{ Id = "CaptainJiggle", Name = "Captain Jiggle", Rarity = "Epic", Price = 6000, Income = 100 },
	{ Id = "DiscoDrip", Name = "Disco Drip", Rarity = "Epic", Price = 10000, Income = 160 },
	{ Id = "GelatoKing", Name = "Gelato King", Rarity = "Legendary", Price = 35000, Income = 450 },
	{ Id = "NinjaNubbin", Name = "Ninja Nubbin", Rarity = "Legendary", Price = 60000, Income = 700 },
	{ Id = "CosmoGoo", Name = "Cosmo Goo", Rarity = "Mythic", Price = 200000, Income = 2000 },
	{ Id = "LavaLump", Name = "Lava Lump", Rarity = "Mythic", Price = 350000, Income = 3200 },
	{ Id = "RainbowOverlord", Name = "Rainbow Overlord", Rarity = "Secret", Price = 1500000, Income = 12000 },

	-- Hybrids (Fusion Lab only)
	{ Id = "DoubleJelly", Name = "Double Jelly", Rarity = "Hybrid", Price = 400, Income = 9 },
	{ Id = "WobblePup", Name = "Wobble Pup", Rarity = "Hybrid", Price = 2000, Income = 38 },
	{ Id = "BobaJuliet", Name = "Boba Juliet", Rarity = "Hybrid", Price = 9000, Income = 150 },
	{ Id = "DiscoBoba", Name = "Disco Boba", Rarity = "Hybrid", Price = 16000, Income = 240 },
	{ Id = "ShadowCaptain", Name = "Shadow Captain", Rarity = "Hybrid", Price = 90000, Income = 1100 },
	{ Id = "MoltenSundae", Name = "Molten Sundae", Rarity = "Hybrid", Price = 600000, Income = 5500 },
	{ Id = "GalaxyOverlord", Name = "Galaxy Overlord", Rarity = "Hybrid", Price = 6000000, Income = 45000 },
}

-- Secret Fusion Lab recipes (order of A and B doesn't matter).
-- Any other pair always turns into the same Blobby one rarity higher
-- (fixed results, never random, so fusion is not a "paid random item").
Config.Fusions = {
	{ A = "Jellito", B = "Blubbo", Result = "DoubleJelly" },
	{ A = "GloopDog", B = "Wobblet", Result = "WobblePup" },
	{ A = "BouncyBoba", B = "SlimeoRomeo", Result = "BobaJuliet" },
	{ A = "DiscoDrip", B = "BouncyBoba", Result = "DiscoBoba" },
	{ A = "CaptainJiggle", B = "NinjaNubbin", Result = "ShadowCaptain" },
	{ A = "LavaLump", B = "GelatoKing", Result = "MoltenSundae" },
	{ A = "CosmoGoo", B = "RainbowOverlord", Result = "GalaxyOverlord" },
}
Config.FusionCostRate = 0.1 -- fusing costs 10% of both Blobbies' prices

---------------------------------------------------------------------
-- GROWING BLOBBIES
---------------------------------------------------------------------
Config.GrowInterval = 45 -- seconds per level while sitting in your base
Config.MaxLevel = 10
Config.GrowIncomePerLevel = 0.15 -- Lv10 earns 2.35x
Config.GrowSizePerLevel = 0.08 -- Lv10 is 1.72x bigger
Config.CarrySlowPerLevel = 0.5 -- big Blobbies slow thieves down
Config.MinCarrySpeed = 8

---------------------------------------------------------------------
-- FRIEND BOOST
---------------------------------------------------------------------
Config.FriendBonus = 0.25 -- +25% cash per friend in the server
Config.MaxFriendBonusCount = 4

---------------------------------------------------------------------
-- SERVER EVENTS
---------------------------------------------------------------------
Config.FirstEventDelay = 180
Config.EventInterval = 600
Config.EventWarning = 10
Config.Events = {
	JellyRain = { Title = "JELLY RAIN", Desc = "Free Blobbies are falling from the sky! Grab them!", Duration = 60 },
	GoldenHour = { Title = "GOLDEN HOUR", Desc = "Everyone earns 2x cash!", Duration = 90 },
	BlackoutHeist = { Title = "BLACKOUT HEIST", Desc = "All base locks are OFF! Raid everyone!", Duration = 60 },
}


-- "Blobbies have feelings": moods, homesickness and Goo Traps
Config.Moods = {
	{ Key = "Snitch", Chance = 0.2, Label = "Snitch" }, -- yells the thief's name to the whole server
	{ Key = "Clingy", Chance = 0.15, Label = "Clingy" }, -- may slip out of a thief's hands and waddle home
}
Config.ClingyGrace = 2 -- seconds before a Clingy Blobby can slip
Config.ClingySlipInterval = 2
Config.ClingySlipChance = 0.12
Config.HomesickDuration = 180 -- seconds a stolen Blobby misses its old owner
Config.HomesickTick = 20
Config.HomesickChance = 0.25 -- chance per tick to run away home
Config.HomesickWalkTime = 14 -- seconds to waddle home (anyone can grab it on the way)
Config.TrapCost = function(rebirths)
	return 2500 * (rebirths + 1)
end
Config.MaxTraps = 2
Config.GooSlowTime = 4

return Config
