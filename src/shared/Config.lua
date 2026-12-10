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
	LuckySpawn = 0, -- 5 minutes of boosted rare spawns for the whole server
	CashPack = 0, -- 10 minutes of your income (at least $10K)
}

-- What the shop shows. SuggestedRobux is only a note for you when you
-- set prices in Creator Hub; the real price comes from Roblox.
Config.ShopItems = {
	{ Kind = "Pass", Key = "VIP", Title = "VIP", Desc = "2x cash forever", SuggestedRobux = 199 },
	{ Kind = "Pass", Key = "ExtraSlots", Title = "+5 Base Slots", Desc = "Hold 15 Blobbies instead of 10", SuggestedRobux = 149 },
	{ Kind = "Pass", Key = "Speed", Title = "Speedy Shoes", Desc = "Run 50% faster (great for stealing)", SuggestedRobux = 99 },
	{ Kind = "Product", Key = "Shield", Title = "Instant Shield", Desc = "Lock your base for 2 minutes, right now", SuggestedRobux = 29 },
	{ Kind = "Product", Key = "LuckySpawn", Title = "Lucky Rainbow", Desc = "Rare Blobbies spawn 8x more for everyone, 5 min", SuggestedRobux = 79 },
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
Config.LuckyDuration = 300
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
}

return Config
