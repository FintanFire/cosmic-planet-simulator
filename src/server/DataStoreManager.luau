--!strict
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local DataStoreManager = {}

local STORE_NAME = "CosmicPlanetSim_Meta_V1"
local store: GlobalDataStore? = nil
local warnedUnavailable = false

local function getStore(): GlobalDataStore?
	if store then
		return store
	end
	local ok, res = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok and res then
		store = res
		return store
	end
	if not warnedUnavailable then
		warnedUnavailable = true
		warn("[DataStoreManager] DataStore unavailable (enable Studio API Services for live Studio saves):", res)
	end
	return nil
end

local function playerKey(userId: number): string
	return "Player_" .. tostring(userId)
end

local function sanitizeCompanions(list: any): { any }?
	if type(list) ~= "table" or #list == 0 then
		return nil
	end
	local out = {}
	for i, d in ipairs(list) do
		if i > 50 then
			break
		end
		if type(d) == "table" and type(d.Uid) == "string" and type(d.Id) == "string" then
			table.insert(out, {
				Uid = d.Uid,
				Id = d.Id,
				Level = math.max(1, math.floor(tonumber(d.Level) or 1)),
				IsGolden = (d.IsGolden == true),
				Equipped = (d.Equipped == true),
			})
		end
	end
	if #out == 0 then
		return nil
	end
	return out
end

function DataStoreManager.SerializeState(state: { [string]: any }): { [string]: any }
	return {
		Version = 1,
		SavedAt = os.time(),
		Gems = math.max(0, math.floor(tonumber(state.Gems) or 0)),
		Minerals = math.max(0, math.floor((state.Resources and tonumber(state.Resources.Minerals)) or 0)),
		CosmicShards = math.max(0, math.floor(tonumber(state.CosmicShards) or 0)),
		Ascensions = math.max(0, math.floor(tonumber(state.Ascensions) or 0)),
		DroneSlotLevel = math.clamp(math.floor(tonumber(state.DroneSlotLevel) or 0), 0, 1),
		StarMastery = state.StarMastery or {},
		ShardUpgrades = state.ShardUpgrades or {},
		UnlockedStations = state.UnlockedStations or { Hub = true },
		UnlockedPlanetSkins = state.UnlockedPlanetSkins or { Terrestrial = true },
		SelectedBiome = (state.Look and state.Look.Biome) or "Terrestrial",
		ClaimedGroupReward = (state.ClaimedGroupReward == true),
		RedeemedCodes = state.RedeemedCodes or {},
		TutorialStep = tonumber(state.TutorialStep) or 1,
		TutorialCompleted = (state.TutorialCompleted == true),
		DailyStreak = tonumber(state.DailyStreak) or 0,
		LastDailyClaimDay = tonumber(state.LastDailyClaimDay) or 0,
		OwnedGamepasses = state.OwnedGamepasses or {},
		BestCombo = tonumber(state.BestCombo) or 0,
		TotalKills = tonumber(state.TotalKills) or 0,
		ShapesDestroyed = math.max(0, math.floor(tonumber(state.ShapesDestroyed) or 0)),
		ReviveTokens = math.max(0, math.floor(tonumber(state.ReviveTokens) or 0)),
		ClaimedMilestones = state.ClaimedMilestones or {},
		ActiveTitle = tostring(state.ActiveTitle or ""),
		BestLevel = math.max(1, tonumber(state.BestLevel) or tonumber(state.Level) or 1),
		BestScore = math.max(0, math.floor(tonumber(state.BestScore) or tonumber(state.TotalScore) or 0)),
		FreeSpins = tonumber(state.FreeSpins) or 1,
		Companions = sanitizeCompanions(state.Companions),
	}
end

