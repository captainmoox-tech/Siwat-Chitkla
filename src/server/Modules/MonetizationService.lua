-- Game passes and developer products (Robux purchases).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local MonetizationService = {}

local productKeyById = {}
for key, id in Config.Products do
	if id ~= 0 then
		productKeyById[id] = key
	end
end

local function grantProduct(GameService, player, key)
	if key == "Shield" then
		GameService.ApplyShield(player)
	elseif key == "GoldenBoost" then
		GameService.StartGoldenBoost(player)
	elseif key == "CashPack" then
		local income = player:GetAttribute("Income") or 0
		local amount = math.max(10000, math.floor(income * 600))
		GameService.AddCash(player, amount)
		GameService.Notify(player, "+" .. Format.Cash(amount) .. "!", "good")
	else
		error("Unknown product " .. tostring(key))
	end
end

function MonetizationService.Init(GameService)
	GameService.PassChecker = function(player)
		local owned = {}
		for key, id in Config.GamePasses do
			if id ~= 0 then
				local ok, has = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
				end)
				owned[key] = ok and has or false
			end
		end
		return owned
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		for key, id in Config.GamePasses do
			if id == passId then
				GameService.SetPass(player, key, true)
				Analytics.Event(player, "Pass_" .. key, 1)
				GameService.Notify(player, "Thanks for buying " .. key .. "!", "good")
			end
		end
	end)

	MarketplaceService.ProcessReceipt = function(receipt)
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		if not player or not DataService.Get(player) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if DataService.HasReceipt(player, receipt.PurchaseId) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		local key = productKeyById[receipt.ProductId]
		if not key then
			warn("[Monetization] Unknown product id " .. tostring(receipt.ProductId))
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local ok, err = pcall(grantProduct, GameService, player, key)
		if not ok then
			warn("[Monetization] Grant failed: " .. tostring(err))
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		Analytics.Event(player, "Product_" .. key, receipt.CurrencySpent or 0)
		DataService.AddReceipt(player, receipt.PurchaseId)
		DataService.Save(player)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
end

return MonetizationService
