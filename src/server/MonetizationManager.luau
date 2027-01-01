--!strict
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlanetConfig = require(Shared:WaitForChild("PlanetConfig"))

local MonetizationManager = {}

type MonetizationHooks = {
	GetState: (Player) -> { [string]: any }?,
	OnPurchaseGranted: (player: Player, state: { [string]: any }, msg: string, isGold: boolean?) -> (),
	SummonWorldBoss: () -> (),
	ActivateServerBoost: ((buyerName: string, seconds: number) -> ())?,
}

local activeHooks: MonetizationHooks? = nil
local processedReceipts: { [string]: boolean } = {}

function MonetizationManager.GetGamepassMultipliers(state: { [string]: any }): {
	XP: number,
	Loot: number,
	MaxHP: number,
	Speed: number,
	ExtraSlots: number,
	IsVIP: boolean,
	LuckyRoll: boolean,
	KeepLevel: boolean,
	HasPrismaticTrail: boolean,
	OverdriveChargeMult: number,
}
	local owned = state.OwnedGamepasses or {}
	local isVIP = (owned.VIPCommander == true)
	local extraSlots = ((owned.DroneSlot3 == true) and 1 or 0) + ((owned.DroneSlot4 == true) and 1 or 0)
	if owned.ExtraDroneSlots == true then
		extraSlots = 2
	end
	extraSlots = math.clamp(extraSlots, 0, 2)
	local hasAura = (owned.CosmicAuraPack == true)
	return {
		XP = (owned.DoubleXP == true) and 2.0 or 1.0,
		Loot = (owned.DoubleLoot == true) and 2.0 or 1.0,
		MaxHP = isVIP and 1.20 or 1.0,
		Speed = isVIP and 1.15 or 1.0,
		ExtraSlots = extraSlots,
		IsVIP = isVIP,
		LuckyRoll = (owned.FastHatchLuck == true),
		KeepLevel = (owned.KeepLevelPass == true),
		HasPrismaticTrail = hasAura,
		OverdriveChargeMult = 1.0 + (isVIP and 0.25 or 0) + (hasAura and 0.25 or 0),
	}
end

function MonetizationManager.CheckOwnedGamepasses(player: Player, state: { [string]: any })
	state.OwnedGamepasses = state.OwnedGamepasses or {}
	if player.UserId <= 0 then
		return
	end
	task.spawn(function()
		for passKey, spec in pairs(PlanetConfig.Gamepasses or {}) do
			if (spec.PassId or 0) > 0 and not state.OwnedGamepasses[passKey] then
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, spec.PassId)
				end)
				if ok and owns == true then
					state.OwnedGamepasses[passKey] = true
					if activeHooks then
						activeHooks.OnPurchaseGranted(player, state, "👑 Verified Gamepass: " .. spec.Name .. "!", true)
					end
				end
			end
		end
	end)
end

local function grantDevProduct(player: Player, state: { [string]: any }, productKey: string)
	local spec = PlanetConfig.DevProducts and PlanetConfig.DevProducts[productKey]
	if not spec then
		return
	end
	if (spec.RewardGems or 0) > 0 then
		state.Gems = (state.Gems or 0) + spec.RewardGems
	end
	if (spec.RewardSpins or 0) > 0 then
		state.FreeSpins = (state.FreeSpins or 0) + spec.RewardSpins
	end
	if (spec.RewardRevives or 0) > 0 then
		state.ReviveTokens = (state.ReviveTokens or 0) + spec.RewardRevives
	end
	if (spec.ServerBoostSeconds or 0) > 0 and activeHooks and activeHooks.ActivateServerBoost then
		activeHooks.ActivateServerBoost(player.DisplayName, spec.ServerBoostSeconds :: number)
	end
	if spec.SummonBoss and activeHooks and activeHooks.SummonWorldBoss then
		activeHooks.SummonWorldBoss()
	end
	if activeHooks then
		activeHooks.OnPurchaseGranted(player, state, "💎 THANK YOU! Activated " .. spec.Name .. "!", true)
	end
end

function MonetizationManager.HandleStoreRequest(player: Player, state: { [string]: any }, kind: string, itemId: string)
	if kind == "Gamepass" then
		local spec = PlanetConfig.Gamepasses and PlanetConfig.Gamepasses[itemId]
		if not spec then
			return
		end
		state.OwnedGamepasses = state.OwnedGamepasses or {}
		if state.OwnedGamepasses[itemId] == true then
			if activeHooks then
				activeHooks.OnPurchaseGranted(player, state, "✓ You already own " .. spec.Name .. "!", false)
			end
			return
		end
		if (spec.PassId or 0) > 0 then
			pcall(function()
				MarketplaceService:PromptGamePassPurchase(player, spec.PassId)
			end)
		elseif RunService:IsStudio() or PlanetConfig.IsAdminPlayer(player) then
			if activeHooks then
				activeHooks.OnPurchaseGranted(
					player,
					state,
					"⚠️ PassId is 0 for " .. spec.Name .. "! Create it in Creator Dashboard & paste its ID in PlanetConfig.luau.",
					false
				)
			end
		elseif activeHooks then
			activeHooks.OnPurchaseGranted(player, state, "🔒 " .. spec.Name .. " Gamepass coming soon!", false)
		end
	elseif kind == "Product" then
		local spec = PlanetConfig.DevProducts and PlanetConfig.DevProducts[itemId]
		if not spec then
			return
		end
		if (spec.ProductId or 0) > 0 then
			pcall(function()
				MarketplaceService:PromptProductPurchase(player, spec.ProductId)
			end)
		elseif RunService:IsStudio() or PlanetConfig.IsAdminPlayer(player) then
			if activeHooks then
				activeHooks.OnPurchaseGranted(
					player,
					state,
					"⚠️ ProductId is 0 for " .. spec.Name .. "! Create it in Creator Dashboard & paste its ID in PlanetConfig.luau.",
					false
				)
			end
		elseif activeHooks then
			activeHooks.OnPurchaseGranted(player, state, "🔒 " .. spec.Name .. " Store Product coming soon!", false)
		end
	end
end

function MonetizationManager.Init(hooks: MonetizationHooks)
	activeHooks = hooks

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, gamePassId: number, wasPurchased: boolean)
		if not wasPurchased then
			return
		end
		local st = hooks.GetState(player)
		if not st then
			return
		end
		st.OwnedGamepasses = st.OwnedGamepasses or {}
		for passKey, spec in pairs(PlanetConfig.Gamepasses or {}) do
			if spec.PassId == gamePassId then
				st.OwnedGamepasses[passKey] = true
				if passKey == "VIPCommander" then
					st.Gems = (st.Gems or 0) + 150
				end
				hooks.OnPurchaseGranted(player, st, "🎉 PURCHASED GAMEPASS: " .. spec.Name .. "!", true)
				break
			end
		end
	end)

	MarketplaceService.ProcessReceipt = function(receiptInfo: { [string]: any })
		local receiptKey = tostring(receiptInfo.PurchaseId)
		if processedReceipts[receiptKey] then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
		local st = player and hooks.GetState(player)
		if not player or not st then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		for prodKey, spec in pairs(PlanetConfig.DevProducts or {}) do
			if spec.ProductId == receiptInfo.ProductId then
				processedReceipts[receiptKey] = true
				grantDevProduct(player, st, prodKey)
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

return MonetizationManager
