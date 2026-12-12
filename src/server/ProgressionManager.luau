--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlanetConfig = require(Shared:WaitForChild("PlanetConfig"))

local ProgressionManager = {}

export type ActiveContract = {
	Slot: number,
	Id: string,
	Title: string,
	Desc: string,
	TrackKey: string,
	Progress: number,
	Goal: number,
	RewardXP: number,
	RewardMinerals: number,
	RewardGems: number,
	Tier: string,
	Completed: boolean,
}

function ProgressionManager.RollSingleContract(excludeIds: { [string]: boolean }, slotIndex: number): ActiveContract
	local pool = PlanetConfig.ContractPool or {}
	local candidates: { any } = {}
	for _, tmpl in ipairs(pool) do
		if not excludeIds[tmpl.Id] then
			table.insert(candidates, tmpl)
		end
	end
	if #candidates == 0 then
		candidates = pool
	end
	local pick = candidates[math.random(1, math.max(1, #candidates))]
	return {
		Slot = slotIndex,
		Id = pick.Id,
		Title = pick.Title,
		Desc = pick.Desc,
		TrackKey = pick.TrackKey,
		Progress = 0,
		Goal = pick.Goal,
		RewardXP = pick.RewardXP,
		RewardMinerals = pick.RewardMinerals,
		RewardGems = pick.RewardGems,
		Tier = pick.Tier,
		Completed = false,
	}
end

function ProgressionManager.RollThreeContracts(): { ActiveContract }
	local list: { ActiveContract } = {}
	local usedIds: { [string]: boolean } = {}
	local usedTracks: { [string]: boolean } = {}
	local pool = PlanetConfig.ContractPool or {}

	for slot = 1, 3 do
		local candidates: { any } = {}
		for _, tmpl in ipairs(pool) do
			if not usedIds[tmpl.Id] and not usedTracks[tmpl.TrackKey] then
				table.insert(candidates, tmpl)
			end
		end
		if #candidates == 0 then
			for _, tmpl in ipairs(pool) do
				if not usedIds[tmpl.Id] then
					table.insert(candidates, tmpl)
				end
			end
		end
		if #candidates == 0 then
			candidates = pool
		end
		local pick = candidates[math.random(1, math.max(1, #candidates))]
		usedIds[pick.Id] = true
		usedTracks[pick.TrackKey] = true
		table.insert(list, {
			Slot = slot,
			Id = pick.Id,
			Title = pick.Title,
			Desc = pick.Desc,
			TrackKey = pick.TrackKey,
			Progress = 0,
			Goal = pick.Goal,
			RewardXP = pick.RewardXP,
			RewardMinerals = pick.RewardMinerals,
			RewardGems = pick.RewardGems,
			Tier = pick.Tier,
			Completed = false,
		})
	end

	return list
end

function ProgressionManager.InitPlayerProgression(state: { [string]: any })
	state.TutorialStep = tonumber(state.TutorialStep) or 1
	if state.TutorialCompleted == nil then
		state.TutorialCompleted = false
	end
	state.TutorialMineCount = tonumber(state.TutorialMineCount) or 0

	if type(state.Contracts) ~= "table" or #state.Contracts < 3 then
		state.Contracts = ProgressionManager.RollThreeContracts()
	end

	if type(state.StarMastery) ~= "table" then
		state.StarMastery = {}
	end
	for _, key in ipairs(PlanetConfig.StarMasteryOrder or {}) do
		state.StarMastery[key] = tonumber(state.StarMastery[key]) or 0
	end

	state.ComboCount = 0
	state.BestCombo = tonumber(state.BestCombo) or 0
	state.LastComboTime = 0
	state.ComboMult = 1.0
	state.Killstreak = 0
	state.DailyStreak = tonumber(state.DailyStreak) or 0
	state.LastDailyClaimDay = tonumber(state.LastDailyClaimDay) or 0
	state.OwnedGamepasses = state.OwnedGamepasses or {}
	state.TotalKills = tonumber(state.TotalKills) or 0
end

function ProgressionManager.RegisterComboHit(state: { [string]: any }, now: number): number
	local lastT = tonumber(state.LastComboTime) or 0
	if (now - lastT) <= 5.5 then
		state.ComboCount = math.min(20, (tonumber(state.ComboCount) or 0) + 1)
	else
		state.ComboCount = 1
	end
	state.LastComboTime = now
	if state.ComboCount > (tonumber(state.BestCombo) or 0) then
		state.BestCombo = state.ComboCount
	end
	local mult = math.min(2.0, 1.0 + math.max(0, state.ComboCount - 1) * 0.1)
	state.ComboMult = math.floor(mult * 100 + 0.5) / 100
	return state.ComboCount
end

function ProgressionManager.DecayCombo(state: { [string]: any }, now: number): boolean
	local cnt = tonumber(state.ComboCount) or 0
	if cnt <= 0 then
		return false
	end
	local lastT = tonumber(state.LastComboTime) or 0
	if (now - lastT) > 5.6 then
		state.ComboCount = 0
		state.ComboMult = 1.0
		return true
	end
	return false
end

function ProgressionManager.RecordContractProgress(state: { [string]: any }, trackKey: string, valueOrDelta: number, isHighestValue: boolean?): { string }
	local newlyCompleted: { string } = {}
	local contracts = state.Contracts
	if type(contracts) ~= "table" then
		return newlyCompleted
	end
	for _, c in ipairs(contracts) do
		if c.TrackKey == trackKey and not c.Completed then
			if isHighestValue then
				if valueOrDelta > c.Progress then
					c.Progress = math.min(c.Goal, math.floor(valueOrDelta))
				end
			else
				c.Progress = math.min(c.Goal, (tonumber(c.Progress) or 0) + math.floor(valueOrDelta))
			end
			if c.Progress >= c.Goal then
				c.Progress = c.Goal
				c.Completed = true
				table.insert(newlyCompleted, c.Title)
			end
		end
	end
	return newlyCompleted
end

function ProgressionManager.ClaimContract(state: { [string]: any }, slotIndex: number): (boolean, ActiveContract?)
	local contracts = state.Contracts
	if type(contracts) ~= "table" then
		return false, nil
	end
	local c = contracts[slotIndex]
	if not c or not c.Completed then
		return false, nil
	end

	local claimedCopy = table.clone(c)
	local exclude: { [string]: boolean } = {}
	for _, other in ipairs(contracts) do
		exclude[other.Id] = true
	end
	contracts[slotIndex] = ProgressionManager.RollSingleContract(exclude, slotIndex)
	return true, claimedCopy
end

function ProgressionManager.AdvanceTutorialIfMatch(state: { [string]: any }, actionKey: string): (boolean, any?, boolean)
	if state.TutorialCompleted then
		return false, nil, true
	end
	local stepIdx = math.clamp(tonumber(state.TutorialStep) or 1, 1, #PlanetConfig.TutorialSteps)
	local stepSpec = PlanetConfig.TutorialSteps[stepIdx]
	if not stepSpec or stepSpec.Key ~= actionKey then
		return false, nil, false
	end

	-- Special counter for MineShapes (requires 3 shapes destroyed)
	if actionKey == "MineShapes" then
		state.TutorialMineCount = (tonumber(state.TutorialMineCount) or 0) + 1
		if state.TutorialMineCount < 3 then
			return false, nil, false
		end
	end

	local completedSpec = stepSpec
	if stepIdx >= #PlanetConfig.TutorialSteps then
		state.TutorialStep = #PlanetConfig.TutorialSteps
		state.TutorialCompleted = true
		return true, completedSpec, true
	else
		state.TutorialStep = stepIdx + 1
		return true, completedSpec, false
	end
end

function ProgressionManager.GetMasteryCost(upgradeId: string, currentLevel: number): { Gems: number, Minerals: number }
	local spec = PlanetConfig.StarMasteryUpgrades[upgradeId]
	if not spec then
		return { Gems = 999999, Minerals = 999999 }
	end
	local mult = math.pow(1.48, math.max(0, currentLevel))
	return {
		Gems = math.floor(spec.BaseGems * mult + 0.5),
		Minerals = math.floor(spec.BaseMinerals * mult + 0.5),
	}
end

function ProgressionManager.GetMasteryMultipliers(state: { [string]: any }): { XP: number, Yield: number, MaxHP: number, Speed: number }
	local m = state.StarMastery or {}
	local xpLv = tonumber(m.XPBoost) or 0
	local gemLv = tonumber(m.GemFinder) or 0
	local hpLv = tonumber(m.HullPlating) or 0
	local spdLv = tonumber(m.WarpThrusters) or 0
	return {
		XP = 1.0 + xpLv * PlanetConfig.StarMasteryUpgrades.XPBoost.BonusPerLevel,
		Yield = 1.0 + gemLv * PlanetConfig.StarMasteryUpgrades.GemFinder.BonusPerLevel,
		MaxHP = 1.0 + hpLv * PlanetConfig.StarMasteryUpgrades.HullPlating.BonusPerLevel,
		Speed = 1.0 + spdLv * PlanetConfig.StarMasteryUpgrades.WarpThrusters.BonusPerLevel,
	}
end

function ProgressionManager.GetUtcDayIndex(): number
	return math.floor(os.time() / 86400)
end

function ProgressionManager.GetDailyCalendarStatus(state: { [string]: any }): {
	CanClaimToday: boolean,
	NextDayIndex: number,
	Streak: number,
	SecondsUntilReset: number,
}
	local nowSec = os.time()
	local today = math.floor(nowSec / 86400)
	local lastDay = tonumber(state.LastDailyClaimDay) or 0
	local streak = tonumber(state.DailyStreak) or 0
	local canClaim = (today > lastDay)
	local nextDayIdx = 1
	if canClaim then
		if lastDay > 0 and (today - lastDay) == 1 then
			nextDayIdx = (streak % 7) + 1
		else
			nextDayIdx = 1
		end
	else
		nextDayIdx = math.max(1, ((streak - 1) % 7) + 1)
	end
	local secsUntilReset = math.max(0, (today + 1) * 86400 - nowSec)
	return {
		CanClaimToday = canClaim,
		NextDayIndex = nextDayIdx,
		Streak = streak,
		SecondsUntilReset = secsUntilReset,
	}
end

function ProgressionManager.ClaimDailyReward(state: { [string]: any }): (boolean, any?)
	local status = ProgressionManager.GetDailyCalendarStatus(state)
	if not status.CanClaimToday then
		return false, nil
	end
	local rewards = PlanetConfig.DailyLoginRewards or {}
	local today = ProgressionManager.GetUtcDayIndex()
	local lastDay = tonumber(state.LastDailyClaimDay) or 0
	if lastDay > 0 and (today - lastDay) == 1 then
		state.DailyStreak = (tonumber(state.DailyStreak) or 0) + 1
	else
		state.DailyStreak = 1
	end
	state.LastDailyClaimDay = today
	local dayIdx = ((state.DailyStreak - 1) % math.max(1, #rewards)) + 1
	return true, rewards[dayIdx]
end

return ProgressionManager
