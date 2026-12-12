-- Thin, crash-proof wrapper around AnalyticsService.
-- Results show in Creator Hub > Analytics (Onboarding funnel, Economy, Custom events).
local AnalyticsService = game:GetService("AnalyticsService")

local Analytics = {}

local ONBOARDING = {
	"Joined",
	"First Blobby bought",
	"First steal",
	"First fusion",
	"First rebirth",
}

local function safe(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		warn("[Analytics] " .. tostring(err))
	end
end

-- data.Onb remembers which steps this player already reached, so each is logged once.
function Analytics.Step(player, data, step)
	if not data then
		return
	end
	data.Onb = type(data.Onb) == "table" and data.Onb or {}
	local key = tostring(step)
	if data.Onb[key] then
		return
	end
	-- Steps must be reached in order for the funnel to be meaningful; log missing earlier ones too.
	for s = 1, step do
		local k = tostring(s)
		if not data.Onb[k] then
			data.Onb[k] = true
			safe(function()
				AnalyticsService:LogOnboardingFunnelStepEvent(player, s, ONBOARDING[s])
			end)
		end
	end
end

-- flow: "Source" (cash earned) or "Sink" (cash spent)
function Analytics.Cash(player, flow, amount, endingBalance, transactionType, sku)
	if amount <= 0 then
		return
	end
	safe(function()
		AnalyticsService:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType[flow],
			"Cash",
			math.floor(amount),
			math.floor(endingBalance),
			transactionType,
			sku
		)
	end)
end

function Analytics.Event(player, name, value)
	safe(function()
		AnalyticsService:LogCustomEvent(player, name, value or 1)
	end)
end

return Analytics