function DataStoreManager.ApplyProfile(state: { [string]: any }, saved: { [string]: any }?)
	if type(saved) ~= "table" then
		return
	end
	if saved.Gems ~= nil then
		state.Gems = math.max(0, math.floor(tonumber(saved.Gems) or 0))
	end
	if saved.Minerals ~= nil and state.Resources then
		state.Resources.Minerals = math.max(0, math.floor(tonumber(saved.Minerals) or 0))
	end
	if saved.CosmicShards ~= nil then
		state.CosmicShards = math.max(0, math.floor(tonumber(saved.CosmicShards) or 0))
	end
	if saved.Ascensions ~= nil then
		state.Ascensions = math.max(0, math.floor(tonumber(saved.Ascensions) or 0))
	end
	if saved.DroneSlotLevel ~= nil then
		state.DroneSlotLevel = math.clamp(math.floor(tonumber(saved.DroneSlotLevel) or 0), 0, 1)
	end
	if saved.FreeSpins ~= nil then
		state.FreeSpins = math.max(0, math.floor(tonumber(saved.FreeSpins) or 1))
	end
	if saved.ShapesDestroyed ~= nil then
		state.ShapesDestroyed = math.max(0, math.floor(tonumber(saved.ShapesDestroyed) or 0))
	end
	if saved.ReviveTokens ~= nil then
		state.ReviveTokens = math.max(0, math.floor(tonumber(saved.ReviveTokens) or 0))
	end
	if type(saved.ClaimedMilestones) == "table" then
		state.ClaimedMilestones = saved.ClaimedMilestones
	end
	if type(saved.ActiveTitle) == "string" then
		state.ActiveTitle = saved.ActiveTitle
	end
	if type(saved.StarMastery) == "table" then
		state.StarMastery = saved.StarMastery
	end
	if type(saved.ShardUpgrades) == "table" then
		for k, v in pairs(saved.ShardUpgrades) do
			if state.ShardUpgrades then
				state.ShardUpgrades[k] = tonumber(v) or 0
			end
		end
	end
	if type(saved.UnlockedStations) == "table" then
		for k, v in pairs(saved.UnlockedStations) do
			if v == true and state.UnlockedStations then
				state.UnlockedStations[k] = true
			end
		end
	end
	if type(saved.UnlockedPlanetSkins) == "table" then
		for k, v in pairs(saved.UnlockedPlanetSkins) do
			if v == true and state.UnlockedPlanetSkins then
				state.UnlockedPlanetSkins[k] = true
			end
		end
	end
	if type(saved.RedeemedCodes) == "table" then
		state.RedeemedCodes = saved.RedeemedCodes
	end
	if saved.ClaimedGroupReward == true then
		state.ClaimedGroupReward = true
	end
	if saved.TutorialCompleted == true then
		state.TutorialCompleted = true
	end
	if saved.TutorialStep ~= nil then
		state.TutorialStep = math.max(1, math.floor(tonumber(saved.TutorialStep) or 1))
	end
	if saved.DailyStreak ~= nil then
		state.DailyStreak = math.max(0, math.floor(tonumber(saved.DailyStreak) or 0))
	end
	if saved.LastDailyClaimDay ~= nil then
		state.LastDailyClaimDay = math.max(0, math.floor(tonumber(saved.LastDailyClaimDay) or 0))
	end
	if type(saved.OwnedGamepasses) == "table" then
		state.OwnedGamepasses = saved.OwnedGamepasses
	end
	if saved.BestCombo ~= nil then
		state.BestCombo = math.max(0, math.floor(tonumber(saved.BestCombo) or 0))
	end
	if saved.TotalKills ~= nil then
		state.TotalKills = math.max(0, math.floor(tonumber(saved.TotalKills) or 0))
	end
	if saved.BestLevel ~= nil then
		state.BestLevel = math.max(1, math.floor(tonumber(saved.BestLevel) or 1))
	end
	if saved.BestScore ~= nil then
		state.BestScore = math.max(0, math.floor(tonumber(saved.BestScore) or 0))
	end
	local comps = sanitizeCompanions(saved.Companions)
	if comps and #comps > 0 then
		state.Companions = comps
	end
	if type(saved.SelectedBiome) == "string" then
		state._SavedBiome = saved.SelectedBiome
	end
end

function DataStoreManager.LoadProfile(player: Player): { [string]: any }?
	if player.UserId <= 0 then
		return nil
	end
	local ds = getStore()
	if not ds then
		return nil
	end
	for attempt = 1, 3 do
		local ok, data = pcall(function()
			return ds:GetAsync(playerKey(player.UserId))
		end)
		if ok then
			return (type(data) == "table") and (data :: { [string]: any }) or nil
		end
		if attempt < 3 then
			task.wait(0.6)
		end
	end
	return nil
end

function DataStoreManager.SaveProfile(player: Player, state: { [string]: any }): boolean
	if not player or player.UserId <= 0 or not state then
		return false
	end
	local ds = getStore()
	if not ds then
		return false
	end
	local payload = DataStoreManager.SerializeState(state)
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			ds:SetAsync(playerKey(player.UserId), payload)
		end)
		if ok then
			return true
		end
		if attempt == 3 and not RunService:IsStudio() then
			warn("[DataStoreManager] Failed save for", player.UserId, err)
		else
			task.wait(0.5)
		end
	end
	return false
end

function DataStoreManager.BindAutoSave(playerStatesRef: { [Player]: any })
	task.spawn(function()
		while true do
			task.wait(90)
			for plr, st in pairs(playerStatesRef) do
				if plr.Parent == Players and plr.UserId > 0 then
					DataStoreManager.SaveProfile(plr, st)
				end
			end
		end
	end)

	game:BindToClose(function()
		for plr, st in pairs(playerStatesRef) do
			if plr.UserId > 0 then
				DataStoreManager.SaveProfile(plr, st)
			end
		end
	end)
end

return DataStoreManager
