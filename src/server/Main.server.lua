-- Steal a Blobby: server entry point
local Modules = script.Parent:WaitForChild("Modules")

local MapBuilder = require(Modules.MapBuilder)
local GameService = require(Modules.GameService)
local MonetizationService = require(Modules.MonetizationService)

local map = MapBuilder.Build()
MonetizationService.Init(GameService)
GameService.Start(map)
