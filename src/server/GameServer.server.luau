--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

-- 1. Create Networking Remotes FIRST so client scripts never hang waiting
local remotesFolder = ReplicatedStorage:FindFirstChild("PlanetRemotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "PlanetRemotes"
	remotesFolder.Parent = ReplicatedStorage
end

local function makeRemoteEvent(name: string): RemoteEvent
	local existing = remotesFolder:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	local re = Instance.new("RemoteEvent")
	re.Name = name
	re.Parent = remotesFolder
	return re
end

local UpdateCustomizationEvent = makeRemoteEvent("UpdateCustomization")
local SelectSpeciesEvent = makeRemoteEvent("SelectSpecies")
local FinalizeSetupEvent = makeRemoteEvent("FinalizeSetup")
local UnlockEvolutionEvent = makeRemoteEvent("UnlockEvolution")
local UpgradePlanetValueEvent = makeRemoteEvent("UpgradePlanetValue")
local UpgradeMachineEvent = makeRemoteEvent("UpgradeMachine")
local WarpToSectorEvent = makeRemoteEvent("WarpToSector")
local UnlockSpaceStationEvent = makeRemoteEvent("UnlockSpaceStation")
local HatchCompanionPodEvent = makeRemoteEvent("HatchCompanionPod")
local CompanionActionEvent = makeRemoteEvent("CompanionAction")
local BuyDroneSlotEvent = makeRemoteEvent("BuyDroneSlot")
local SetDroneTargetEvent = makeRemoteEvent("SetDroneTarget")
local DroneBeamFXEvent = makeRemoteEvent("DroneBeamFX")
local EvolveDronePathEvent = makeRemoteEvent("EvolveDronePath")
local DetonateStickyBombsEvent = makeRemoteEvent("DetonateStickyBombs")
local StickyBombFXEvent = makeRemoteEvent("StickyBombFX")
local AdminCommandEvent = makeRemoteEvent("AdminCommand")
local BuyBoosterEvent = makeRemoteEvent("BuyBooster")
local ClaimPlaytimeGiftEvent = makeRemoteEvent("ClaimPlaytimeGift")
local RedeemPromoCodeEvent = makeRemoteEvent("RedeemPromoCode")
local BuyShardUpgradeEvent = makeRemoteEvent("BuyShardUpgrade")
local AscendPlanetEvent = makeRemoteEvent("AscendPlanet")
local TeleportToHubEvent = makeRemoteEvent("TeleportToHub")
local EnterSpaceArenaEvent = makeRemoteEvent("EnterSpaceArena")
local ReturnToHubEvent = makeRemoteEvent("ReturnToHub")
local LeaderboardSyncEvent = makeRemoteEvent("LeaderboardSync")
local SpinWheelEvent = makeRemoteEvent("SpinWheel")
local SpinResultEvent = makeRemoteEvent("SpinResult")
local ClaimGroupRewardEvent = makeRemoteEvent("ClaimGroupReward")
local SelectPlanetSkinEvent = makeRemoteEvent("SelectPlanetSkin")
local FlightSyncEvent = makeRemoteEvent("FlightSync")
local RequestInitialStateEvent = makeRemoteEvent("RequestInitialState")
local StateSyncEvent = makeRemoteEvent("StateSync")
local NotificationEvent = makeRemoteEvent("Notification")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlanetConfig = require(Shared:WaitForChild("PlanetConfig"))
local PlanetGenerator = require(Shared:WaitForChild("PlanetGenerator"))
local SpaceWorldBuilder = require(script.Parent:WaitForChild("SpaceWorldBuilder"))

local extraRemotes = {
	TutorialAction = makeRemoteEvent("TutorialAction"),
	ClaimContract = makeRemoteEvent("ClaimContract"),
	BuyMastery = makeRemoteEvent("BuyMastery"),
	BossEventSync = makeRemoteEvent("BossEventSync"),
	SoundCue = makeRemoteEvent("SoundCue"),
	ClaimDailyReward = makeRemoteEvent("ClaimDailyReward"),
	StorePurchase = makeRemoteEvent("StorePurchase"),
	KillFeed = makeRemoteEvent("KillFeed"),
	BossTelegraphFX = makeRemoteEvent("BossTelegraphFX"),
	DamageTickFX = makeRemoteEvent("DamageTickFX"),
	CelestialShatterFX = makeRemoteEvent("CelestialShatterFX"),
	ActivateOverdrive = makeRemoteEvent("ActivateOverdrive"),
	ApplyBuildPreset = makeRemoteEvent("ApplyBuildPreset"),
	ServerBoostSync = makeRemoteEvent("ServerBoostSync"),
	SquadAction = makeRemoteEvent("SquadAction"),
	SocialSync = makeRemoteEvent("SocialSync"),
}

-- Social Loop State: Squads/Alliances (Friendly-Fire Off + 15% Assist XP) & King-of-the-Hill Center Nest
type SquadRecord = { Id: string, LeaderId: number, Members: { number } }
type SquadInvite = { FromUserId: number, FromName: string, SquadId: string, ExpiresAt: number }
local squadsById: { [string]: SquadRecord } = {}
local playerSquadId: { [number]: string } = {}
local pendingSquadInvites: { [number]: SquadInvite } = {}
local nextSquadSeq = 0
local nestControl = {
	OwnerUserId = 0,
	OwnerName = "",
	OwnerSquadId = "",
	CapturerUserId = 0,
	CapturerName = "",
	Progress = 0,
	Contested = false,
}

local function arePlayersAllied(p1: Player?, p2: Player?): boolean
	if not p1 or not p2 or p1 == p2 then
		return false
	end
	local s1 = playerSquadId[p1.UserId]
	local s2 = playerSquadId[p2.UserId]
	return (s1 ~= nil and s1 ~= "" and s1 == s2)
end

local function doesPlayerHoldNest(player: Player): boolean
	if nestControl.Progress < 100 then
		return false
	end
	if nestControl.OwnerUserId == player.UserId then
		return true
	end
	local sq = playerSquadId[player.UserId]
	return (sq ~= nil and sq ~= "" and sq == nestControl.OwnerSquadId)
end
local extraModules = {
	Prog = require(script.Parent:WaitForChild("ProgressionManager")),
	Boss = require(script.Parent:WaitForChild("WorldEventsManager")),
	Data = require(script.Parent:WaitForChild("DataStoreManager")),
	Store = require(script.Parent:WaitForChild("MonetizationManager")),
	GlobalLB = require(script.Parent:WaitForChild("GlobalLeaderboardManager")),
	AdvanceTutorial = nil :: ((Player, any, string) -> ())?,
	ServerBoost = { EndsAt = 0, Activator = "" },
	GetServerBoostMult = nil :: (() -> number)?,
	ActivateServerBoost = nil :: ((string, number) -> ())?,
	EnforceDroneCap = nil :: ((any) -> ())?,
	AddOverdrive = nil :: ((Player, any, number) -> ())?,
	CheckMilestones = nil :: ((Player, any) -> ())?,
}

-- 2. Build Open Deep Space Environment, Walkable Hub Deck, Center Black Hole Nest & Outpost Stations
local cosmosModel = SpaceWorldBuilder.BuildCosmos()
local nodesFolder = cosmosModel:WaitForChild("CosmicResourceNodes")

local planetsFolder = Workspace:FindFirstChild("PlayerPlanets")
if not planetsFolder then
	local pf = Instance.new("Model")
	pf.Name = "PlayerPlanets"
	pcall(function()
		pf.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	pf.Parent = Workspace
	planetsFolder = pf
end

local HUB_LOBBY_SPAWN = SpaceWorldBuilder.HUB_LOBBY_SPAWN
local HUB_SPAWN_POS = HUB_LOBBY_SPAWN

local function getArenaSpawnPos(): Vector3
	local ang = math.random() * math.pi * 2
	local rDist = math.random(465, 535)
	return Vector3.new(math.cos(ang) * rDist, 48, math.sin(ang) * rDist)
end

export type CompanionInstance = {
	Uid: string,
	Id: string,
	Level: number,
	IsGolden: boolean,
	Equipped: boolean,
}

export type StickyBombRecord = {
	BombId: string,
	TargetModel: Model?,
	TargetRoot: BasePart?,
	LocalOffset: Vector3,
	WorldPos: Vector3,
	Damage: number,
	BlastRadius: number,
	Color: Color3,
	PlacedAt: number,
	DrillPower: number,
}

type PlayerState = {
	HasCompletedSetup: boolean,
	Resources: {
		Minerals: number,
		Biomass: number,
		Energy: number,
		Tech: number,
	},
	Gems: number,
	CosmicShards: number,
	Level: number,
	XP: number,
	XPToNextLevel: number,
	UpgradePoints: number,
	Population: number,
	PlanetValueScore: number,
	RankIndex: number,
	HighestRankReached: number,
	Ascensions: number,
	MissionIndex: number,
	OrbsHarvested: number,
	DronesHatched: number,
	DroneLevels: number,
	DroneSlotLevel: number,
	DronePathClassId: string,
	PlaytimeSeconds: number,
	ClaimedPlaytimeGifts: { [number]: boolean },
	RedeemedCodes: { [string]: boolean },
	UnlockedStations: { [string]: boolean },
	UnlockedPlanetSkins: { [string]: boolean },
	FreeSpins: number,
	LastFreeSpinTime: number,
	ClaimedGroupReward: boolean,
	ActiveBoosters: { [string]: number }, -- Remaining seconds
	ShardUpgrades: { [string]: number },
	Companions: { CompanionInstance },
	MaxEquippedDrones: number,
	Look: { [string]: any },
	SpeciesId: string,
	UnlockedEvolutions: { [string]: boolean },
	ActiveEvolutionId: string,
	PlanetUpgrades: { [string]: number },
	MachineTiers: { [string]: number },
	Rates: {
		Gems: number,
		Minerals: number,
		Biomass: number,
		Energy: number,
		Tech: number,
		FlightSpeed: number,
		DrillPower: number,
		DroneDamage: number,
		DroneDamageMult: number,
		FireCooldown: number,
		DrillSpeed: number,
		MaxHP: number,
		HealthRegenRate: number,
		BodyDamage: number,
		BulletSpeedMult: number,
		PenetrationMult: number,
		GlobalYieldMult: number,
		GemMultiplier: number,
		CompanionMult: number,
		InHubSanctuary: boolean,
		ActiveDistrictName: string,
		CurrentSectorName: string,
		CurrentZoneTier: number,
		CurrentZoneReqDrill: number,
	},
	InSpaceArena: boolean,
	HP: number,
	MaxHP: number,
	ShieldUntil: number,
	LastDamageTime: number,
	Kills: number,
	Killstreak: number,
	TotalScore: number,
	IsCloaked: boolean,
	LastMoveTime: number,
	LastRamTime: number,
	PlanetPosition: Vector3,
	PlanetModel: Model?,
	LockedTarget: Model?,
	LastDrillWarnTime: number,
	LastFireTime: number,
	DroneFireTimes: { [string]: number },
	StickyBombs: { StickyBombRecord },
	TutorialStep: number?,
	TutorialCompleted: boolean?,
	TutorialMineCount: number?,
	Contracts: { any }?,
	StarMastery: { [string]: number }?,
	ComboCount: number?,
	BestCombo: number?,
	LastComboTime: number?,
	ComboMult: number?,
	DailyStreak: number?,
	LastDailyClaimDay: number?,
	OwnedGamepasses: { [string]: boolean }?,
	TotalKills: number?,
	BestLevel: number?,
	BestScore: number?,
	ShapesDestroyed: number?,
	ReviveTokens: number?,
	ClaimedMilestones: { [string]: boolean }?,
	ActiveTitle: string?,
	OverdriveCharge: number?,
	OverdriveEndsAt: number?,
	_SavedBiome: string?,
}

local playerStates: { [Player]: PlayerState } = {}
local nextCompanionUid = 1000

local function getTotalUpgradeLevels(state: PlayerState): number
	local sum = 0
	for _, lvl in pairs(state.PlanetUpgrades) do
		sum += (lvl or 0)
	end
	return sum
end

local function getTotalMachineTiers(state: PlayerState): number
	local sum = 0
	for _, tier in pairs(state.MachineTiers) do
		sum += (tier or 0)
	end
	return sum
end

local function getUnlockedEvolutionCount(state: PlayerState): number
	local count = 0
	for _, isUnlocked in pairs(state.UnlockedEvolutions) do
		if isUnlocked then
			count += 1
		end
	end
	return count
end

local function getUnlockedStationCount(state: PlayerState): number
	local count = 0
	for stId, isUnl in pairs(state.UnlockedStations) do
		if isUnl and stId ~= "Hub" then
			count += 1
		end
	end
	return count
end

local function getEquippedCount(state: PlayerState): number
	local c = 0
	for _, d in ipairs(state.Companions) do
		if d.Equipped then
			c += 1
		end
	end
	return c
end

local function computeCurrentMissionProgress(state: PlayerState, goalType: string): number
	if goalType == "TotalUpgrades" then
		return getTotalUpgradeLevels(state)
	elseif goalType == "OrbsHarvested" then
		return state.OrbsHarvested
	elseif goalType == "LevelReached" then
		return state.Level or 1
	elseif goalType == "UnlockedEvolutions" then
		return getUnlockedEvolutionCount(state)
	elseif goalType == "PlanetValue" then
		return state.PlanetValueScore
	elseif goalType == "TotalMachineTiers" or goalType == "MachineTiers" then
		return getTotalMachineTiers(state)
	elseif goalType == "DronesHatched" then
		return state.DronesHatched
	elseif goalType == "DroneLevels" then
		return state.DroneLevels
	elseif goalType == "DrillLevel" then
		return state.Rates.DrillPower
	elseif goalType == "StationsUnlocked" then
		return getUnlockedStationCount(state)
	end
	return 0
end

local function checkAndCompleteMissions(player: Player, state: PlayerState)
	if not state.HasCompletedSetup then
		return
	end
	while true do
		local mDef = PlanetConfig.Missions[state.MissionIndex]
		if not mDef then
			break
		end
		local prog = computeCurrentMissionProgress(state, mDef.GoalType)
		if prog >= mDef.Target then
			local rw = mDef.Reward :: any
			if type(rw.Resources) == "table" then
				for rKey, rAmt in pairs(rw.Resources) do
					if (state.Resources :: any)[rKey] ~= nil then
						(state.Resources :: any)[rKey] += rAmt
					end
				end
			end
			state.MissionIndex += 1

			NotificationEvent:FireClient(
				player,
				string.format("MISSION COMPLETE: %s!", mDef.Title),
				Color3.fromRGB(85, 235, 165)
			)
		else
			break
		end
	end
end

-- Helper for balanced upgrade track multiplier: steady growth + 1.22x milestone every 5 levels (prevents instant maxing!)
local function calcTrackMultiplier(lvl: number, perLvlAdd: number, milestoneBase: number): number
	if lvl <= 0 then
		return 1.0
	end
	local milestones = math.floor(lvl / 5)
	return (1 + lvl * perLvlAdd) * math.pow(milestoneBase, milestones)
end

extraModules.GetServerBoostMult = function(): number
	local sb = extraModules.ServerBoost
	return (sb and os.clock() < (sb.EndsAt or 0)) and 2.0 or 1.0
end

extraModules.ActivateServerBoost = function(buyerName: string, seconds: number)
	local sb = extraModules.ServerBoost
	local now = os.clock()
	sb.EndsAt = math.max(now, sb.EndsAt or 0) + math.max(30, seconds or 900)
	sb.Activator = buyerName or "A Commander"
	local rem = math.max(0, sb.EndsAt - now)
	extraRemotes.ServerBoostSync:FireAllClients({
		Remaining = rem,
		Activator = sb.Activator,
	})
	NotificationEvent:FireAllClients(
		string.format("🌐 %s ACTIVATED SERVER-WIDE 2x XP & 2x GEMS FOR %d MINS!", string.upper(sb.Activator), math.max(1, math.floor(rem / 60))),
		Color3.fromRGB(255, 195, 55)
	)
end

extraModules.EnforceDroneCap = function(state: PlayerState)
	local gpMult = extraModules.Store.GetGamepassMultipliers(state)
	local freeSlots = math.min(1, math.max(0, math.floor(state.DroneSlotLevel or 0)))
	local cap = math.clamp((PlanetConfig.BaseDroneSlots or 1) + freeSlots + (gpMult.ExtraSlots or 0), 1, PlanetConfig.MaxTotalDroneSlots or 4)
	state.MaxEquippedDrones = cap

	local eqIndices = {}
	for i, d in ipairs(state.Companions) do
		if d.Equipped then
			table.insert(eqIndices, i)
		end
	end
	if #eqIndices > cap then
		table.sort(eqIndices, function(ia, ib)
			local da = state.Companions[ia]
			local db = state.Companions[ib]
			local sa = PlanetConfig.GetDroneStats(da.Id, da.Level, da.IsGolden)
			local sb = PlanetConfig.GetDroneStats(db.Id, db.Level, db.IsGolden)
			return sa.Damage > sb.Damage
		end)
		for idx = cap + 1, #eqIndices do
			state.Companions[eqIndices[idx]].Equipped = false
		end
	end
end

extraModules.AddOverdrive = function(player: Player, state: PlayerState, rawAmount: number)
	local now = os.clock()
	if now < (state.OverdriveEndsAt or 0) then
		return
	end
	local gpMult = extraModules.Store.GetGamepassMultipliers(state)
	local gain = rawAmount * (gpMult.OverdriveChargeMult or 1.0)
	local prev = state.OverdriveCharge or 0
	local nextCharge = math.min(100, prev + gain)
	state.OverdriveCharge = nextCharge
	if prev < 100 and nextCharge >= 100 then
		extraRemotes.SoundCue:FireClient(player, "ContractComplete", 1.15)
		NotificationEvent:FireClient(player, "⚡ OVERDRIVE 100% READY! Press [V] to Unleash Supernova Surge!", Color3.fromRGB(255, 215, 65))
	end
end

extraModules.CheckMilestones = function(player: Player, state: PlayerState)
	state.ClaimedMilestones = state.ClaimedMilestones or {}
	local list = PlanetConfig.MilestoneAchievements
	if not list then
		return
	end
	for _, m in ipairs(list) do
		if not state.ClaimedMilestones[m.Id] then
			local curVal = (tonumber((state :: any)[m.Stat]) or 0)
			if curVal >= (m.Target or 1) then
				state.ClaimedMilestones[m.Id] = true
				if (m.RewardGems or 0) > 0 then
					state.Gems += m.RewardGems
				end
				if (m.RewardSpins or 0) > 0 then
					state.FreeSpins = (state.FreeSpins or 0) + m.RewardSpins
				end
				if type(m.Title) == "string" and m.Title ~= "" then
					state.ActiveTitle = m.Title
				end
				extraRemotes.SoundCue:FireClient(player, "ContractComplete", 1.12)
				NotificationEvent:FireClient(
					player,
					string.format("🏅 MILESTONE UNLOCKED [%s]! +%d 💎%s", m.Title or m.Id, m.RewardGems or 0, ((m.RewardSpins or 0) > 0) and string.format(" +%d Spin!", m.RewardSpins) or ""),
					Color3.fromRGB(255, 224, 92)
				)
			end
		end
	end
end

local function recalculateRates(player: Player, state: PlayerState)
	local pType = PlanetConfig.PlanetTypes[state.Look.Biome] or PlanetConfig.PlanetTypes.Terrestrial

	local minMult = pType.Multipliers.Minerals
	local bioMult = pType.Multipliers.Biomass
	local engMult = pType.Multipliers.Energy
	local techMult = pType.Multipliers.Tech
	local speedMult = pType.Multipliers.FlightSpeed
	local valMult = pType.Multipliers.PlanetValue or 1.0
	local gemMult = 1.0

	-- Layer 1: Full 8-Stat Diep.io Upgrade Tracks (Capped at 7 per stat, 33 total points by Lv.45)
	local regenLvl = state.PlanetUpgrades.HealthRegen or 0
	local maxHpLvl = state.PlanetUpgrades.MaxHealth or 0
	local bodyDmgLvl = state.PlanetUpgrades.BodyDamage or 0
	local bSpeedLvl = state.PlanetUpgrades.BulletSpeed or 0
	local bPenLvl = state.PlanetUpgrades.BulletPenetration or 0
	local droneAtkLvl = state.PlanetUpgrades.DroneAttackDamage or 0
	local reloadLvl = state.PlanetUpgrades.DroneReloadSpeed or 0
	local moveSpdLvl = state.PlanetUpgrades.MovementSpeed or 0

	local mMult = extraModules.Prog.GetMasteryMultipliers(state)
	local gpMult = extraModules.Store.GetGamepassMultipliers(state)
	local computedMaxHP = math.floor((150 + (maxHpLvl * 55) + math.max(0, (state.Level or 1) - 1) * 5) * mMult.MaxHP * gpMult.MaxHP + 0.5)
	state.MaxHP = computedMaxHP
	state.HP = math.min(state.HP or computedMaxHP, computedMaxHP)
	state.Rates.MaxHP = computedMaxHP
	state.Rates.HealthRegenRate = 5 + regenLvl * 7.0
	state.Rates.BodyDamage = math.floor(24 + bodyDmgLvl * 26)
	state.Rates.BulletSpeedMult = 1 + bSpeedLvl * 0.16
	state.Rates.PenetrationMult = 1 + bPenLvl * 0.22
	speedMult *= mMult.Speed * gpMult.Speed
	gemMult *= mMult.Yield * gpMult.Loot

	local unlockedCount = math.max(1, getUnlockedEvolutionCount(state))
	local masteryBonus = 1.0

	-- Layer 4: Unlocked Space Stations Passive Network Perks
	if state.UnlockedStations["Station_Belt"] then
		gemMult *= 1.15
		valMult *= 1.20
	end
	if state.UnlockedStations["Station_Cryo"] then
		valMult *= 1.25
	end
	if state.UnlockedStations["Station_Pulsar"] then
		valMult *= 1.35
		speedMult *= 1.15
	end
	if state.UnlockedStations["Station_Quantum"] then
		valMult *= 1.50
		gemMult *= 1.20
	end
	if state.UnlockedStations["Station_Rift"] then
		valMult *= 1.75
		gemMult *= 1.35
	end
	if state.UnlockedStations["Station_Omega"] then
		valMult *= 2.50
		gemMult *= 1.60
	end

	-- Layer 5: Equipped Orbital Drones (Strict Cap: 1 Base -> 2 Free w/ Gems -> 4 Max w/ Gamepasses!)
	if extraModules.EnforceDroneCap then
		extraModules.EnforceDroneCap(state)
	else
		state.MaxEquippedDrones = math.clamp((PlanetConfig.BaseDroneSlots or 1) + math.min(1, state.DroneSlotLevel or 0) + (gpMult.ExtraSlots or 0), 1, 4)
	end
	local companionYieldMult = 1.0
	local companionGemMult = 1.0
	local companionSpeedAdd = 0.0
	local totalDrillPower = 0
	local totalDroneDamage = 0
	local speedSum = 0
	local equippedCount = 0

	for _, drone in ipairs(state.Companions) do
		if drone.Equipped then
			local stats = PlanetConfig.GetDroneStats(drone.Id, drone.Level, drone.IsGolden)
			equippedCount += 1
			totalDrillPower += stats.DrillPower
			totalDroneDamage += stats.Damage
			speedSum += stats.DrillSpeed
			companionYieldMult += (stats.YieldMult - 1.0)
			companionGemMult += (stats.GemMult - 1.0)
			companionSpeedAdd += (stats.SpeedBonus or 0)
		end
	end

	-- Shard Mastery bonus to Drone Drill Power & Damage
	local shardFleetLvl = state.ShardUpgrades.ExtraDroneSlots or 0
	local shardFleetMult = 1 + shardFleetLvl * 0.25

	-- Layer 6: Permanent Cosmic Shard Upgrades, Planetary Ascensions & Balanced PvP Scaling
	local ascensionMult = math.pow(2.5, state.Ascensions)
	local ascDamageMult = 1 + math.min(6, state.Ascensions or 0) * 0.18
	local levelMult = 1 + ((state.Level or 1) - 1) * 0.065
	local odActive = os.clock() < (state.OverdriveEndsAt or 0)
	local odDmgMult = odActive and 1.30 or 1.0
	local odRateMult = odActive and 1.45 or 1.0
	local odSpeedMult = odActive and 1.35 or 1.0

	local permGemsLvl = state.ShardUpgrades.PermGems or 0
	local permSpeedLvl = state.ShardUpgrades.PermSpeed or 0
	local permValueLvl = state.ShardUpgrades.PermValue or state.ShardUpgrades.PermDrill or 0
	gemMult *= (1 + permGemsLvl * 0.50) * math.pow(1.35, state.Ascensions)
	speedMult *= (1 + permSpeedLvl * 0.25) * odSpeedMult
	valMult *= (1 + permValueLvl * 0.50) * levelMult

	-- Layer 7: Active Timed Boosters
	local boosterYieldMult = ((state.ActiveBoosters.YieldBoost or 0) > 0) and 2.0 or 1.0
	local boosterGemMult = ((state.ActiveBoosters.GemBoost or 0) > 0) and 2.0 or 1.0
	local boosterSpeedMult = ((state.ActiveBoosters.SpeedBoost or 0) > 0) and 1.6 or 1.0
	local boosterDrillSpeed = ((state.ActiveBoosters.SpeedBoost or 0) > 0) and 1.25 or 1.0

	local droneAtkMult = (1 + droneAtkLvl * 0.24) * math.pow(1.12, math.floor(droneAtkLvl / 4)) * odDmgMult
	state.Rates.DroneDamageMult = tonumber(string.format("%.2f", droneAtkMult)) or 1.0
	state.Rates.FireCooldown = math.max(0.05, tonumber(string.format("%.2f", 0.45 / ((1 + reloadLvl * 0.15) * odRateMult))) or 0.45)

	if equippedCount > 0 then
		state.Rates.DrillPower = math.max(1, math.floor(totalDrillPower * shardFleetMult * math.pow(1.4, state.Ascensions)))
		state.Rates.DroneDamage = math.max(1, math.floor(totalDroneDamage * droneAtkMult * levelMult * shardFleetMult * (1 + permValueLvl * 0.5) * ascDamageMult))
		state.Rates.DrillSpeed = tonumber(string.format("%.2f", (speedSum / equippedCount) * boosterDrillSpeed * odRateMult)) or 1.2
	else
		-- Drones-only combat: 0 drones means 0 attack/drill power
		state.Rates.DrillPower = 0
		state.Rates.DroneDamage = 0
		state.Rates.DrillSpeed = 1.15 * boosterDrillSpeed
	end

	local sbMult = extraModules.GetServerBoostMult and extraModules.GetServerBoostMult() or 1.0
	gemMult *= companionGemMult * boosterGemMult * sbMult
	speedMult *= (1 + companionSpeedAdd) * boosterSpeedMult

	-- Check Hub Safe Zone vs Deep Space Arena vs Center Nest
	local pos = state.PlanetPosition
	local distFromOrigin = pos.Magnitude
	local inSanctuary = not state.InSpaceArena
	local hubBonus = inSanctuary and 1.25 or 1.0
	local districtName = ""

	if not state.InSpaceArena then
		districtName = "SIMULATOR HUB PLAZA (Walk to NPCs or Launch Gate!)"
	elseif distFromOrigin <= 260 then
		districtName = "CENTER BLACK HOLE NEST (High-XP Rogue Cores & PvP!)"
	elseif distFromOrigin <= 560 then
		local HM = PlanetConfig.HubMachines
		for _, m in pairs(HM) do
			if (pos - m.Position).Magnitude <= (m.InteractRadius + 25) then
				if m.Id == "DroneBay" then
					districtName = "DRONE CLASS TREE BEACON (Press [F] to Evolve / Equip)"
				else
					districtName = "RETURN / WARP BEACON (Press [F] to Warp / Hub)"
				end
				break
			end
		end
	else
		for _, st in ipairs(PlanetConfig.SpaceStations) do
			if st.Id ~= "Hub" and (pos - st.Position).Magnitude <= st.DockRadius then
				if state.UnlockedStations[st.Id] then
					inSanctuary = true
					hubBonus = 1.40
					districtName = string.format("Docked at %s (+40%% Sanctuary Yield)", st.ShortName)
				else
					districtName = string.format("Near %s (Press [F] to Unlock Gate: %s Gems)", st.ShortName, PlanetConfig.FormatNumber(st.GemCost))
				end
				break
			end
		end
	end

	-- Determine Current Distance Zone
	local curZone = PlanetConfig.GetZoneForDistance(distFromOrigin)
	state.Rates.CurrentZoneTier = curZone.Tier
	state.Rates.CurrentZoneReqDrill = curZone.ReqDrill or 1
	state.Rates.CurrentSectorName = string.format(
		"%s  •  %sx Node Loot",
		curZone.Name,
		PlanetConfig.FormatNumber(curZone.YieldMultiplier)
	)

	-- Calculate Controlled Planet Value Score & Planetary Rank
	local totalUpgradeLevels = getTotalUpgradeLevels(state)
	local unlockedStations = getUnlockedStationCount(state)
	local milestoneFactor = math.pow(1.13, totalUpgradeLevels * 0.25 + unlockedStations * 2.2)

	local rawValue = (
		100
		+ totalUpgradeLevels * 115
		+ (unlockedCount - 1) * 420
		+ unlockedStations * 1800
		+ state.OrbsHarvested * 18
		+ state.DronesHatched * 150
		+ state.DroneLevels * 95
	) * milestoneFactor * valMult * companionYieldMult * ascensionMult

	state.PlanetValueScore = math.floor(rawValue)

	local currentRankIdx = 1
	for idx, rDef in ipairs(PlanetConfig.PlanetaryRanks) do
		if state.PlanetValueScore >= rDef.MinValue then
			currentRankIdx = idx
		end
	end
	state.RankIndex = currentRankIdx
	local rankDef = PlanetConfig.PlanetaryRanks[currentRankIdx] or PlanetConfig.PlanetaryRanks[1]
	local rankYieldMult = rankDef.YieldMultiplier or 1.0

	if state.HasCompletedSetup and currentRankIdx > state.HighestRankReached then
		state.HighestRankReached = currentRankIdx
		NotificationEvent:FireClient(
			player,
			string.format("PLANETARY RANK UP! Rank %d: %s (%s)!", rankDef.Rank, rankDef.Title, rankDef.RewardDesc),
			rankDef.BadgeColor
		)
	end

	local totalMult = masteryBonus
		* hubBonus
		* rankYieldMult
		* companionYieldMult
		* ascensionMult
		* boosterYieldMult
		* mMult.Yield
		* gpMult.Loot

	state.Rates.GlobalYieldMult = totalMult
	state.Rates.CompanionMult = companionYieldMult
	state.Rates.GemMultiplier = gemMult * totalMult
	state.Rates.Gems = 0
	state.Rates.Minerals = 0
	state.Rates.Biomass = 0
	state.Rates.Energy = 0
	state.Rates.Tech = 0
	state.Rates.FlightSpeed = math.floor((135 + moveSpdLvl * 20) * speedMult)
	state.Rates.InHubSanctuary = inSanctuary
	state.Rates.ActiveDistrictName = districtName

	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local lvlStat = ls:FindFirstChild("Level") :: StringValue?
		local valStat = ls:FindFirstChild("PlanetValue") :: StringValue?
		local rankStat = ls:FindFirstChild("Rank") :: StringValue?
		if lvlStat then
			lvlStat.Value = tostring(state.Level or 1)
		end
		if valStat then
			valStat.Value = PlanetConfig.FormatNumber(state.PlanetValueScore)
		end
		if rankStat then
			rankStat.Value = rankDef.Title
		end
	end
end

local function syncPlanetWorldHUD(state: PlayerState)
	local model = state.PlanetModel
	if not model or not model.Parent then
		return
	end
	local cDef = PlanetConfig.Companions[state.DronePathClassId or "BasicDrone"]
	model:SetAttribute("HP", math.max(0, math.floor((state.HP or 150) + 0.5)))
	model:SetAttribute("MaxHP", math.max(1, math.floor((state.MaxHP or 150) + 0.5)))
	model:SetAttribute("PlanetLevel", state.Level or 1)
	model:SetAttribute("ClassName", cDef and cDef.Name or "Basic Drone")
end

local function syncStateToClient(player: Player)
	local state = playerStates[player]
	if not state then
		return
	end
	recalculateRates(player, state)
	checkAndCompleteMissions(player, state)
	syncPlanetWorldHUD(state)

	local spinCooldown = PlanetConfig.SpinCooldownSeconds or 300
	local nextFreeIn = math.max(0, math.floor(spinCooldown - (os.clock() - (state.LastFreeSpinTime or 0))))

	StateSyncEvent:FireClient(player, {
		HasCompletedSetup = state.HasCompletedSetup,
		Resources = state.Resources,
		Gems = state.Gems,
		CosmicShards = state.CosmicShards,
		Level = state.Level,
		XP = state.XP,
		XPToNextLevel = state.XPToNextLevel,
		UpgradePoints = state.UpgradePoints,
		PlanetValueScore = state.PlanetValueScore,
		RankIndex = state.RankIndex,
		Ascensions = state.Ascensions,
		MissionIndex = state.MissionIndex,
		OrbsHarvested = state.OrbsHarvested,
		DronesHatched = state.DronesHatched,
		DroneLevels = state.DroneLevels,
		DroneSlotLevel = state.DroneSlotLevel,
		PlaytimeSeconds = state.PlaytimeSeconds,
		ClaimedPlaytimeGifts = state.ClaimedPlaytimeGifts,
		RedeemedCodes = state.RedeemedCodes,
		UnlockedStations = state.UnlockedStations,
		UnlockedPlanetSkins = state.UnlockedPlanetSkins,
		FreeSpins = state.FreeSpins or 0,
		NextFreeSpinIn = nextFreeIn,
		ClaimedGroupReward = state.ClaimedGroupReward == true,
		ActiveBoosters = state.ActiveBoosters,
		ShardUpgrades = state.ShardUpgrades,
		Companions = state.Companions,
		MaxEquippedDrones = state.MaxEquippedDrones,
		DronePathClassId = state.DronePathClassId,
		StickyBombCount = #state.StickyBombs,
		InSpaceArena = state.InSpaceArena,
		HP = math.floor(state.HP + 0.5),
		MaxHP = math.floor(state.MaxHP + 0.5),
		Kills = state.Kills,
		Killstreak = state.Killstreak,
		TotalScore = state.TotalScore,
		ShieldActive = (os.clock() < (state.ShieldUntil or 0)),
		IsCloaked = state.IsCloaked,
		Look = state.Look,
		PlanetUpgrades = state.PlanetUpgrades,
		MachineTiers = state.MachineTiers,
		Rates = state.Rates,
		PlanetPosition = state.PlanetPosition,
		TutorialStep = state.TutorialStep or 1,
		TutorialCompleted = state.TutorialCompleted == true,
		TutorialMineCount = state.TutorialMineCount or 0,
		Contracts = state.Contracts or {},
		StarMastery = state.StarMastery or {},
		ComboCount = state.ComboCount or 0,
		ComboMult = state.ComboMult or 1.0,
		BestCombo = state.BestCombo or 0,
		OwnedGamepasses = state.OwnedGamepasses or {},
		DailyStatus = extraModules.Prog.GetDailyCalendarStatus(state),
		OverdriveCharge = math.floor((state.OverdriveCharge or 0) + 0.5),
		OverdriveActive = (os.clock() < (state.OverdriveEndsAt or 0)),
		OverdriveRemaining = math.max(0, (state.OverdriveEndsAt or 0) - os.clock()),
		ReviveTokens = state.ReviveTokens or 0,
		ShapesDestroyed = state.ShapesDestroyed or 0,
		ClaimedMilestones = state.ClaimedMilestones or {},
		ActiveTitle = state.ActiveTitle or "",
		ServerBoostRemaining = math.max(0, (extraModules.ServerBoost.EndsAt or 0) - os.clock()),
		ServerBoostActivator = extraModules.ServerBoost.Activator or "",
	})
end

local function getPlanetScaleFactor(state: PlayerState): number
	local evoSpec = PlanetConfig.GetPlanetEvolutionTier(state.Level or 1)
	local lvlBonus = math.max(0, (state.Level or 1) - 1) * 0.016
	local rankDef = PlanetConfig.PlanetaryRanks[state.RankIndex] or PlanetConfig.PlanetaryRanks[1]
	local rankBonus = rankDef.SizeBonus or 0
	return evoSpec.ScaleMult * (1.0 + math.min(lvlBonus + rankBonus * 0.35, 0.75))
end

local function rebuildPlayerPlanet(player: Player)
	local state = playerStates[player]
	if not state then
		return
	end

	if state.PlanetModel then
		state.PlanetModel:Destroy()
		state.PlanetModel = nil
	end

	if not state.InSpaceArena then
		syncStateToClient(player)
		return
	end

	local scaleFactor = getPlanetScaleFactor(state)
	local evoSpec = PlanetConfig.GetPlanetEvolutionTier(state.Level or 1)

	local model = PlanetGenerator.BuildPlanetModel(
		player.DisplayName,
		state.Look,
		nil,
		nil,
		scaleFactor,
		nil,
		evoSpec.Tier
	)
	model:SetAttribute("OwnerUserId", player.UserId)
	model:SetAttribute("SquadId", playerSquadId[player.UserId] or "")
	model:SetAttribute("IsCloaked", state.IsCloaked)
	model:PivotTo(CFrame.new(state.PlanetPosition))
	model.Parent = planetsFolder

	state.PlanetModel = model
	syncPlanetWorldHUD(state)
	syncStateToClient(player)
end

local function setCharacterVisibility(player: Player, visible: boolean, targetPos: Vector3)
	local char = player.Character
	if not char then
		return
	end
	for _, desc in ipairs(char:GetDescendants()) do
		if desc:IsA("BasePart") then
			if desc:GetAttribute("_OrigTrans") == nil then
				desc:SetAttribute("_OrigTrans", desc.Transparency)
				desc:SetAttribute("_OrigCollide", desc.CanCollide)
			end
			if visible then
				desc.Anchored = false
				desc.Transparency = (desc:GetAttribute("_OrigTrans") :: number?) or 0
				if desc.Name == "HumanoidRootPart" then
					desc.CanCollide = false
				else
					local origCol = desc:GetAttribute("_OrigCollide")
					desc.CanCollide = (origCol == true)
				end
			else
				desc.Transparency = 1
				desc.CanCollide = false
				if desc.Name == "HumanoidRootPart" then
					desc.Anchored = true
				end
			end
		elseif desc:IsA("Decal") then
			if desc:GetAttribute("_OrigTrans") == nil then
				desc:SetAttribute("_OrigTrans", desc.Transparency)
			end
			desc.Transparency = visible and ((desc:GetAttribute("_OrigTrans") :: number?) or 0) or 1
		end
	end

	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		if visible then
			hum.WalkSpeed = 20
			hum.JumpPower = 50
			hum.PlatformStand = false
			hum.AutoRotate = true
			pcall(function()
				hum:ChangeState(Enum.HumanoidStateType.GettingUp)
			end)
		else
			hum.WalkSpeed = 0
			hum.JumpPower = 0
		end
	end

	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		if visible then
			pcall(function()
				player:RequestStreamAroundAsync(targetPos)
			end)
			hrp.Anchored = true
			char:PivotTo(CFrame.new(targetPos))
			task.delay(0.15, function()
				local st = playerStates[player]
				if hrp and hrp.Parent and (not st or not st.InSpaceArena) then
					hrp.Anchored = false
				end
			end)
		else
			hrp.CFrame = CFrame.new(targetPos)
		end
		pcall(function()
			player.ReplicationFocus = visible and nil or hrp
		end)
	end
end

local function syncHiddenCharacterToPlanet(player: Player, pos: Vector3)
	local state = playerStates[player]
	if state and not state.InSpaceArena then
		return
	end
	local char = player.Character
	if not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		hrp.Anchored = true
		hrp.CanCollide = false
		hrp.Transparency = 1
		hrp.CFrame = CFrame.new(pos)
		pcall(function()
			player.ReplicationFocus = hrp
		end)
	end
end

local function applyCharacterMode(player: Player, character: Model)
	task.spawn(function()
		local hrp = character:WaitForChild("HumanoidRootPart", 5)
		local _hum = character:WaitForChild("Humanoid", 5)
		if not character.Parent or not hrp then
			return
		end
		local state = playerStates[player]
		if not state or not state.InSpaceArena then
			setCharacterVisibility(player, true, HUB_LOBBY_SPAWN)
			return
		end
		setCharacterVisibility(player, false, state.PlanetPosition or HUB_LOBBY_SPAWN)
	end)
end

local function enterSpaceArena(player: Player)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup then
		return
	end
	if state.InSpaceArena then
		return
	end

	local spawnPos = getArenaSpawnPos()
	state.InSpaceArena = true
	state.PlanetPosition = spawnPos
	recalculateRates(player, state)
	state.HP = state.MaxHP
	state.ShieldUntil = os.clock() + 4.0
	state.LastDamageTime = os.clock()
	state.LastMoveTime = os.clock()
	state.IsCloaked = false

	setCharacterVisibility(player, false, spawnPos)
	SpaceWorldBuilder.UpdateProceduralChunks({ spawnPos })
	rebuildPlayerPlanet(player)
	extraRemotes.BossEventSync:FireClient(player, extraModules.Boss.GetSyncPayload())
	if extraModules.AdvanceTutorial then
		extraModules.AdvanceTutorial(player, state, "LaunchSpace")
	end

	NotificationEvent:FireClient(
		player,
		"LAUNCHED INTO SPACE ARENA! (4s Spawn Shield Active — Fly & Destroy Shapes!)",
		Color3.fromRGB(56, 235, 255)
	)
end

local function returnPlayerToHub(player: Player, reasonMsg: string?, toastColor: Color3?)
	local state = playerStates[player]
	if not state then
		return
	end
	if #state.StickyBombs > 0 then
		state.StickyBombs = {}
		StickyBombFXEvent:FireAllClients("ClearPlayer", player.UserId, nil)
	end
	state.InSpaceArena = false
	state.IsCloaked = false
	state.HP = state.MaxHP
	state.PlanetPosition = HUB_LOBBY_SPAWN
	if state.PlanetModel then
		state.PlanetModel:Destroy()
		state.PlanetModel = nil
	end

	setCharacterVisibility(player, true, HUB_LOBBY_SPAWN)
	syncStateToClient(player)

	if reasonMsg then
		NotificationEvent:FireClient(player, reasonMsg, toastColor or Color3.fromRGB(56, 235, 255))
	end
end

do
	local pad = cosmosModel:FindFirstChild("SpaceArenaLaunchPad", true)
	if pad and pad:IsA("BasePart") then
		local touchCooldowns: { [Player]: number } = {}
		pad.Touched:Connect(function(hit: BasePart)
			local char = hit and hit.Parent
			local plr = char and Players:GetPlayerFromCharacter(char)
			if not plr then
				return
			end
			local now = os.clock()
			if touchCooldowns[plr] and (now - touchCooldowns[plr]) < 1.5 then
				return
			end
			touchCooldowns[plr] = now
			enterSpaceArena(plr)
		end)
	end
end

-- 4. Player Join / Leave Lifecycle (Initialize State FIRST so Avatar Spawns Walkable in Hub!)
local function onPlayerAdded(player: Player)
	local hubSpawn = Workspace:FindFirstChild("HubSpawnLocation")
	if hubSpawn and hubSpawn:IsA("SpawnLocation") then
		player.RespawnLocation = hubSpawn
	end

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	ls.Parent = player

	local lvlStat = Instance.new("StringValue")
	lvlStat.Name = "Level"
	lvlStat.Value = "1"
	lvlStat.Parent = ls

	local valStat = Instance.new("StringValue")
	valStat.Name = "PlanetValue"
	valStat.Value = "100"
	valStat.Parent = ls

	local rankStat = Instance.new("StringValue")
	rankStat.Name = "Rank"
	rankStat.Value = "Proto-Planetoid"
	rankStat.Parent = ls

	local initialLook = table.clone(PlanetConfig.DefaultPlanetLook)
	initialLook.PlanetName = player.DisplayName .. " Prime"

	-- Player starts at Level 1 with 0 Gems, 0 Minerals, 1 Starter Basic Drone, 5 Drone Slots
	playerStates[player] = {
		HasCompletedSetup = true,
		Resources = {
			Minerals = 0,
			Biomass = 0,
			Energy = 0,
			Tech = 0,
		},
		Gems = 0,
		CosmicShards = 0,
		Level = 1,
		XP = 0,
		XPToNextLevel = PlanetConfig.GetXPForLevel(1),
		UpgradePoints = 0,
		Population = 10.0,
		PlanetValueScore = 100,
		RankIndex = 1,
		HighestRankReached = 1,
		Ascensions = 0,
		MissionIndex = 1,
		OrbsHarvested = 0,
		DronesHatched = 1,
		DroneLevels = 0,
		DroneSlotLevel = 0,
		DronePathClassId = "BasicDrone",
		PlaytimeSeconds = 0,
		ClaimedPlaytimeGifts = {},
		RedeemedCodes = {},
		UnlockedStations = {
			Hub = true,
		},
		UnlockedPlanetSkins = {
			Terrestrial = true,
			Oceanic = true,
			GasGiant = true,
			Volcanic = true,
			CryoGlacial = true,
			Crystalline = true,
			Bioluminescent = true,
			CyberForge = true,
			VoidSingularity = true,
		},
		FreeSpins = 1,
		LastFreeSpinTime = os.clock(),
		ClaimedGroupReward = false,
		ActiveBoosters = {
			YieldBoost = 0,
			GemBoost = 0,
			SpeedBoost = 0,
		},
		ShardUpgrades = {
			PermValue = 0,
			PermGems = 0,
			ExtraDroneSlots = 0,
			PermSpeed = 0,
		},
		Companions = {
			{
				Uid = "Drone_PathMain",
				Id = "BasicDrone",
				Level = 1,
				IsGolden = false,
				Equipped = true,
			},
		},
		MaxEquippedDrones = PlanetConfig.BaseDroneSlots or 1,
		ShapesDestroyed = 0,
		ReviveTokens = 0,
		ClaimedMilestones = {},
		ActiveTitle = "",
		OverdriveCharge = 0,
		OverdriveEndsAt = 0,
		Look = initialLook,
		SpeciesId = "Terranauts",
		UnlockedEvolutions = {
			Awakening = true,
		},
		ActiveEvolutionId = "Awakening",
		PlanetUpgrades = {
			HealthRegen = 0,
			MaxHealth = 0,
			BodyDamage = 0,
			BulletSpeed = 0,
			BulletPenetration = 0,
			DroneAttackDamage = 0,
			DroneReloadSpeed = 0,
			MovementSpeed = 0,
		},
		MachineTiers = {},
		Rates = {
			Gems = 0,
			Minerals = 0,
			Biomass = 0,
			Energy = 0,
			Tech = 0,
			FlightSpeed = 135,
			DrillPower = 0,
			DroneDamage = 0,
			DroneDamageMult = 1.0,
			FireCooldown = 0.45,
			DrillSpeed = 1.15,
			MaxHP = 150,
			HealthRegenRate = 5,
			BodyDamage = 24,
			BulletSpeedMult = 1.0,
			PenetrationMult = 1.0,
			GlobalYieldMult = 1.0,
			GemMultiplier = 1.0,
			CompanionMult = 1.0,
			InHubSanctuary = true,
			ActiveDistrictName = "",
			CurrentSectorName = "Hub Observation Deck",
			CurrentZoneTier = 1,
			CurrentZoneReqDrill = 1,
		},
		InSpaceArena = false,
		HP = 150,
		MaxHP = 150,
		ShieldUntil = 0,
		LastDamageTime = 0,
		Kills = 0,
		Killstreak = 0,
		TotalScore = 0,
		BestLevel = 1,
		BestScore = 0,
		IsCloaked = false,
		LastMoveTime = os.clock(),
		LastRamTime = 0,
		PlanetPosition = HUB_LOBBY_SPAWN,
		PlanetModel = nil,
		LockedTarget = nil,
		LastDrillWarnTime = 0,
		LastFireTime = 0,
		DroneFireTimes = {},
		StickyBombs = {},
	}
	local stRef = playerStates[player]
	local savedProfile = extraModules.Data.LoadProfile(player)
	if savedProfile then
		extraModules.Data.ApplyProfile(stRef, savedProfile)
		if stRef._SavedBiome and PlanetConfig.PlanetTypes[stRef._SavedBiome] then
			local pt = PlanetConfig.PlanetTypes[stRef._SavedBiome]
			stRef.Look.Biome = pt.Id
			stRef.Look.PlanetType = pt.Id
			stRef.Look.WaterColor = pt.DefaultColors.WaterColor
			stRef.Look.LandColor = pt.DefaultColors.LandColor
			stRef.Look.TreeColor = pt.DefaultColors.TreeColor
			stRef.Look.RockColor = pt.DefaultColors.RockColor
			stRef.Look.AtmosphereColor = pt.DefaultColors.AtmosphereColor
			stRef.Look.CloudColor = pt.DefaultColors.CloudColor
			stRef.Look.RingColor = pt.DefaultColors.RingColor
		end
	end
	extraModules.Prog.InitPlayerProgression(stRef)
	extraModules.Store.CheckOwnedGamepasses(player, stRef)
	if extraModules.EnforceDroneCap then
		extraModules.EnforceDroneCap(stRef)
	end

	player.CharacterAdded:Connect(function(char)
		applyCharacterMode(player, char)
	end)
	if player.Character then
		applyCharacterMode(player, player.Character)
	end

	syncStateToClient(player)
	local sbRem = math.max(0, (extraModules.ServerBoost.EndsAt or 0) - os.clock())
	if sbRem > 1 then
		extraRemotes.ServerBoostSync:FireClient(player, {
			Remaining = sbRem,
			Activator = extraModules.ServerBoost.Activator or "",
		})
	end
	task.delay(3.0, extraModules.GlobalLB.RefreshAll)

	local dailySt = extraModules.Prog.GetDailyCalendarStatus(stRef)
	if dailySt.CanClaimToday then
		task.delay(2.5, function()
			if player.Parent == Players then
				NotificationEvent:FireClient(
					player,
					string.format("📅 DAILY LOGIN REWARD READY (Day %d)! Visit Chrono Keeper or open DAILY!", dailySt.NextDayIndex),
					Color3.fromRGB(92, 248, 175)
				)
			end
		end)
	end
end

local function removePlayerFromSquad(uid: number)
	local sqId = playerSquadId[uid]
	playerSquadId[uid] = nil
	pendingSquadInvites[uid] = nil
	if not sqId then
		return
	end
	local sq = squadsById[sqId]
	if not sq then
		return
	end
	for idx = #sq.Members, 1, -1 do
		if sq.Members[idx] == uid then
			table.remove(sq.Members, idx)
		end
	end
	if #sq.Members == 0 then
		squadsById[sqId] = nil
		if nestControl.OwnerSquadId == sqId then
			nestControl.OwnerSquadId = ""
		end
	elseif sq.LeaderId == uid then
		sq.LeaderId = sq.Members[1]
	end
end

local function onPlayerRemoving(player: Player)
	removePlayerFromSquad(player.UserId)
	if nestControl.OwnerUserId == player.UserId then
		nestControl.OwnerUserId = 0
		nestControl.OwnerName = ""
		nestControl.OwnerSquadId = ""
		nestControl.Progress = 0
	end
	local state = playerStates[player]
	if state then
		extraModules.GlobalLB.UpdatePlayerRecords(player, state, true)
		extraModules.Data.SaveProfile(player, state)
		state.StickyBombs = {}
		if state.PlanetModel then
			state.PlanetModel:Destroy()
		end
	end
	StickyBombFXEvent:FireAllClients("ClearPlayer", player.UserId)
	playerStates[player] = nil
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
extraModules.Data.BindAutoSave(playerStates)
extraModules.GlobalLB.Start(cosmosModel, playerStates)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, p)
end

-- 5. Remote Event Handlers

RequestInitialStateEvent.OnServerEvent:Connect(function(player: Player)
	syncStateToClient(player)
	extraRemotes.BossEventSync:FireClient(player, extraModules.Boss.GetSyncPayload())
end)

EnterSpaceArenaEvent.OnServerEvent:Connect(function(player: Player)
	enterSpaceArena(player)
end)

ReturnToHubEvent.OnServerEvent:Connect(function(player: Player)
	returnPlayerToHub(player, "Returned to Hub Observation Deck!", Color3.fromRGB(0, 235, 255))
end)

FlightSyncEvent.OnServerEvent:Connect(function(player: Player, newPos: Vector3, yawAngle: number, bankRoll: number?, bankPitch: number?)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or not state.InSpaceArena then
		return
	end
	if typeof(newPos) == "Vector3" and newPos.X == newPos.X then
		local clampedPos = Vector3.new(
			math.clamp(newPos.X, -6000, 6000),
			math.clamp(newPos.Y, -1200, 1200),
			math.clamp(newPos.Z, -6000, 6000)
		)
		local now = os.clock()
		local moved = (clampedPos - state.PlanetPosition).Magnitude
		if moved > 0.45 then
			state.LastMoveTime = now
			if moved > 1.2 and state.IsCloaked then
				state.IsCloaked = false
				if state.PlanetModel then
					state.PlanetModel:SetAttribute("IsCloaked", false)
				end
			end
		else
			-- Check if main equipped drone can cloak when stationary (StalkerDrone!)
			local hasCloak = false
			for _, d in ipairs(state.Companions) do
				if d.Equipped then
					local cDef = PlanetConfig.Companions[d.Id]
					if cDef and cDef.CloaksWhenStill then
						hasCloak = true
						break
					end
				end
			end
			if hasCloak and (now - state.LastMoveTime) >= 1.8 and not state.IsCloaked then
				state.IsCloaked = true
				if state.PlanetModel then
					state.PlanetModel:SetAttribute("IsCloaked", true)
				end
			end
		end

		state.PlanetPosition = clampedPos
		syncHiddenCharacterToPlanet(player, clampedPos)
		if state.PlanetModel then
			local spin = (type(yawAngle) == "number" and yawAngle == yawAngle) and yawAngle or 0
			local roll = (type(bankRoll) == "number" and bankRoll == bankRoll) and bankRoll or 0
			local pitch = (type(bankPitch) == "number" and bankPitch == bankPitch) and bankPitch or 0
			state.PlanetModel:PivotTo(CFrame.new(clampedPos) * CFrame.Angles(pitch, spin, math.rad(8) + roll))
		end
	end
end)

-- A. Planet Skin Selection Handler (Clean 9 Imported Planet Models, No Confusing 2D Customizer!)
local function applyBiomeSkin(state: PlayerState, biomeId: string): boolean
	local pt = PlanetConfig.PlanetTypes[biomeId]
	if not pt then
		return false
	end
	state.Look.Biome = pt.Id
	state.Look.WaterColor = table.clone(pt.DefaultColors.WaterColor)
	state.Look.LandColor = table.clone(pt.DefaultColors.LandColor)
	state.Look.TreeColor = table.clone(pt.DefaultColors.TreeColor)
	state.Look.RockColor = table.clone(pt.DefaultColors.RockColor)
	state.Look.AtmosphereColor = table.clone(pt.DefaultColors.AtmosphereColor)
	state.Look.CloudColor = table.clone(pt.DefaultColors.CloudColor)
	state.Look.RingColor = table.clone(pt.DefaultColors.RingColor)
	state.Look.WaterMaterial = pt.DefaultMaterials.WaterMaterial
	state.Look.LandMaterial = pt.DefaultMaterials.LandMaterial
	state.Look.RockMaterial = pt.DefaultMaterials.RockMaterial
	return true
end

SelectPlanetSkinEvent.OnServerEvent:Connect(function(player: Player, skinId: string)
	local state = playerStates[player]
	if not state or type(skinId) ~= "string" then
		return
	end
	if applyBiomeSkin(state, skinId) then
		local pt = PlanetConfig.PlanetTypes[skinId]
		rebuildPlayerPlanet(player)
		NotificationEvent:FireClient(
			player,
			string.format("🪐 Equipped Planet Skin: %s!", pt and pt.Name or skinId),
			Color3.fromRGB(95, 225, 255)
		)
	end
end)

UpdateCustomizationEvent.OnServerEvent:Connect(function(player: Player, newLook: any)
	local state = playerStates[player]
	if not state or type(newLook) ~= "table" then
		return
	end
	if type(newLook.Biome) == "string" then
		applyBiomeSkin(state, newLook.Biome)
		rebuildPlayerPlanet(player)
	end
end)

-- C. Finalize Setup (Instant Spawn at Hub Plaza)
FinalizeSetupEvent.OnServerEvent:Connect(function(player: Player, _finalPlanetName: string?)
	local state = playerStates[player]
	if not state or state.HasCompletedSetup then
		return
	end
	state.HasCompletedSetup = true
	state.PlanetPosition = HUB_SPAWN_POS
	syncStateToClient(player)
end)

-- E. Planet Value Upgrade Handler (Supports 1x or Buy Max!)
UpgradePlanetValueEvent.OnServerEvent:Connect(function(player: Player, upgradeId: string, buyMax: boolean?)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(upgradeId) ~= "string" then
		return
	end

	local upgDef = nil
	for _, u in ipairs(PlanetConfig.PlanetUpgrades) do
		if u.Id == upgradeId then
			upgDef = u
			break
		end
	end
	if not upgDef then
		return
	end

	local currentLvl = state.PlanetUpgrades[upgradeId] or 0
	if currentLvl >= upgDef.MaxLevel then
		NotificationEvent:FireClient(player, "Maximum Upgrade Level Reached!", Color3.fromRGB(255, 215, 80))
		return
	end

	local boughtLevels = 0
	local maxIterations = buyMax and (upgDef.MaxLevel - currentLvl) or 1

	for _ = 1, maxIterations do
		local lvl = (state.PlanetUpgrades[upgradeId] or 0)
		if lvl >= upgDef.MaxLevel then
			break
		end

		if (state.UpgradePoints or 0) >= 1 then
			state.UpgradePoints -= 1
			state.PlanetUpgrades[upgradeId] = lvl + 1
			boughtLevels += 1
		else
			break
		end
	end

	if boughtLevels == 0 then
		NotificationEvent:FireClient(player, "⭐ Need Stat Points! Level up your Planet to earn points (Max 33 by Lv.45)!", Color3.fromRGB(255, 95, 95))
		return
	end

	rebuildPlayerPlanet(player)
	extraRemotes.SoundCue:FireClient(player, "Purchase", 1.08)
	if extraModules.AdvanceTutorial then
		extraModules.AdvanceTutorial(player, state, "SpendStat")
	end
	NotificationEvent:FireClient(
		player,
		string.format("⬆️ %s Upgraded to %d / 7!", upgDef.Name, state.PlanetUpgrades[upgradeId]),
		Color3.fromRGB(110, 255, 165)
	)
end)

-- F. Hub Machine Overclock / Tier Upgrade Handler (Unused - machines removed)
UpgradeMachineEvent.OnServerEvent:Connect(function(_player: Player, _machineId: string, _buyMax: boolean?)
	return
end)

-- G1. Unlock a Deep-Space Outpost Station's Warp Gate (Costs 💎 Star Gems!)
UnlockSpaceStationEvent.OnServerEvent:Connect(function(player: Player, stationId: string)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(stationId) ~= "string" then
		return
	end

	local stDef = nil
	for _, st in ipairs(PlanetConfig.SpaceStations) do
		if st.Id == stationId then
			stDef = st
			break
		end
	end
	if not stDef then
		return
	end

	if state.UnlockedStations[stationId] then
		NotificationEvent:FireClient(player, "Warp Gate is already unlocked!", Color3.fromRGB(110, 245, 165))
		return
	end

	recalculateRates(player, state)

	local gemCost = stDef.GemCost or 0
	if state.Gems < gemCost then
		NotificationEvent:FireClient(
			player,
			string.format(
				"💎 Need %s Star Gems to unlock %s Warp Gate! (Have: %s💎)",
				PlanetConfig.FormatNumber(gemCost),
				stDef.ShortName,
				PlanetConfig.FormatNumber(state.Gems)
			),
			Color3.fromRGB(255, 95, 95)
		)
		return
	end

	state.Gems -= gemCost
	state.UnlockedStations[stationId] = true
	syncStateToClient(player)

	NotificationEvent:FireClient(
		player,
		string.format("🛰️ WARP GATE UNLOCKED: %s! (%s)", stDef.Name, stDef.StationUnlockPerk),
		stDef.Color
	)
end)

-- G2. Teleport to an Unlocked Space Station Warp Gate
WarpToSectorEvent.OnServerEvent:Connect(function(player: Player, stationId: string)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(stationId) ~= "string" then
		return
	end

	local targetStation = nil
	for _, st in ipairs(PlanetConfig.SpaceStations) do
		if st.Id == stationId then
			targetStation = st
			break
		end
	end
	if not targetStation then
		return
	end

	if not state.UnlockedStations[stationId] and not targetStation.UnlockedByDefault then
		NotificationEvent:FireClient(
			player,
			string.format(
				"🔒 Unlock %s Warp Gate first (%s 💎 Star Gems)!",
				targetStation.ShortName,
				PlanetConfig.FormatNumber(targetStation.GemCost)
			),
			Color3.fromRGB(255, 95, 95)
		)
		return
	end

	if stationId == "Hub" then
		returnPlayerToHub(player, "Warped to The Hub Observation Deck!", Color3.fromRGB(0, 235, 255))
		return
	end

	if not state.InSpaceArena then
		state.InSpaceArena = true
		state.ShieldUntil = os.clock() + 4.0
		state.HP = state.MaxHP
	end
	state.PlanetPosition = targetStation.Position + Vector3.new(0, 18, 85)
	setCharacterVisibility(player, false, state.PlanetPosition)
	SpaceWorldBuilder.UpdateProceduralChunks({ state.PlanetPosition })
	rebuildPlayerPlanet(player)

	NotificationEvent:FireClient(
		player,
		string.format("🌀 WARPED TO %s!", string.upper(targetStation.Name)),
		targetStation.Color
	)
end)

-- H1. Orbital Drone Foundry Roll Handler (Costs APPROPRIATE RESOURCES — NOT Gems!)
HatchCompanionPodEvent.OnServerEvent:Connect(function(player: Player, podId: string, hatchThree: boolean?)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(podId) ~= "string" then
		return
	end

	local podDef = nil
	for _, p in ipairs(PlanetConfig.CompanionPods) do
		if p.Id == podId then
			podDef = p
			break
		end
	end
	if not podDef then
		return
	end

	local count = hatchThree and 3 or 1
	local costTable = podDef.Cost or { Minerals = 25 }

	-- Verify player has enough harvested Space Resources
	for resKey, baseAmt in pairs(costTable) do
		local reqAmt = baseAmt * count
		local haveAmt = (state.Resources :: any)[resKey] or 0
		if haveAmt < reqAmt then
			local rMeta = PlanetConfig.ResourceMeta and PlanetConfig.ResourceMeta[resKey]
			local rName = rMeta and rMeta.Name or resKey
			NotificationEvent:FireClient(
				player,
				string.format(
					"Need %s %s to roll %dx %s! (Mine asteroids in space!)",
					PlanetConfig.FormatNumber(reqAmt),
					rName,
					count,
					podDef.Name
				),
				Color3.fromRGB(255, 95, 95)
			)
			return
		end
	end

	if #state.Companions + count > 50 then
		NotificationEvent:FireClient(
			player,
			"Drone Hangar is full (50/50)! Fuse Golden Drones or salvage extras first.",
			Color3.fromRGB(255, 175, 55)
		)
		return
	end

	-- Deduct Space Resources
	for resKey, baseAmt in pairs(costTable) do
		(state.Resources :: any)[resKey] -= (baseAmt * count)
	end

	local gpMultRoll = extraModules.Store.GetGamepassMultipliers(state)
	local hatchedNames = {}
	for _ = 1, count do
		local function getEntryWeight(entry: any): number
			local w = entry.Weight or 10
			if gpMultRoll.LuckyRoll then
				local cD = PlanetConfig.Companions[entry.Id]
				local r = cD and cD.Rarity
				if r == "Mythic" then
					w *= 2.5
				elseif r == "Legendary" then
					w *= 2.0
				elseif r == "Epic" then
					w *= 1.5
				end
			end
			return w
		end
		local totalWeight = 0
		for _, entry in ipairs(podDef.Pool) do
			totalWeight += getEntryWeight(entry)
		end
		local roll = math.random() * totalWeight
		local pickedId = podDef.Pool[1].Id
		local acc = 0
		for _, entry in ipairs(podDef.Pool) do
			acc += getEntryWeight(entry)
			if roll <= acc then
				pickedId = entry.Id
				break
			end
		end

		nextCompanionUid += 1
		local uid = "Drone_" .. tostring(nextCompanionUid)
		local autoEquip = (getEquippedCount(state) < state.MaxEquippedDrones)
		local startLvl = (podDef :: any).StartLevel or 1
		local isGold = ((podDef :: any).GiveGolden == true)

		table.insert(state.Companions, {
			Uid = uid,
			Id = pickedId,
			Level = startLvl,
			IsGolden = isGold,
			Equipped = autoEquip,
		})
		state.DronesHatched += 1

		local cDef = PlanetConfig.Companions[pickedId]
		if cDef then
			table.insert(hatchedNames, string.format("%s%s Lv.%d", isGold and "★ " or "", cDef.Name, startLvl))
		end
	end

	syncStateToClient(player)
	NotificationEvent:FireClient(
		player,
		string.format("ROLLED DRONE: %s!", table.concat(hatchedNames, ", ")),
		podDef.Color
	)
end)

-- H2. Drone Fleet Management (LevelUp, EquipBest, ToggleEquip, CraftGolden, Delete)
CompanionActionEvent.OnServerEvent:Connect(function(player: Player, action: string, targetUid: string?)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(action) ~= "string" then
		return
	end

	if action == "LevelUp" and type(targetUid) == "string" then
		for _, d in ipairs(state.Companions) do
			if d.Uid == targetUid then
				local curLvl = d.Level or 1
				if curLvl >= PlanetConfig.MaxDroneLevel then
					NotificationEvent:FireClient(player, "Drone is already at Maximum Level (Lv.25)!", Color3.fromRGB(255, 215, 75))
					return
				end
				local cost = PlanetConfig.GetDroneLevelUpCost(d.Id, curLvl)
				for rKey, reqAmt in pairs(cost) do
					local haveAmt = (state.Resources :: any)[rKey] or 0
					if haveAmt < reqAmt then
						local rMeta = PlanetConfig.ResourceMeta and PlanetConfig.ResourceMeta[rKey]
						local rName = rMeta and rMeta.Name or rKey
						NotificationEvent:FireClient(
							player,
							string.format("Need %s %s to level up this Drone!", PlanetConfig.FormatNumber(reqAmt), rName),
							Color3.fromRGB(255, 95, 95)
						)
						return
					end
				end
				for rKey, reqAmt in pairs(cost) do
					(state.Resources :: any)[rKey] -= reqAmt
				end
				d.Level = curLvl + 1
				state.DroneLevels += 1
				local cDef = PlanetConfig.Companions[d.Id]
				local newStats = PlanetConfig.GetDroneStats(d.Id, d.Level, d.IsGolden)
				syncStateToClient(player)
				NotificationEvent:FireClient(
					player,
					string.format(
						"DRONE LEVEL UP! %s -> Lv.%d (%d DMG • %d Drill Power)",
						cDef and cDef.Name or "Drone",
						d.Level,
						newStats.Damage,
						newStats.DrillPower
					),
					Color3.fromRGB(75, 235, 155)
				)
				return
			end
		end
	elseif action == "EquipBest" then
		for _, d in ipairs(state.Companions) do
			d.Equipped = false
		end
		table.sort(state.Companions, function(a, b)
			local sa = PlanetConfig.GetDroneStats(a.Id, a.Level, a.IsGolden)
			local sb = PlanetConfig.GetDroneStats(b.Id, b.Level, b.IsGolden)
			if sa.Damage ~= sb.Damage then
				return sa.Damage > sb.Damage
			end
			return sa.DrillPower > sb.DrillPower
		end)
		for i = 1, math.min(#state.Companions, state.MaxEquippedDrones) do
			state.Companions[i].Equipped = true
		end
		syncStateToClient(player)
		NotificationEvent:FireClient(player, "Equipped your highest-damage Orbital Drones!", Color3.fromRGB(85, 240, 165))
	elseif action == "ToggleEquip" and type(targetUid) == "string" then
		for _, d in ipairs(state.Companions) do
			if d.Uid == targetUid then
				if d.Equipped then
					d.Equipped = false
				else
					if getEquippedCount(state) >= state.MaxEquippedDrones then
						NotificationEvent:FireClient(
							player,
							string.format("Max Drone Slots (%d/%d) full! Upgrade Drone Slots with Star Gems!", state.MaxEquippedDrones, state.MaxEquippedDrones),
							Color3.fromRGB(255, 165, 65)
						)
						return
					end
					d.Equipped = true
				end
				break
			end
		end
		syncStateToClient(player)
	elseif action == "CraftGolden" then
		-- Fuse any 3 non-golden identical drones into 1 Golden Drone (1.85x stronger, keeps highest Level!)
		local countsById: { [string]: { number } } = {}
		for idx, d in ipairs(state.Companions) do
			if not d.IsGolden then
				countsById[d.Id] = countsById[d.Id] or {}
				table.insert(countsById[d.Id], idx)
			end
		end
		local craftedCount = 0
		for _, indices in pairs(countsById) do
			while #indices >= 3 do
				local i3 = table.remove(indices) :: number
				local i2 = table.remove(indices) :: number
				local i1 = table.remove(indices) :: number
				local bestLvl = math.max(state.Companions[i1].Level or 1, state.Companions[i2].Level or 1, state.Companions[i3].Level or 1)
				state.Companions[i1].IsGolden = true
				state.Companions[i1].Level = bestLvl
				state.Companions[i2].Uid = "REMOVE"
				state.Companions[i3].Uid = "REMOVE"
				craftedCount += 1
			end
		end
		if craftedCount > 0 then
			local cleaned = {}
			for _, d in ipairs(state.Companions) do
				if d.Uid ~= "REMOVE" then
					table.insert(cleaned, d)
				end
			end
			state.Companions = cleaned
			syncStateToClient(player)
			NotificationEvent:FireClient(
				player,
				string.format("FUSED %d GOLDEN DRONE(S) (1.85x All Stats)!", craftedCount),
				Color3.fromRGB(255, 215, 55)
			)
		else
			NotificationEvent:FireClient(
				player,
				"Need 3 identical non-golden Drones to fuse into a Golden Drone!",
				Color3.fromRGB(255, 110, 95)
			)
		end
	elseif action == "Delete" and type(targetUid) == "string" then
		for idx, d in ipairs(state.Companions) do
			if d.Uid == targetUid then
				table.remove(state.Companions, idx)
				break
			end
		end
		syncStateToClient(player)
	end
end)

-- H2B. Upgrade Drone Slots Using Star Gems (Free Max: 2) or Prompt Pass for Slots #3 & #4 (Hard Max: 4)
BuyDroneSlotEvent.OnServerEvent:Connect(function(player: Player, purchaseType: string?)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup then
		return
	end
	if purchaseType == "Robux" then
		local owned = state.OwnedGamepasses or {}
		if not owned.DroneSlot3 then
			extraModules.Store.HandleStoreRequest(player, state, "Gamepass", "DroneSlot3")
		elseif not owned.DroneSlot4 then
			extraModules.Store.HandleStoreRequest(player, state, "Gamepass", "DroneSlot4")
		else
			NotificationEvent:FireClient(player, "All Gamepass Drone Slots (#3 & #4) are already unlocked!", Color3.fromRGB(255, 215, 75))
		end
		return
	end

	local nextSlotIdx = (state.DroneSlotLevel or 0) + 1
	local upgDef = PlanetConfig.DroneSlotUpgrades and PlanetConfig.DroneSlotUpgrades[nextSlotIdx]
	if not upgDef then
		NotificationEvent:FireClient(
			player,
			"Free Drone Slot Max (2/2) unlocked! Get Slots #3 & #4 in the STORE tab!",
			Color3.fromRGB(255, 215, 75)
		)
		return
	end

	if state.Gems < upgDef.GemCost then
		NotificationEvent:FireClient(
			player,
			string.format("Need %s Star Gems to unlock %s! (Have: %s Gems)", PlanetConfig.FormatNumber(upgDef.GemCost), upgDef.Title, PlanetConfig.FormatNumber(state.Gems)),
			Color3.fromRGB(255, 95, 95)
		)
		return
	end

	state.Gems -= upgDef.GemCost
	state.DroneSlotLevel = nextSlotIdx
	recalculateRates(player, state)
	syncStateToClient(player)

	NotificationEvent:FireClient(
		player,
		string.format("UNLOCKED %s! Max Equipped Drones: %d / 4!", string.upper(upgDef.Title), state.MaxEquippedDrones),
		Color3.fromRGB(56, 225, 255)
	)
end)

-- H2C. Hold-Left-Click Mouse-Aim Fire Handler (Asteroids or Rival Player Planets!)
local function setModelVisibility(model: Model, visible: boolean)
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			if desc:GetAttribute("_SavedOrigTrans") == nil then
				desc:SetAttribute("_SavedOrigTrans", desc.Transparency)
			end
			if visible then
				local orig = tonumber(desc:GetAttribute("_SavedOrigTrans")) or 0
				desc.Transparency = orig
			else
				desc.Transparency = 1
			end
		elseif desc:IsA("BillboardGui") or desc:IsA("PointLight") or desc:IsA("ParticleEmitter") then
			desc.Enabled = visible
		end
	end
end

local function respawnNodeAtRandomPos(savedModel: Model, savedRoot: BasePart, savedMaxHP: number)
	if not savedModel or not savedModel.Parent or not savedRoot then
		return
	end
	local myR: number
	local minR: number
	local maxR: number
	local yRange: number
	if savedModel:GetAttribute("IsDestructibleStar") == true then
		myR = tonumber(savedModel:GetAttribute("StarRadius")) or 160
		minR = 950
		maxR = 4150
		yRange = 420
	elseif savedModel:GetAttribute("IsBreakablePlanet") == true then
		myR = tonumber(savedModel:GetAttribute("CelestialRadius")) or (savedRoot.Size.X * 0.65)
		minR = 650
		maxR = 3850
		yRange = 300
	elseif savedModel.Parent and savedModel.Parent.Name == "SpaceChunk_CenterNest" then
		myR = math.max(18, savedRoot.Size.X * 0.6)
		minR = 145
		maxR = 320
		yRange = 36
	else
		myR = math.max(12, savedRoot.Size.X * 0.6)
		minR = 420
		maxR = 3400
		yRange = 180
	end
	local newPos = SpaceWorldBuilder.FindSafeRandomCelestialPos(myR, minR, maxR, yRange, savedModel)
	savedModel:PivotTo(CFrame.new(newPos))
	savedModel:SetAttribute("HP", savedMaxHP)
	savedRoot:SetAttribute("HP", savedMaxHP)
	savedModel:SetAttribute("Available", true)
	savedRoot:SetAttribute("Available", true)
	setModelVisibility(savedModel, true)
end

local function getSquadAssistMult(player: Player, state: PlayerState): number
	local sqId = playerSquadId[player.UserId]
	if not sqId or not state.InSpaceArena then
		return 1.0
	end
	local sq = squadsById[sqId]
	if not sq then
		return 1.0
	end
	for _, memUid in ipairs(sq.Members) do
		if memUid ~= player.UserId then
			local mate = Players:GetPlayerByUserId(memUid)
			local mState = mate and playerStates[mate]
			if mState and mState.InSpaceArena and (mState.PlanetPosition - state.PlanetPosition).Magnitude <= 500 then
				return 1.15
			end
		end
	end
	return 1.0
end

local function grantPlayerXP(player: Player, state: PlayerState, xpGain: number): boolean
	local mMult = extraModules.Prog.GetMasteryMultipliers(state)
	local gpMult = extraModules.Store.GetGamepassMultipliers(state)
	local sbMult = extraModules.GetServerBoostMult and extraModules.GetServerBoostMult() or 1.0
	local nestMult = doesPlayerHoldNest(player) and 1.35 or 1.0
	local squadMult = getSquadAssistMult(player, state)
	local cleanXP = math.max(0, math.floor(xpGain * mMult.XP * gpMult.XP * sbMult * nestMult * squadMult + 0.5))
	state.XP += cleanXP
	state.TotalScore += cleanXP

	local prevEvo = PlanetConfig.GetPlanetEvolutionTier(state.Level)
	local leveledUp = false
	local levelsGainedNow = 0
	local maxLv = PlanetConfig.MaxPlayerLevel or 45
	while state.Level < maxLv and state.XP >= PlanetConfig.GetXPForLevel(state.Level) do
		state.XP -= PlanetConfig.GetXPForLevel(state.Level)
		state.Level += 1
		levelsGainedNow += 1
		local pts = PlanetConfig.GetStatPointsForLevelUp(state.Level)
		state.UpgradePoints = (state.UpgradePoints or 0) + pts
		leveledUp = true

		local evoUnlockMsg = ""
		if state.Level == 5 then
			evoUnlockMsg = " | TIER 1 DRONE CLASS UNLOCKED!"
		elseif state.Level == 15 then
			evoUnlockMsg = " | TIER 2 DRONE CLASS UNLOCKED!"
		elseif state.Level == 30 then
			evoUnlockMsg = " | TIER 3 APEX DRONE UNLOCKED!"
		end
		NotificationEvent:FireClient(
			player,
			string.format("⭐ LEVEL UP! Level %d (+%d Stat Pt)%s", state.Level, pts, evoUnlockMsg),
			Color3.fromRGB(255, 225, 75)
		)
	end
	if state.Level >= maxLv then
		state.XP = math.min(state.XP, PlanetConfig.GetXPForLevel(maxLv))
	end
	state.XPToNextLevel = PlanetConfig.GetXPForLevel(state.Level)
	state.BestLevel = math.max(state.BestLevel or 1, state.Level)
	state.BestScore = math.max(state.BestScore or 0, math.floor(math.max(state.TotalScore or 0, state.PlanetValueScore or 0)))
	if leveledUp then
		local newEvo = PlanetConfig.GetPlanetEvolutionTier(state.Level)
		if newEvo.Tier > prevEvo.Tier then
			extraRemotes.SoundCue:FireClient(player, "ClassEvolve", 1.12)
			NotificationEvent:FireClient(
				player,
				string.format("🌍 PLANET EVOLVED TO TIER %d: %s! Larger Planet & New Orbital Rings!", newEvo.Tier, string.upper(newEvo.Name)),
				Color3.fromRGB(85, 245, 255)
			)
		else
			extraRemotes.SoundCue:FireClient(player, "LevelUp", 1.0)
		end
		local doneContracts = extraModules.Prog.RecordContractProgress(state, "LevelsGained", levelsGainedNow)
		for _, cTitle in ipairs(doneContracts) do
			extraRemotes.SoundCue:FireClient(player, "ContractComplete", 1.0)
			NotificationEvent:FireClient(player, "🎯 CONTRACT READY TO CLAIM: " .. cTitle .. "!", Color3.fromRGB(78, 245, 165))
		end
		rebuildPlayerPlanet(player)
		extraModules.GlobalLB.UpdatePlayerRecords(player, state)
		if extraModules.CheckMilestones then
			extraModules.CheckMilestones(player, state)
		end
		task.delay(1.5, extraModules.GlobalLB.RefreshAll)
	end
	return leveledUp
end

extraModules.AdvanceTutorial = function(player: Player, state: PlayerState, actionKey: string)
	local advanced, spec, isAllDone = extraModules.Prog.AdvanceTutorialIfMatch(state, actionKey)
	if not advanced or not spec then
		return
	end
	if spec.RewardMinerals and spec.RewardMinerals > 0 then
		state.Resources.Minerals += spec.RewardMinerals
	end
	if spec.RewardGems and spec.RewardGems > 0 then
		state.Gems += spec.RewardGems
	end
	if spec.RewardSpins and spec.RewardSpins > 0 then
		state.FreeSpins = (state.FreeSpins or 0) + spec.RewardSpins
	end
	if spec.RewardXP and spec.RewardXP > 0 then
		grantPlayerXP(player, state, spec.RewardXP)
	end
	extraRemotes.SoundCue:FireClient(player, isAllDone and "ClassEvolve" or "ContractComplete", 1.06)
	local banner = isAllDone
		and string.format("🎓 ACADEMY GRADUATED! Final Bonus: +%d XP, +%d Minerals, +%d 💎 & +1 Spin!", spec.RewardXP, spec.RewardMinerals, spec.RewardGems)
		or string.format("📘 STEP %d COMPLETE (%s)! +%d XP, +%d Minerals, +%d 💎!", spec.Step, spec.Title, spec.RewardXP, spec.RewardMinerals, spec.RewardGems)
	NotificationEvent:FireClient(player, banner, Color3.fromRGB(72, 248, 195))
	syncStateToClient(player)
end

local function awardDestroyedNodeLoot(player: Player, state: PlayerState, collectible: Model, root: BasePart)
	local nodeTitle = (root:GetAttribute("NodeTitle") :: string) or "Space Shape"
	local resType = (root:GetAttribute("ResourceType") :: string) or "Meteorite"
	local rareTier = tostring(root:GetAttribute("RareTier") or collectible:GetAttribute("RareTier") or "")
	local isGreen = (root:GetAttribute("IsRadiantGreen") == true) or (collectible:GetAttribute("IsRadiantGreen") == true) or (rareTier ~= "")
	local matDef = (PlanetConfig.MaterialNodes and PlanetConfig.MaterialNodes[resType])
		or (PlanetConfig.MaterialNodes and PlanetConfig.MaterialNodes.Meteorite)
		or PlanetConfig.MaterialNodes.Iron
	local baseYield = (root:GetAttribute("BaseResourceYield") :: number) or 14
	local rawXP = math.max(8, (root:GetAttribute("XPReward") :: number) or matDef.BaseXP or 20)

	local gpMult = extraModules.Store.GetGamepassMultipliers(state)
	local combo = extraModules.Prog.RegisterComboHit(state, os.clock())
	local comboMult = state.ComboMult or 1.0

	local nestLootMult = doesPlayerHoldNest(player) and 1.25 or 1.0
	local yieldMult = math.max(1.0, state.Rates.GlobalYieldMult) * comboMult * nestLootMult
	local resGain = math.max(4, math.floor(baseYield * yieldMult * (0.9 + math.random() * 0.25)))
	local xpGain = math.max(8, math.floor(rawXP * comboMult + 0.5))

	local gemGain = 0
	local gemChance = isGreen and 1.0 or (matDef.GemChance or 0.5)
	if math.random() <= gemChance then
		local gMin = (root:GetAttribute("GemMin") :: number) or 1
		local gMax = (root:GetAttribute("GemMax") :: number) or 3
		local gemMult = math.max(1.0, state.Rates.GemMultiplier or 1.0)
		local luckyRareMult = (isGreen and gpMult.LuckyRoll) and 1.5 or 1.0
		gemGain = math.max(1, math.floor(math.random(gMin, gMax) * gemMult * luckyRareMult * nestLootMult + 0.5))
		state.Gems += gemGain
	end

	state.OrbsHarvested += 1
	state.ShapesDestroyed = (state.ShapesDestroyed or 0) + 1
	state.Resources.Minerals += resGain
	local leveledUp = grantPlayerXP(player, state, xpGain)

	local tierDef = (rareTier ~= "" and PlanetConfig.RareShapeTiers and PlanetConfig.RareShapeTiers[rareTier]) or nil
	if tierDef and tierDef.Announce then
		NotificationEvent:FireAllClients(
			string.format("✨ %s SHATTERED A %s SHAPE (+%s XP, +%d 💎)!", player.DisplayName, string.upper(tierDef.Name), PlanetConfig.FormatNumber(xpGain), gemGain),
			tierDef.Color
		)
	end

	if extraModules.AddOverdrive then
		local odGain = isGreen and 18 or (resType == "RogueCore" and 22 or (resType == "NebulaGeode" and 10 or 5))
		extraModules.AddOverdrive(player, state, odGain)
	end
	if extraModules.CheckMilestones then
		extraModules.CheckMilestones(player, state)
	end

	-- Track Contracts & Tutorial Progress
	local newlyDone: { string } = {}
	for _, ct in ipairs(extraModules.Prog.RecordContractProgress(state, "ShapesDestroyed", 1)) do
		table.insert(newlyDone, ct)
	end
	if root.Position.Magnitude <= 315 then
		for _, ct in ipairs(extraModules.Prog.RecordContractProgress(state, "CenterNestDestroyed", 1)) do
			table.insert(newlyDone, ct)
		end
	end
	for _, ct in ipairs(extraModules.Prog.RecordContractProgress(state, "ComboReached", combo, true)) do
		table.insert(newlyDone, ct)
	end
	if extraModules.AdvanceTutorial then
		extraModules.AdvanceTutorial(player, state, "MineShapes")
		if combo >= 3 then
			extraModules.AdvanceTutorial(player, state, "ComboStreak")
		end
	end

	if #newlyDone > 0 then
		extraRemotes.SoundCue:FireClient(player, "ContractComplete", 1.0)
		NotificationEvent:FireClient(player, "🎯 CONTRACT READY: " .. newlyDone[1] .. " (Open CONTRACTS to Claim!)", Color3.fromRGB(78, 245, 165))
	elseif combo >= 2 then
		extraRemotes.SoundCue:FireClient(player, "ComboChime", math.min(1.42, 0.96 + combo * 0.04))
	end

	if not leveledUp then
		local gemStr = (gemGain > 0) and string.format(" & +%s 💎", PlanetConfig.FormatNumber(gemGain)) or ""
		local comboStr = (combo >= 2) and string.format(" [🔥%dx %.1fx]", combo, comboMult) or ""
		NotificationEvent:FireClient(
			player,
			string.format(
				"💥 %s! +%s XP, +%s Minerals%s%s",
				nodeTitle,
				PlanetConfig.FormatNumber(xpGain),
				PlanetConfig.FormatNumber(resGain),
				gemStr,
				comboStr
			),
			isGreen and Color3.fromRGB(72, 255, 138) or (matDef.Color or Color3.fromRGB(115, 240, 175))
		)
	end

	syncStateToClient(player)
end

local aiBots: { [number]: any } = {}

local function findBotByPlanetModel(planetModel: Model?): any?
	if not planetModel or planetModel.Parent ~= planetsFolder then
		return nil
	end
	local ownerId = tonumber(planetModel:GetAttribute("OwnerUserId"))
	if ownerId and aiBots[ownerId] then
		return aiBots[ownerId]
	end
	for _, bot in pairs(aiBots) do
		if bot.PlanetModel == planetModel then
			return bot
		end
	end
	return nil
end

local function findPlayerByPlanetModel(planetModel: Model?): (Player?, PlayerState?)
	if not planetModel or planetModel.Parent ~= planetsFolder then
		return nil, nil
	end
	local ownerId = tonumber(planetModel:GetAttribute("OwnerUserId"))
	if ownerId then
		for plr, st in pairs(playerStates) do
			if plr.UserId == ownerId then
				return plr, st
			end
		end
	end
	for plr, st in pairs(playerStates) do
		if st.PlanetModel == planetModel then
			return plr, st
		end
	end
	return nil, nil
end

local function syncBotWorldHUD(bot: any)
	local model = bot.PlanetModel
	if not model or not model.Parent then
		return
	end
	local cDef = PlanetConfig.Companions[bot.DroneId or "BasicDrone"]
	model:SetAttribute("PlanetLevel", bot.Level or 1)
	model:SetAttribute("PlanetClass", (cDef and cDef.Name) or "AI Rival")
	model:SetAttribute("PlanetHP", math.floor(bot.HP or 100))
	model:SetAttribute("PlanetMaxHP", math.floor(bot.MaxHP or 100))
end

local function applyBotDamage(attacker: Player?, attackerState: PlayerState?, bot: any, rawDmg: number): (number, boolean)
	if not bot or not bot.Alive then
		return 0, false
	end
	local now = os.clock()
	local dmg = math.max(1, math.floor(rawDmg + 0.5))
	bot.HP = math.max(0, bot.HP - dmg)
	bot.LastDamageTime = now
	if attacker then
		bot.AggroPlayer = attacker
		bot.AggroUntil = now + 18
	end
	syncBotWorldHUD(bot)

	local destroyed = (bot.HP <= 0)
	if destroyed then
		bot.Alive = false
		bot.Killstreak = 0
		bot.RespawnAt = now + 12
		if bot.PlanetModel and bot.PlanetModel.Parent then
			bot.PlanetModel:Destroy()
		end
		bot.PlanetModel = nil
		if bot.DroneModel and bot.DroneModel.Parent then
			bot.DroneModel:Destroy()
		end
		bot.DroneModel = nil

		if attacker and attackerState then
			attackerState.Kills += 1
			attackerState.TotalKills = (attackerState.TotalKills or 0) + 1
			attackerState.Killstreak += 1
			local victimLvl = bot.Level or 1
			local xpBounty = PlanetConfig.GetKillXPForLevel(victimLvl)
			local mineralBounty = 80 + victimLvl * 22
			local gemBounty = 12 + victimLvl * 2
			local ksSpec = PlanetConfig.KillstreakBounties and PlanetConfig.KillstreakBounties[attackerState.Killstreak]
			if ksSpec then
				gemBounty += (ksSpec.Gems or 0)
			end
			attackerState.Resources.Minerals += mineralBounty
			attackerState.Gems += gemBounty
			extraModules.Prog.RecordContractProgress(attackerState, "RivalsDestroyed", 1)
			grantPlayerXP(attacker, attackerState, xpBounty)
			if extraModules.AddOverdrive then
				extraModules.AddOverdrive(attacker, attackerState, 25)
			end
			if extraModules.CheckMilestones then
				extraModules.CheckMilestones(attacker, attackerState)
			end
			extraModules.GlobalLB.UpdatePlayerRecords(attacker, attackerState)
			extraRemotes.SoundCue:FireClient(attacker, "KillConfirmed", 1.0)
			syncStateToClient(attacker)

			extraRemotes.KillFeed:FireAllClients({
				Kind = "Kill",
				Killer = attacker.DisplayName,
				Victim = "[AI] " .. bot.Name .. " (Lv." .. victimLvl .. ")",
				Streak = attackerState.Killstreak,
			})

			local ksText = ksSpec
				and string.format(" [🔥 %d STREAK: %s +%d 💎!]", attackerState.Killstreak, ksSpec.Title, ksSpec.Gems)
				or ((attackerState.Killstreak >= 2) and string.format(" (%d KILLSTREAK!)", attackerState.Killstreak) or "")
			NotificationEvent:FireAllClients(
				string.format("⚔️ %s DESTROYED Lv.%d %s!%s", attacker.DisplayName, victimLvl, bot.Name, ksText),
				Color3.fromRGB(255, 115, 75)
			)
			NotificationEvent:FireClient(
				attacker,
				string.format(
					"🏆 ELIMINATED Lv.%d %s! +%s XP, +%d Minerals & +%d 💎!",
					victimLvl,
					bot.Name,
					PlanetConfig.FormatNumber(xpBounty),
					mineralBounty,
					gemBounty
				),
				Color3.fromRGB(255, 215, 65)
			)
		end
	end
	return dmg, destroyed
end

local function applyPvPDamage(
	attacker: Player?,
	attackerState: PlayerState?,
	victim: Player,
	rawDmg: number,
	externalKillerName: string?,
	sourcePos: Vector3?,
	isBodyRam: boolean?,
	ramTargetModel: Model?,
	knockbackOverride: number?
): (number, boolean)
	local vState = playerStates[victim]
	if not vState or not vState.InSpaceArena or victim == attacker then
		return 0, false
	end
	if attacker and arePlayersAllied(attacker, victim) then
		return 0, false
	end
	local now = os.clock()
	if now < (vState.ShieldUntil or 0) then
		return 0, false
	end

	local dmg = math.max(1, math.floor(rawDmg + 0.5))
	vState.HP = math.max(0, vState.HP - dmg)
	vState.LastDamageTime = now
	if vState.IsCloaked then
		vState.IsCloaked = false
		if vState.PlanetModel then
			vState.PlanetModel:SetAttribute("IsCloaked", false)
		end
	end

	extraRemotes.DamageTickFX:FireClient(victim, {
		SelfDamage = dmg,
		SourcePos = sourcePos or (attackerState and attackerState.PlanetPosition or nil),
		KnockbackForce = knockbackOverride or (isBodyRam and 92 or 0),
		IsBodyRam = (isBodyRam == true),
		TargetModel = ramTargetModel or (attackerState and attackerState.PlanetModel or nil),
	})

	local destroyed = (vState.HP <= 0)
	if destroyed then
		local victimLvl = vState.Level or 1
		vState.Killstreak = 0
		if attacker and attackerState then
			attackerState.Kills += 1
			attackerState.TotalKills = (attackerState.TotalKills or 0) + 1
			attackerState.Killstreak += 1
			local xpBounty = PlanetConfig.GetKillXPForLevel(victimLvl)
			local mineralBounty = 100 + victimLvl * 25
			local gemBounty = 15 + victimLvl * 3
			local ksSpec = PlanetConfig.KillstreakBounties and PlanetConfig.KillstreakBounties[attackerState.Killstreak]
			if ksSpec then
				gemBounty += (ksSpec.Gems or 0)
			end
			attackerState.Resources.Minerals += mineralBounty
			attackerState.Gems += gemBounty
			extraModules.Prog.RecordContractProgress(attackerState, "RivalsDestroyed", 1)
			grantPlayerXP(attacker, attackerState, xpBounty)
			if extraModules.AddOverdrive then
				extraModules.AddOverdrive(attacker, attackerState, 35)
			end
			if extraModules.CheckMilestones then
				extraModules.CheckMilestones(attacker, attackerState)
			end
			extraModules.GlobalLB.UpdatePlayerRecords(attacker, attackerState)
			extraRemotes.SoundCue:FireClient(attacker, "KillConfirmed", 1.0)
			syncStateToClient(attacker)

			extraRemotes.KillFeed:FireAllClients({
				Kind = "Kill",
				Killer = attacker.DisplayName,
				Victim = victim.DisplayName .. " (Lv." .. victimLvl .. ")",
				Streak = attackerState.Killstreak,
			})

			local ksText = ksSpec
				and string.format(" [🔥 %d STREAK: %s +%d 💎!]", attackerState.Killstreak, ksSpec.Title, ksSpec.Gems)
				or ((attackerState.Killstreak >= 2) and string.format(" (%d KILLSTREAK!)", attackerState.Killstreak) or "")
			NotificationEvent:FireAllClients(
				string.format("⚔️ %s DESTROYED Lv.%d %s in Space Arena!%s", attacker.DisplayName, victimLvl, victim.DisplayName, ksText),
				Color3.fromRGB(255, 115, 75)
			)
			NotificationEvent:FireClient(
				attacker,
				string.format(
					"🏆 ELIMINATED Lv.%d %s! +%s XP, +%d Minerals & +%d 💎!",
					victimLvl,
					victim.DisplayName,
					PlanetConfig.FormatNumber(xpBounty),
					mineralBounty,
					gemBounty
				),
				Color3.fromRGB(255, 215, 65)
			)
		elseif externalKillerName then
			NotificationEvent:FireAllClients(
				string.format("🤖 %s DESTROYED Lv.%d %s in Space Arena!", externalKillerName, victimLvl, victim.DisplayName),
				Color3.fromRGB(255, 105, 85)
			)
		end

		local killerName = (attacker and attacker.DisplayName) or externalKillerName or "Deep Space"
		if (vState.ReviveTokens or 0) > 0 then
			vState.ReviveTokens = math.max(0, (vState.ReviveTokens or 0) - 1)
			vState.HP = vState.MaxHP
			vState.ShieldUntil = os.clock() + 5.0
			vState.PlanetPosition = getArenaSpawnPos()
			if vState.PlanetModel then
				vState.PlanetModel:PivotTo(CFrame.new(vState.PlanetPosition))
			end
			syncPlanetWorldHUD(vState)
			syncStateToClient(victim)
			extraRemotes.SoundCue:FireClient(victim, "ClassEvolve", 1.15)
			NotificationEvent:FireClient(
				victim,
				string.format("💫 ARENA REVIVE SAVED YOU FROM %s! Kept 100%% Level + 5s Shield (%d left)!", string.upper(killerName), vState.ReviveTokens),
				Color3.fromRGB(85, 248, 195)
			)
			return dmg, false
		end

		-- Grand celestial shatter VFX on victim planet destruction!
		extraRemotes.CelestialShatterFX:FireAllClients({
			Pos = vState.PlanetPosition,
			Radius = 18 * getPlanetScaleFactor(vState),
			Kind = "Planet",
			PrimaryColor = Color3.fromRGB(255, 118, 68),
			SecondaryColor = Color3.fromRGB(95, 215, 255),
		})

		-- Exact Diep.io Death Respawn Formula: floor(lv / 2) capped at Lv.22 (Core Preserver: floor(lv * 0.65) capped at Lv.30)
		local gpVictim = extraModules.Store.GetGamepassMultipliers(vState)
		local keptLvl = PlanetConfig.GetDiepRespawnLevel(victimLvl, gpVictim.KeepLevel == true)
		local dropNote = ""
		if victimLvl > 1 then
			vState.Level = keptLvl
			vState.XP = 0
			vState.XPToNextLevel = PlanetConfig.GetXPForLevel(keptLvl)
			for statKey in pairs(vState.PlanetUpgrades) do
				vState.PlanetUpgrades[statKey] = 0
			end
			local earnedPts = 0
			for lv = 2, keptLvl do
				earnedPts += PlanetConfig.GetStatPointsForLevelUp(lv)
			end
			vState.UpgradePoints = earnedPts
			-- Reset main path drone to BasicDrone so player can pick a brand new Class Path (keeping extra hatched companions)
			vState.DronePathClassId = "BasicDrone"
			if type(vState.Companions) == "table" then
				for _, comp in ipairs(vState.Companions) do
					if comp.Uid == "Drone_PathMain" then
						comp.Id = "BasicDrone"
						break
					end
				end
			end
			recalculateRates(victim, vState)
			dropNote = gpVictim.KeepLevel
				and string.format(" (Core Preserver saved Lv.%d & %d Free Stat Pts — re-allocate in [Q]!)", keptLvl, earnedPts)
				or string.format(" (Retained Lv.%d & %d Free Stat Pts — re-allocate in [Q]!)", keptLvl, earnedPts)
		end

		returnPlayerToHub(
			victim,
			string.format("💥 Destroyed by %s!%s Respawned safely at Hub.", killerName, dropNote),
			Color3.fromRGB(255, 85, 85)
		)
	else
		syncPlanetWorldHUD(vState)
		syncStateToClient(victim)
	end
	return dmg, destroyed
end

local nextStickyBombSeq = 0

local function cleanupBombsOnDestroyedTarget(state: PlayerState, destroyedModel: Model)
	if #state.StickyBombs == 0 then
		return
	end
	local kept = {}
	local removedAny = false
	for _, b in ipairs(state.StickyBombs) do
		if b.TargetModel == destroyedModel then
			removedAny = true
		else
			table.insert(kept, b)
		end
	end
	if removedAny then
		state.StickyBombs = kept
		StickyBombFXEvent:FireAllClients("RemoveByTarget", 0, destroyedModel)
	end
end

local function applyDamageToNode(
	player: Player,
	state: PlayerState,
	targetModel: Model,
	targetRoot: BasePart,
	rawTickDmg: number,
	drillPower: number
): (number, boolean)
	if targetRoot:GetAttribute("Available") ~= true or targetModel:GetAttribute("Available") == false then
		return 0, false
	end

	local now = os.clock()
	local curHP = (tonumber(targetModel:GetAttribute("HP")) or tonumber(targetRoot:GetAttribute("HP")) or 35)
	if curHP <= 0 then
		return 0, false
	end
	local maxHP = (tonumber(targetModel:GetAttribute("MaxHP")) or tonumber(targetRoot:GetAttribute("MaxHP")) or 35)
	local reqDrill = (tonumber(targetRoot:GetAttribute("ReqDrill")) or 1)

	local drillRatio = math.max(1, drillPower) / math.max(1, reqDrill)
	local efficiency = 1.0
	if drillRatio < 1.0 then
		efficiency = math.max(0.12, drillRatio)
		if now - state.LastDrillWarnTime > 7.5 then
			state.LastDrillWarnTime = now
			NotificationEvent:FireClient(
				player,
				string.format(
					"Hard Material (Req %d Drill Power, You have %d)! Evolve or Level Up Drones for full drill speed!",
					reqDrill,
					drillPower
				),
				Color3.fromRGB(255, 175, 65)
			)
		end
	else
		efficiency = math.min(1.65, 1.0 + math.log10(math.max(1, drillRatio)) * 0.35)
	end

	local dmg = math.max(1, math.floor(rawTickDmg * efficiency + 0.5))
	local newHP = math.max(0, curHP - dmg)

	targetModel:SetAttribute("HP", newHP)
	targetRoot:SetAttribute("HP", newHP)

	local destroyed = (newHP <= 0)
	if destroyed then
		targetModel:SetAttribute("Available", false)
		targetRoot:SetAttribute("Available", false)
		setModelVisibility(targetModel, false)
		cleanupBombsOnDestroyedTarget(state, targetModel)
		awardDestroyedNodeLoot(player, state, targetModel, targetRoot)

		if targetModel:GetAttribute("IsDestructibleStar") == true then
			local sTitle = tostring(targetModel:GetAttribute("NodeTitle") or "Cosmic Star")
			local sRad = tonumber(targetModel:GetAttribute("StarRadius")) or 140
			local sCol = typeof(targetModel:GetAttribute("StarColor")) == "Color3" and (targetModel:GetAttribute("StarColor") :: Color3) or Color3.fromRGB(255, 195, 75)
			NotificationEvent:FireAllClients(
				string.format("🌟 SUPERNOVA! %s DESTROYED %s for massive Ore, Gems & XP!", player.DisplayName, sTitle),
				Color3.fromRGB(255, 224, 96)
			)
			extraRemotes.CelestialShatterFX:FireAllClients({
				Pos = targetRoot.Position,
				Radius = sRad,
				Kind = "Star",
				PrimaryColor = sCol,
				SecondaryColor = Color3.fromRGB(255, 250, 225),
			})
		elseif targetModel:GetAttribute("IsBreakablePlanet") == true then
			local bTitle = tostring(targetModel:GetAttribute("NodeTitle") or "Rogue Planet")
			local pCol = typeof(targetModel:GetAttribute("PrimaryColor")) == "Color3" and (targetModel:GetAttribute("PrimaryColor") :: Color3) or Color3.fromRGB(255, 180, 68)
			NotificationEvent:FireAllClients(
				string.format("💥 %s shattered %s for massive Ore, Gems & XP!", player.DisplayName, bTitle),
				Color3.fromRGB(255, 212, 92)
			)
			extraRemotes.CelestialShatterFX:FireAllClients({
				Pos = targetRoot.Position,
				Radius = math.max(24, targetRoot.Size.X * 0.5),
				Kind = "Planet",
				PrimaryColor = pCol,
				SecondaryColor = Color3.fromRGB(110, 215, 255),
			})
		end

		local savedModel = targetModel
		local savedRoot = targetRoot
		local savedMaxHP = maxHP
		local respawnDelay = tonumber(targetModel:GetAttribute("RespawnTime")) or 20
		task.delay(respawnDelay, function()
			respawnNodeAtRandomPos(savedModel, savedRoot, savedMaxHP)
		end)
	end

	return dmg, destroyed
end

-- Helper: find nearby available asteroids around a world center within radius
local function findAvailableNodesInRadius(center: Vector3, radius: number, excludeModel: Model?): { { Model: Model, Root: BasePart, Dist: number } }
	local results = {}
	for _, chunkModel in ipairs(nodesFolder:GetChildren()) do
		if chunkModel:IsA("Model") then
			for _, collectible in ipairs(chunkModel:GetChildren()) do
				if collectible:IsA("Model") and collectible ~= excludeModel then
					local r = collectible.PrimaryPart
					if r and r:GetAttribute("Available") == true then
						local d = (r.Position - center).Magnitude
						local bodyRad = math.max(r.Size.X * 0.5, tonumber(collectible:GetAttribute("StarRadius")) or 0)
						local surfDist = math.max(0, d - bodyRad)
						if surfDist <= radius then
							table.insert(results, { Model = collectible, Root = r, Dist = surfDist })
						end
					end
				end
			end
		end
	end
	return results
end

-- Point-to-segment distance helper for SpreadShot rays
local function distPointToSegment(p: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local abLenSq = ab:Dot(ab)
	if abLenSq < 0.001 then
		return (p - a).Magnitude
	end
	local t = math.clamp((p - a):Dot(ab) / abLenSq, 0, 1)
	local closest = a + ab * t
	return (p - closest).Magnitude
end

local function isValidNextChoice(fromClassId: string, targetClassId: string): boolean
	local node = (PlanetConfig.DroneEvolutionTree :: any)[fromClassId]
	if not node or not node.NextChoices then
		return false
	end
	for _, cid in ipairs(node.NextChoices) do
		if cid == targetClassId then
			return true
		end
	end
	return false
end

-- H2B-EVO. Diep.io First-Path Evolution Handler (Basic Drone -> 5 Specialized Paths at Lv.5)
EvolveDronePathEvent.OnServerEvent:Connect(function(player: Player, targetClassId: string, targetDroneUid: string?)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(targetClassId) ~= "string" then
		return
	end

	local targetDef = PlanetConfig.Companions[targetClassId]
	local treeNode = (PlanetConfig.DroneEvolutionTree :: any)[targetClassId]
	if not targetDef or not treeNode then
		return
	end

	local unlockLvl = treeNode.UnlockLevel or targetDef.UnlockLevel or 5
	if (state.Level or 1) < unlockLvl then
		NotificationEvent:FireClient(
			player,
			string.format("Reach Level %d to unlock %s!", unlockLvl, targetDef.Name),
			Color3.fromRGB(255, 95, 95)
		)
		return
	end

	local chosenDrone: CompanionInstance? = nil
	if type(targetDroneUid) == "string" and #targetDroneUid > 0 and targetDroneUid ~= "Evolve" then
		for _, d in ipairs(state.Companions) do
			if d.Uid == targetDroneUid and isValidNextChoice(d.Id, targetClassId) then
				chosenDrone = d
				break
			end
		end
	end
	if not chosenDrone then
		for _, d in ipairs(state.Companions) do
			if d.Uid == "Drone_PathMain" and isValidNextChoice(d.Id, targetClassId) then
				chosenDrone = d
				break
			end
		end
	end
	if not chosenDrone then
		for _, d in ipairs(state.Companions) do
			if d.Equipped and isValidNextChoice(d.Id, targetClassId) then
				chosenDrone = d
				break
			end
		end
	end
	if not chosenDrone then
		for _, d in ipairs(state.Companions) do
			if isValidNextChoice(d.Id, targetClassId) then
				chosenDrone = d
				break
			end
		end
	end

	if not chosenDrone then
		NotificationEvent:FireClient(
			player,
			"You need an unevolved Basic Drone to choose a path! Build another in DRONE SHOP.",
			Color3.fromRGB(255, 165, 65)
		)
		return
	end

	local oldDef = PlanetConfig.Companions[chosenDrone.Id]
	chosenDrone.Id = targetClassId
	if not chosenDrone.Equipped and getEquippedCount(state) < state.MaxEquippedDrones then
		chosenDrone.Equipped = true
	end
	if chosenDrone.Uid == "Drone_PathMain" then
		state.DronePathClassId = targetClassId
	end

	extraRemotes.SoundCue:FireClient(player, "ClassEvolve", 1.0)
	if extraModules.AdvanceTutorial then
		extraModules.AdvanceTutorial(player, state, "EvolveClass")
	end
	syncStateToClient(player)
	NotificationEvent:FireClient(
		player,
		string.format("🧬 EVOLVED: %s -> %s (%s)!", oldDef and oldDef.Name or "Drone", targetDef.Name, targetDef.RoleTag or ""),
		targetDef.Color or Color3.fromRGB(85, 240, 165)
	)
end)

-- Auto-Tracking Directional Target Finder (Homes bullets onto nearest shape or rival planet in sector!)
local function findBestAutoTrackTarget(
	origin: Vector3,
	desiredDir: Vector3,
	maxRange: number,
	minDotCos: number,
	attacker: Player,
	preferredPos: Vector3?
): (Model?, BasePart?, Vector3?)
	local bestModel: Model? = nil
	local bestRoot: BasePart? = nil
	local bestPos: Vector3? = nil
	local bestScore = -math.huge
	local now = os.clock()

	for _, chunkModel in ipairs(nodesFolder:GetChildren()) do
		if chunkModel:IsA("Model") then
			for _, collectible in ipairs(chunkModel:GetChildren()) do
				if collectible:IsA("Model") then
					local r = collectible.PrimaryPart
					if r and r:GetAttribute("Available") == true then
						local offset = r.Position - origin
						local dist = offset.Magnitude
						if dist > 0.5 and dist <= maxRange then
							local dot = offset.Unit:Dot(desiredDir)
							if dot >= minDotCos then
								local score = dot * 160 - dist * 0.45
								if preferredPos then
									local cursorDist = (r.Position - preferredPos).Magnitude
									if cursorDist < 55 then
										score += (55 - cursorDist) * 1.4
									end
								end
								if collectible:GetAttribute("IsRadiantGreen") == true then
									score += 45
								end
								if score > bestScore then
									bestScore = score
									bestModel = collectible
									bestRoot = r
									bestPos = r.Position
								end
							end
						end
					end
				end
			end
		end
	end

	for rivalPlr, rState in pairs(playerStates) do
		if rivalPlr ~= attacker and rState.InSpaceArena and rState.PlanetModel and rState.PlanetModel.PrimaryPart and now >= (rState.ShieldUntil or 0) then
			local offset = rState.PlanetPosition - origin
			local dist = offset.Magnitude
			if dist > 1 and dist <= maxRange then
				local dot = offset.Unit:Dot(desiredDir)
				if dot >= minDotCos then
					local score = dot * 190 - dist * 0.40 + 35
					if score > bestScore then
						bestScore = score
						bestModel = rState.PlanetModel
						bestRoot = rState.PlanetModel.PrimaryPart
						bestPos = rState.PlanetPosition
					end
				end
			end
		end
	end

	for _, bot in pairs(aiBots) do
		if bot.Alive and bot.PlanetModel and bot.PlanetModel.PrimaryPart then
			local offset = bot.Position - origin
			local dist = offset.Magnitude
			if dist > 1 and dist <= maxRange then
				local dot = offset.Unit:Dot(desiredDir)
				if dot >= minDotCos then
					local score = dot * 185 - dist * 0.40 + 32
					if score > bestScore then
						bestScore = score
						bestModel = bot.PlanetModel
						bestRoot = bot.PlanetModel.PrimaryPart
						bestPos = bot.Position
					end
				end
			end
		end
	end

	for _, pEntry in ipairs(extraModules.Boss.GetActivePylons()) do
		local pPos = pEntry.Root.Position
		local offset = pPos - origin
		local dist = offset.Magnitude
		if dist > 1 and dist <= (maxRange + 45) then
			local dot = offset.Unit:Dot(desiredDir)
			if dot >= minDotCos then
				local score = dot * 198 - dist * 0.35 + 74
				if score > bestScore then
					bestScore = score
					bestModel = pEntry.Model
					bestRoot = pEntry.Root
					bestPos = pPos
				end
			end
		end
	end

	local activeBoss = extraModules.Boss.GetActiveBoss()
	if activeBoss then
		local offset = activeBoss.Position - origin
		local dist = offset.Magnitude
		if dist > 1 and dist <= (maxRange + 45) then
			local dot = offset.Unit:Dot(desiredDir)
			if dot >= minDotCos then
				local score = dot * 195 - dist * 0.35 + 65
				if score > bestScore then
					bestScore = score
					bestModel = activeBoss.Model
					bestRoot = activeBoss.Root
					bestPos = activeBoss.Position
				end
			end
		end
	end

	return bestModel, bestRoot, bestPos
end

-- H2C. Per-Drone Auto-Tracking & Sector-Targeted Diep.io Combat Handler
SetDroneTargetEvent.OnServerEvent:Connect(function(
	player: Player,
	targetModelArg: Instance?,
	aimPosArg: Vector3?,
	droneUidArg: string?,
	aimDirArg: Vector3?
)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or not state.InSpaceArena then
		return
	end

	-- Resolve which equipped Drone is firing
	local firingDrone: CompanionInstance? = nil
	if type(droneUidArg) == "string" then
		for _, d in ipairs(state.Companions) do
			if d.Uid == droneUidArg and d.Equipped then
				firingDrone = d
				break
			end
		end
	end
	if not firingDrone then
		for _, d in ipairs(state.Companions) do
			if d.Equipped then
				firingDrone = d
				break
			end
		end
	end
	if not firingDrone then
		return
	end

	local dStats = PlanetConfig.GetDroneStats(firingDrone.Id, firingDrone.Level, firingDrone.IsGolden)
	local reloadLvl = state.PlanetUpgrades.DroneReloadSpeed or 0
	local now = os.clock()
	local odActive = now < (state.OverdriveEndsAt or 0)
	local odRateMult = odActive and 1.45 or 1.0
	local odDmgMult = odActive and 1.30 or 1.0
	local effectiveCooldown = math.max(0.05, dStats.FireCooldown / ((1 + reloadLvl * 0.15) * odRateMult))
	local lastShot = state.DroneFireTimes[firingDrone.Uid] or 0
	if (now - lastShot) < (effectiveCooldown * 0.78) then
		return
	end
	state.DroneFireTimes[firingDrone.Uid] = now

	-- Firing immediately breaks Stalker cloaking
	state.LastMoveTime = now
	if state.IsCloaked then
		state.IsCloaked = false
		if state.PlanetModel then
			state.PlanetModel:SetAttribute("IsCloaked", false)
		end
	end

	-- Compute Diep.io scaled Attack Damage, Penetration, Bullet Speed & Size (Rebalanced for fair PvP!)
	local droneAtkLvl = state.PlanetUpgrades.DroneAttackDamage or 0
	local bPenLvl = state.PlanetUpgrades.BulletPenetration or 0
	local penMult = state.Rates.PenetrationMult or 1.0
	local bSpeedMult = state.Rates.BulletSpeedMult or 1.0
	local droneAtkMult = (1 + droneAtkLvl * 0.24) * math.pow(1.12, math.floor(droneAtkLvl / 4)) * odDmgMult
	local levelMult = 1 + ((state.Level or 1) - 1) * 0.065
	local shardFleetLvl = state.ShardUpgrades.ExtraDroneSlots or 0
	local shardFleetMult = 1 + shardFleetLvl * 0.25
	local permValueLvl = state.ShardUpgrades.PermValue or state.ShardUpgrades.PermDrill or 0
	local ascDamageMult = 1 + math.min(6, state.Ascensions or 0) * 0.18
	local dmgMult = droneAtkMult * penMult * levelMult * shardFleetMult * (1 + permValueLvl * 0.5) * ascDamageMult

	local bulletRadius = (dStats.BulletRadius or 1.45) * (1 + droneAtkLvl * 0.04)
	local bulletSpeed = math.floor((dStats.BulletSpeed or 250) * bSpeedMult)

	local pPos = state.PlanetPosition
	local maxRange = math.floor((dStats.Range or 260) * (0.95 + bSpeedMult * 0.12))
	local style = dStats.ProjectileStyle or "Standard"
	local droneDrill = math.max(state.Rates.DrillPower or 1, dStats.DrillPower)

	local targetModel: Model? = nil
	local targetRoot: BasePart? = nil
	if targetModelArg and targetModelArg:IsA("Model") and targetModelArg.Parent and targetModelArg ~= state.PlanetModel then
		local r = targetModelArg.PrimaryPart
		if r and (r.Position - pPos).Magnitude <= (maxRange + 45) then
			local isAvailNode = (r:GetAttribute("IsSpaceCollectible") == true and r:GetAttribute("Available") == true)
			local isRival = (targetModelArg.Parent == planetsFolder)
			local isWorldBoss = (targetModelArg:GetAttribute("IsWorldBoss") == true)
			local isBossPylon = (targetModelArg:GetAttribute("IsBossPylon") == true)
			if isAvailNode or isRival or isWorldBoss or isBossPylon then
				targetModel = targetModelArg
				targetRoot = r
			end
		end
	end

	local aimPos = (typeof(aimPosArg) == "Vector3" and aimPosArg.X == aimPosArg.X) and aimPosArg or (pPos + Vector3.new(0, 0, -90))
	local rawAimVec = aimPos - pPos
	local aimDist = rawAimVec.Magnitude
	local aimDir = (typeof(aimDirArg) == "Vector3" and aimDirArg.Magnitude > 0.01) and aimDirArg.Unit
		or ((aimDist > 0.5) and rawAimVec.Unit or Vector3.new(0, 0, -1))
	local clampedAimPos = pPos + aimDir * math.min(maxRange, math.max(24, aimDist))

	-- Auto-tracking fallback for cursor/forward cone (65 deg -> 180 hemisphere -> 165 stud close 360 lock)
	if (not targetModel) and style ~= "StickyBomb" and (not dStats.FullCircle360) then
		local nearNodes = findAvailableNodesInRadius(clampedAimPos, 38, nil)
		local bestD = math.huge
		for _, item in ipairs(nearNodes) do
			if (item.Root.Position - pPos).Magnitude <= (maxRange + 40) and item.Dist < bestD then
				bestD = item.Dist
				targetModel = item.Model
				targetRoot = item.Root
			end
		end
		if not targetModel then
			local autoM, autoR = findBestAutoTrackTarget(pPos, aimDir, maxRange + 35, math.cos(math.rad(65)), player, aimPos)
			targetModel = autoM
			targetRoot = autoR
		end
		if not targetModel then
			local autoM, autoR = findBestAutoTrackTarget(pPos, aimDir, maxRange + 35, -0.15, player, aimPos)
			targetModel = autoM
			targetRoot = autoR
		end
		if not targetModel then
			local autoM, autoR = findBestAutoTrackTarget(pPos, aimDir, 165, -1.0, player, nil)
			targetModel = autoM
			targetRoot = autoR
		end
	end

	local function castRayHit(rayDir: Vector3, rayLen: number, candidateNodes: { any })
		local rayEnd = pPos + rayDir * rayLen
		local closestModel: Model? = nil
		local closestRoot: BasePart? = nil
		local closestDist = math.huge
		local hitPt = rayEnd

		for _, item in ipairs(candidateNodes) do
			local center = item.Root.Position
			local proj = (center - pPos):Dot(rayDir)
			if proj > 0 and proj <= rayLen then
				local perpDist = distPointToSegment(center, pPos, rayEnd)
				local hitRadius = math.max(11, item.Root.Size.Magnitude * 0.36)
				if perpDist <= hitRadius and proj < closestDist then
					closestDist = proj
					closestModel = item.Model
					closestRoot = item.Root
					hitPt = pPos + rayDir * math.max(4, proj - hitRadius * 0.4)
				end
			end
		end

		for rivalPlr, rState in pairs(playerStates) do
			if rivalPlr ~= player and rState.InSpaceArena and rState.PlanetModel and rState.PlanetModel.PrimaryPart then
				local center = rState.PlanetPosition
				local proj = (center - pPos):Dot(rayDir)
				if proj > 0 and proj <= rayLen then
					local perpDist = distPointToSegment(center, pPos, rayEnd)
					local hitRadius = 18 * getPlanetScaleFactor(rState)
					if perpDist <= hitRadius and proj < closestDist then
						closestDist = proj
						closestModel = rState.PlanetModel
						closestRoot = rState.PlanetModel.PrimaryPart
						hitPt = pPos + rayDir * math.max(6, proj - hitRadius * 0.5)
					end
				end
			end
		end

		for _, bot in pairs(aiBots) do
			if bot.Alive and bot.PlanetModel and bot.PlanetModel.PrimaryPart then
				local center = bot.Position
				local proj = (center - pPos):Dot(rayDir)
				if proj > 0 and proj <= rayLen then
					local perpDist = distPointToSegment(center, pPos, rayEnd)
					local hitRadius = 18 * math.clamp(0.95 + ((bot.Level or 1) - 1) * 0.025, 0.95, 2.2)
					if perpDist <= hitRadius and proj < closestDist then
						closestDist = proj
						closestModel = bot.PlanetModel
						closestRoot = bot.PlanetModel.PrimaryPart
						hitPt = pPos + rayDir * math.max(6, proj - hitRadius * 0.5)
					end
				end
			end
		end

		for _, pEntry in ipairs(extraModules.Boss.GetActivePylons()) do
			local center = pEntry.Root.Position
			local proj = (center - pPos):Dot(rayDir)
			if proj > 0 and proj <= (rayLen + 30) then
				local perpDist = distPointToSegment(center, pPos, rayEnd)
				local hitRadius = 11
				if perpDist <= hitRadius and proj < closestDist then
					closestDist = proj
					closestModel = pEntry.Model
					closestRoot = pEntry.Root
					hitPt = pPos + rayDir * math.max(6, proj - 7)
				end
			end
		end

		local activeBoss = extraModules.Boss.GetActiveBoss()
		if activeBoss then
			local center = activeBoss.Position
			local proj = (center - pPos):Dot(rayDir)
			if proj > 0 and proj <= (rayLen + 30) then
				local perpDist = distPointToSegment(center, pPos, rayEnd)
				local hitRadius = 24
				if perpDist <= hitRadius and proj < closestDist then
					closestDist = proj
					closestModel = activeBoss.Model
					closestRoot = activeBoss.Root
					hitPt = pPos + rayDir * math.max(6, proj - 12)
				end
			end
		end

		return closestModel, closestRoot, hitPt
	end

	-- Helper to resolve a multi-sector homing volley (Octo 360, Flank Front+Back, Spread Fan)
	local function fireDirectionalSectorVolley(sectorDirs: { Vector3 }, sectorConeDeg: number, rawPerShotDmg: number, fxStyleName: string)
		local rayLen = math.max(145, maxRange)
		local cosCut = math.cos(math.rad(sectorConeDeg))
		local candidateNodes = findAvailableNodesInRadius(pPos, rayLen + 35, nil)
		local bulletSpecs: { { Dir: Vector3, HitPos: Vector3, TargetModel: Model? } } = {}
		local hitCounts: { [Model]: { Root: BasePart, Count: number, HitPos: Vector3 } } = {}

		for _, dir in ipairs(sectorDirs) do
			-- Independently track nearest target in THAT barrel's specific direction!
			local tM, tR, tP = findBestAutoTrackTarget(pPos, dir, rayLen, cosCut, player, nil)
			if not (tM and tR and tP) then
				tM, tR, tP = castRayHit(dir, rayLen, candidateNodes)
			end
			local endPt = tP or (pPos + dir * rayLen)
			table.insert(bulletSpecs, {
				Dir = dir,
				HitPos = endPt,
				TargetModel = tM,
			})
			if tM and tR then
				if not hitCounts[tM] then
					hitCounts[tM] = { Root = tR, Count = 1, HitPos = endPt }
				else
					hitCounts[tM].Count += 1
				end
			end
		end

		local primaryHitModel: Model? = nil
		local primaryDmg = 0
		local primaryDestroyed = false
		local primaryHitPos = (bulletSpecs[1] and bulletSpecs[1].HitPos) or clampedAimPos

		for hitModel, info in pairs(hitCounts) do
			local dealt, destroyed = 0, false
			if hitModel:GetAttribute("IsBossPylon") == true then
				dealt, destroyed = extraModules.Boss.ApplyPylonDamage(player, hitModel, rawPerShotDmg * info.Count)
			elseif hitModel:GetAttribute("IsWorldBoss") == true then
				dealt, destroyed = extraModules.Boss.ApplyDamage(player, rawPerShotDmg * info.Count)
			elseif hitModel.Parent == planetsFolder then
				local vPlr = findPlayerByPlanetModel(hitModel)
				if vPlr then
					dealt, destroyed = applyPvPDamage(player, state, vPlr, rawPerShotDmg * info.Count)
				else
					local botTarget = findBotByPlanetModel(hitModel)
					if botTarget then
						dealt, destroyed = applyBotDamage(player, state, botTarget, rawPerShotDmg * info.Count)
					end
				end
			else
				dealt, destroyed = applyDamageToNode(player, state, hitModel, info.Root, rawPerShotDmg * info.Count, droneDrill)
			end
			if dealt > primaryDmg then
				primaryHitModel = hitModel
				primaryDmg = dealt
				primaryDestroyed = destroyed
				primaryHitPos = info.HitPos
			end
		end

		DroneBeamFXEvent:FireAllClients(player.UserId, primaryHitModel, primaryDmg, primaryDestroyed, primaryHitPos, {
			Style = fxStyleName,
			DroneUid = firingDrone.Uid,
			BeamColor = dStats.BeamColor,
			BulletRadius = bulletRadius,
			BulletSpeed = bulletSpeed,
			Bullets = bulletSpecs,
		})
	end

	-- ------------------------------------------------------------------------
	-- STYLE 0A: OCTO DRONE 360-DEGREE 8-SECTOR AUTO-TRACKING VOLLEY
	-- ------------------------------------------------------------------------
	if dStats.FullCircle360 then
		local baseYaw = math.atan2(aimDir.X, -aimDir.Z)
		local sectorDirs: { Vector3 } = {}
		for octIdx = 1, 8 do
			local ang = baseYaw + (octIdx - 1) * (math.pi / 4)
			table.insert(sectorDirs, Vector3.new(math.sin(ang), aimDir.Y * 0.15, -math.cos(ang)).Unit)
		end
		fireDirectionalSectorVolley(sectorDirs, 26, math.max(1, dStats.Damage * dmgMult), "Octo360")
		return
	end

	-- ------------------------------------------------------------------------
	-- STYLE 0B: FLANK DRONE (FRONT + OPPOSITE REAR INDEPENDENT SECTOR TRACKING)
	-- ------------------------------------------------------------------------
	if dStats.IsFlank then
		local sectorDirs: { Vector3 } = {}
		local baseCF = CFrame.lookAt(Vector3.zero, aimDir)
		for _, offDeg in ipairs({ -12, 0, 12 }) do
			table.insert(sectorDirs, (baseCF * CFrame.Angles(0, math.rad(offDeg), 0)).LookVector)
		end
		local backCF = CFrame.lookAt(Vector3.zero, -aimDir)
		for _, offDeg in ipairs({ -12, 0, 12 }) do
			table.insert(sectorDirs, (backCF * CFrame.Angles(0, math.rad(offDeg), 0)).LookVector)
		end
		fireDirectionalSectorVolley(sectorDirs, 24, math.max(1, dStats.Damage * dmgMult), "SpreadPellet")
		return
	end

	-- ------------------------------------------------------------------------
	-- STYLE A: STICKY BOMB LAUNCHER (Auto-tracks near cursor + sticks on Shapes/Planets!)
	-- ------------------------------------------------------------------------
	if style == "StickyBomb" then
		if not targetModel then
			local autoM, autoR = findBestAutoTrackTarget(pPos, aimDir, maxRange + 25, math.cos(math.rad(28)), player, aimPos)
			targetModel = autoM
			targetRoot = autoR
		end
		local count = dStats.ProjectilesPerShot or 1
		local maxBombs = math.max(12, dStats.MaxStickyBombs or 24)
		local bombDmg = math.max(12, math.floor(dStats.BombBaseDamage * dmgMult + 0.5))
		local tapDmg = math.max(1, math.floor(dStats.Damage * dmgMult * 0.25 + 0.5))
		local scale = (firingDrone.Id == "MegaC4Drone" or firingDrone.Id == "NovaDemolisher") and 1.45 or 1.0
		local blastRadius = dStats.BlastRadius or 32

		for shotIdx = 1, count do
			if #state.StickyBombs >= maxBombs then
				local oldest = table.remove(state.StickyBombs, 1)
				if oldest then
					StickyBombFXEvent:FireAllClients("Remove", player.UserId, { BombId = oldest.BombId })
				end
			end

			nextStickyBombSeq += 1
			local bombId = string.format("%d_%d", player.UserId, nextStickyBombSeq)
			local attachRoot: BasePart? = nil
			local attachModel: Model? = nil
			local localOff = Vector3.zero
			local worldPos = clampedAimPos + Vector3.new((math.random() - 0.5) * 6, (math.random() - 0.5) * 4, (math.random() - 0.5) * 6)

			if targetModel and targetRoot then
				if targetModel:GetAttribute("IsBossPylon") == true then
					local _, killed = extraModules.Boss.ApplyPylonDamage(player, targetModel, tapDmg)
					if not killed and targetRoot.Parent then
						attachModel = targetModel
						attachRoot = targetRoot
						local stickWorld = targetRoot.Position - aimDir * 7
						localOff = targetRoot.CFrame:PointToObjectSpace(stickWorld)
						worldPos = stickWorld
					end
				elseif targetModel:GetAttribute("IsWorldBoss") == true then
					local _, killed = extraModules.Boss.ApplyDamage(player, tapDmg)
					if not killed and targetRoot.Parent then
						attachModel = targetModel
						attachRoot = targetRoot
						local stickWorld = targetRoot.Position - aimDir * 14
						localOff = targetRoot.CFrame:PointToObjectSpace(stickWorld)
						worldPos = stickWorld
					end
				elseif targetModel.Parent == planetsFolder then
					local vPlr = findPlayerByPlanetModel(targetModel)
					if vPlr then
						local _, killed = applyPvPDamage(player, state, vPlr, tapDmg)
						if not killed and targetRoot.Parent then
							attachModel = targetModel
							attachRoot = targetRoot
							local halfExtent = targetRoot.Size.Magnitude * 0.35
							local stickWorld = targetRoot.Position - aimDir * halfExtent
							localOff = targetRoot.CFrame:PointToObjectSpace(stickWorld)
							worldPos = stickWorld
						end
					else
						local botTarget = findBotByPlanetModel(targetModel)
						if botTarget then
							local _, killed = applyBotDamage(player, state, botTarget, tapDmg)
							if not killed and targetRoot.Parent then
								attachModel = targetModel
								attachRoot = targetRoot
								local halfExtent = targetRoot.Size.Magnitude * 0.35
								local stickWorld = targetRoot.Position - aimDir * halfExtent
								localOff = targetRoot.CFrame:PointToObjectSpace(stickWorld)
								worldPos = stickWorld
							end
						end
					end
				else
					local _, killed = applyDamageToNode(player, state, targetModel, targetRoot, tapDmg, droneDrill)
					if not killed and targetRoot:GetAttribute("Available") == true then
						attachModel = targetModel
						attachRoot = targetRoot
						local surfaceDir = (aimPos - targetRoot.Position)
						local dirUnit = (surfaceDir.Magnitude > 0.2) and surfaceDir.Unit or -aimDir
						local halfExtent = math.min(targetRoot.Size.X, targetRoot.Size.Y, targetRoot.Size.Z) * 0.52
						local jitter = Vector3.new((math.random() - 0.5) * 4.2, (math.random() - 0.5) * 3.8, (math.random() - 0.5) * 4.2)
						local worldStick = targetRoot.Position + dirUnit * halfExtent + jitter
						localOff = targetRoot.CFrame:PointToObjectSpace(worldStick)
						worldPos = worldStick
					end
				end
			end

			table.insert(state.StickyBombs, {
				BombId = bombId,
				TargetModel = attachModel,
				TargetRoot = attachRoot,
				LocalOffset = localOff,
				WorldPos = worldPos,
				Damage = bombDmg,
				BlastRadius = blastRadius,
				Color = dStats.BeamColor,
				PlacedAt = now,
				DrillPower = droneDrill,
			})

			StickyBombFXEvent:FireAllClients("Attach", player.UserId, {
				BombId = bombId,
				TargetModel = attachModel,
				TargetRoot = attachRoot,
				LocalOffset = localOff,
				WorldPos = worldPos,
				Color = dStats.BeamColor,
				Scale = scale,
				DroneUid = firingDrone.Uid,
				ShotIndex = shotIdx,
			})
		end

		syncStateToClient(player)
		return
	end

	-- ------------------------------------------------------------------------
	-- STYLE B: MULTI-BULLET SPREAD SHOT / PENTA-SHOT (Per-lane auto-tracking!)
	-- ------------------------------------------------------------------------
	if style == "SpreadPellet" then
		local numPellets = math.max(3, dStats.ProjectilesPerShot or 5)
		local spreadRad = math.rad(dStats.SpreadDeg or 22)
		local baseCF = CFrame.lookAt(Vector3.zero, aimDir)
		local sectorDirs: { Vector3 } = {}
		for pIdx = 1, numPellets do
			local yawOff = ((pIdx - (numPellets + 1) * 0.5) / math.max(1, (numPellets - 1) * 0.5)) * (spreadRad * 0.5)
			local pelletDir = (baseCF * CFrame.Angles(0, yawOff, 0)).LookVector
			table.insert(sectorDirs, pelletDir)
		end
		fireDirectionalSectorVolley(sectorDirs, 16, math.max(1, dStats.Damage * dmgMult), "SpreadPellet")
		return
	end

	-- ------------------------------------------------------------------------
	-- STYLE C: AUTO-TRACKING HOMING BULLETS (Standard, Rapid, Heavy, Sniper, Hybrid!)
	-- ------------------------------------------------------------------------
	local shotCount = (style == "SniperBeam" and (dStats.ProjectilesPerShot or 1) > 1) and dStats.ProjectilesPerShot or 1
	local rawPerDrone = math.max(1, dStats.Damage * dmgMult * shotCount)

	if not (targetModel and targetRoot) then
		-- Still fire visible auto-tracking projectile along cursor ray even into open space!
		DroneBeamFXEvent:FireAllClients(player.UserId, nil, 0, false, pPos + aimDir * math.min(maxRange, 220), {
			Style = style,
			DroneUid = firingDrone.Uid,
			BeamColor = dStats.BeamColor,
			BulletRadius = bulletRadius,
			BulletSpeed = bulletSpeed,
			Bullets = { { Dir = aimDir, HitPos = pPos + aimDir * math.min(maxRange, 220), TargetModel = nil } },
		})
		return
	end

	local hitPos = targetRoot.Position
	local dmg, destroyed = 0, false

	if targetModel:GetAttribute("IsBossPylon") == true then
		dmg, destroyed = extraModules.Boss.ApplyPylonDamage(player, targetModel, rawPerDrone)
	elseif targetModel:GetAttribute("IsWorldBoss") == true then
		dmg, destroyed = extraModules.Boss.ApplyDamage(player, rawPerDrone)
	elseif targetModel.Parent == planetsFolder then
		local vPlr = findPlayerByPlanetModel(targetModel)
		if vPlr then
			dmg, destroyed = applyPvPDamage(player, state, vPlr, rawPerDrone)
		else
			local botTarget = findBotByPlanetModel(targetModel)
			if botTarget then
				dmg, destroyed = applyBotDamage(player, state, botTarget, rawPerDrone)
			end
		end
	else
		dmg, destroyed = applyDamageToNode(player, state, targetModel, targetRoot, rawPerDrone, droneDrill)

		-- Bullet Penetration Attribute Pierce: pierces extra nearby targets behind impact!
		local pierceTargets = math.floor(bPenLvl / 3)
		if pierceTargets > 0 then
			local extraNodes = findAvailableNodesInRadius(targetRoot.Position, 26, targetModel)
			for i = 1, math.min(pierceTargets, #extraNodes) do
				applyDamageToNode(player, state, extraNodes[i].Model, extraNodes[i].Root, rawPerDrone * 0.45, droneDrill)
			end
		end

		-- Heavy Cannon / Destroyer / Annihilator AoE Splash Damage
		if style == "HeavySlug" and (dStats.BlastRadius or 0) > 0 then
			local splashNodes = findAvailableNodesInRadius(targetRoot.Position, dStats.BlastRadius, targetModel)
			for _, item in ipairs(splashNodes) do
				applyDamageToNode(player, state, item.Model, item.Root, rawPerDrone * 0.45, droneDrill)
			end
		end
	end

	-- Launch initial bullet direction along barrel aimDir so client homing curves visibly onto TargetModel!
	local bulletsOut: { { Dir: Vector3, HitPos: Vector3, TargetModel: Model? } } = {
		{ Dir = aimDir, HitPos = hitPos, TargetModel = targetModel },
	}

	-- HybridDrone 360 Rear Auto-Turret Seekers (track nearest shapes/enemies anywhere around you!)
	if dStats.HybridAutoDrones then
		local autoM, autoR, autoP = findBestAutoTrackTarget(pPos, -aimDir, 220, -1.0, player, nil)
		if autoM and autoR and autoP and autoM ~= targetModel then
			if autoM:GetAttribute("IsBossPylon") == true then
				extraModules.Boss.ApplyPylonDamage(player, autoM, rawPerDrone * 0.35)
			elseif autoM:GetAttribute("IsWorldBoss") == true then
				extraModules.Boss.ApplyDamage(player, rawPerDrone * 0.35)
			elseif autoM.Parent == planetsFolder then
				local vPlr = findPlayerByPlanetModel(autoM)
				if vPlr then
					applyPvPDamage(player, state, vPlr, rawPerDrone * 0.35)
				else
					local botTarget = findBotByPlanetModel(autoM)
					if botTarget then
						applyBotDamage(player, state, botTarget, rawPerDrone * 0.35)
					end
				end
			else
				applyDamageToNode(player, state, autoM, autoR, rawPerDrone * 0.35, droneDrill)
			end
			table.insert(bulletsOut, { Dir = -aimDir, HitPos = autoP, TargetModel = autoM })
		end
	end

	DroneBeamFXEvent:FireAllClients(player.UserId, targetModel, dmg, destroyed, hitPos, {
		Style = style,
		DroneUid = firingDrone.Uid,
		BeamColor = dStats.BeamColor,
		BlastRadius = dStats.BlastRadius,
		BurstCount = shotCount,
		BulletRadius = bulletRadius,
		BulletSpeed = bulletSpeed,
		Bullets = bulletsOut,
	})
end)

-- H2D. Detonate All Planted Sticky Bombs at Once ([R] or HUD Detonate Button)
DetonateStickyBombsEvent.OnServerEvent:Connect(function(player: Player)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup then
		return
	end
	if #state.StickyBombs == 0 then
		return
	end

	local bombs = state.StickyBombs
	state.StickyBombs = {}

	local bombCount = #bombs
	local comboMult = 1.0 + math.min(1.20, (bombCount - 1) * 0.08)
	local blastResults = {}
	local totalAllDamage = 0

	for _, b in ipairs(bombs) do
		local blastPos = b.WorldPos
		if b.TargetRoot and b.TargetRoot.Parent and b.TargetModel and (
			b.TargetRoot:GetAttribute("Available") == true
			or b.TargetModel:GetAttribute("IsBossPylon") == true
			or b.TargetModel:GetAttribute("IsWorldBoss") == true
			or b.TargetModel.Parent == planetsFolder
		) then
			blastPos = b.TargetRoot.CFrame:PointToWorldSpace(b.LocalOffset)
		end

		local bombDamage = 0
		-- Always hit attached target first (Boss Pylon, World Boss, Shape or Rival Planet)
		if b.TargetModel and b.TargetRoot and b.TargetRoot.Parent then
			if b.TargetModel:GetAttribute("IsBossPylon") == true then
				local dealt = extraModules.Boss.ApplyPylonDamage(player, b.TargetModel, b.Damage * comboMult)
				bombDamage += dealt
			elseif b.TargetModel:GetAttribute("IsWorldBoss") == true then
				local dealt = extraModules.Boss.ApplyDamage(player, b.Damage * comboMult)
				bombDamage += dealt
			elseif b.TargetModel.Parent == planetsFolder then
				local vPlr = findPlayerByPlanetModel(b.TargetModel)
				if vPlr then
					local dealt = applyPvPDamage(player, state, vPlr, b.Damage * comboMult)
					bombDamage += dealt
				else
					local botTarget = findBotByPlanetModel(b.TargetModel)
					if botTarget then
						local dealt = applyBotDamage(player, state, botTarget, b.Damage * comboMult)
						bombDamage += dealt
					end
				end
			elseif b.TargetRoot:GetAttribute("Available") == true then
				local dealt = applyDamageToNode(player, state, b.TargetModel, b.TargetRoot, b.Damage * comboMult, b.DrillPower)
				bombDamage += dealt
			end
		end

		-- AoE Splash across nearby Space Shapes, Boss Pylons, World Boss & Rival Planets within BlastRadius
		for _, pEntry in ipairs(extraModules.Boss.GetActivePylons()) do
			if pEntry.Model ~= b.TargetModel then
				local pyDist = (pEntry.Root.Position - blastPos).Magnitude
				if pyDist <= (b.BlastRadius + 11) then
					local falloff = math.clamp(1.0 - (pyDist / math.max(1, b.BlastRadius + 11)) * 0.4, 0.55, 1.0)
					local dealt = extraModules.Boss.ApplyPylonDamage(player, pEntry.Model, b.Damage * comboMult * falloff)
					bombDamage += dealt
				end
			end
		end

		local activeBoss = extraModules.Boss.GetActiveBoss()
		if activeBoss and activeBoss.Model ~= b.TargetModel then
			local bDist = (activeBoss.Position - blastPos).Magnitude
			if bDist <= (b.BlastRadius + 24) then
				local falloff = math.clamp(1.0 - (bDist / math.max(1, b.BlastRadius + 24)) * 0.4, 0.55, 1.0)
				local dealt = extraModules.Boss.ApplyDamage(player, b.Damage * comboMult * falloff)
				bombDamage += dealt
			end
		end
		local nearby = findAvailableNodesInRadius(blastPos, b.BlastRadius, b.TargetModel)
		for _, item in ipairs(nearby) do
			local falloff = math.clamp(1.0 - (item.Dist / math.max(1, b.BlastRadius)) * 0.4, 0.55, 1.0)
			local dealt = applyDamageToNode(player, state, item.Model, item.Root, b.Damage * comboMult * falloff, b.DrillPower)
			bombDamage += dealt
		end
		for rivalPlr, rState in pairs(playerStates) do
			if rivalPlr ~= player and rState.InSpaceArena and rState.PlanetModel ~= b.TargetModel then
				local dist = (rState.PlanetPosition - blastPos).Magnitude
				if dist <= (b.BlastRadius + 16 * getPlanetScaleFactor(rState)) then
					local falloff = math.clamp(1.0 - (dist / math.max(1, b.BlastRadius + 16)) * 0.4, 0.55, 1.0)
					local dealt = applyPvPDamage(player, state, rivalPlr, b.Damage * comboMult * falloff)
					bombDamage += dealt
				end
			end
		end
		for _, bot in pairs(aiBots) do
			if bot.Alive and bot.PlanetModel ~= b.TargetModel then
				local dist = (bot.Position - blastPos).Magnitude
				local botRad = 18 * math.clamp(0.95 + ((bot.Level or 1) - 1) * 0.025, 0.95, 2.2)
				if dist <= (b.BlastRadius + botRad) then
					local falloff = math.clamp(1.0 - (dist / math.max(1, b.BlastRadius + 16)) * 0.4, 0.55, 1.0)
					local dealt = applyBotDamage(player, state, bot, b.Damage * comboMult * falloff)
					bombDamage += dealt
				end
			end
		end

		totalAllDamage += bombDamage
		table.insert(blastResults, {
			Pos = blastPos,
			Radius = b.BlastRadius,
			Color = b.Color,
			Damage = bombDamage,
		})
	end

	StickyBombFXEvent:FireAllClients("DetonateAll", player.UserId, blastResults)
	syncStateToClient(player)

	if bombCount >= 2 then
		NotificationEvent:FireClient(
			player,
			string.format(
				"💥 DETONATED %d STICKY BOMBS! (%s Total Blast DMG • %.1fx Combo)",
				bombCount,
				PlanetConfig.FormatNumber(totalAllDamage),
				comboMult
			),
			Color3.fromRGB(255, 125, 45)
		)
	end
end)

local function clearAllPlayerBombs(player: Player, state: PlayerState)
	if #state.StickyBombs > 0 then
		state.StickyBombs = {}
		StickyBombFXEvent:FireAllClients("ClearPlayer", player.UserId, nil)
	end
end

-- H2E. Exclusive Developer Admin Console Handler (Only Fintanfire & pizqwe + Creator/Studio)
AdminCommandEvent.OnServerEvent:Connect(function(player: Player, cmd: string, arg1: any, arg2: any)
	if not PlanetConfig.IsAdminPlayer(player) then
		return
	end
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(cmd) ~= "string" then
		return
	end

	local toastMsg = ""
	if cmd == "SetClass" and type(arg1) == "string" then
		local cDef = PlanetConfig.Companions[arg1]
		if not cDef then
			return
		end
		if arg1 ~= "StickyBomber" then
			clearAllPlayerBombs(player, state)
		end
		local updated = false
		for _, d in ipairs(state.Companions) do
			if d.Uid == "Drone_PathMain" then
				d.Id = arg1
				d.Equipped = true
				updated = true
				break
			end
		end
		if not updated then
			for _, d in ipairs(state.Companions) do
				if d.Equipped then
					d.Id = arg1
					updated = true
					break
				end
			end
		end
		if not updated then
			table.insert(state.Companions, 1, {
				Uid = "Drone_PathMain",
				Id = arg1,
				Level = 1,
				IsGolden = false,
				Equipped = true,
			})
		end
		state.DronePathClassId = arg1
		toastMsg = "Switched main drone to " .. cDef.Name
	elseif cmd == "AddBasicDrone" then
		if #state.Companions < 50 then
			nextCompanionUid += 1
			table.insert(state.Companions, {
				Uid = "Drone_" .. tostring(nextCompanionUid),
				Id = "BasicDrone",
				Level = 1,
				IsGolden = false,
				Equipped = (getEquippedCount(state) < state.MaxEquippedDrones),
			})
			toastMsg = "Added Lv.1 Basic Drone!"
		else
			toastMsg = "Hangar full (50/50)"
		end
	elseif cmd == "EquipAll5Paths" then
		clearAllPlayerBombs(player, state)
		local order = PlanetConfig.FirstPathDroneOrder or { "RapidPulse", "HeavyCannon", "LongRangeScout", "SpreadShot", "StickyBomber" }
		local newFleet: { CompanionInstance } = {}
		for idx, cId in ipairs(order) do
			local uid = (idx == 1) and "Drone_PathMain" or ("Drone_AdminPath_" .. tostring(idx))
			table.insert(newFleet, {
				Uid = uid,
				Id = cId,
				Level = 1,
				IsGolden = false,
				Equipped = true,
			})
		end
		state.Companions = newFleet
		state.DronePathClassId = order[1] or "RapidPulse"
		toastMsg = "Equipped all 5 First-Path Drones!"
	elseif cmd == "ResetBasicFleet" then
		clearAllPlayerBombs(player, state)
		state.Companions = {
			{
				Uid = "Drone_PathMain",
				Id = "BasicDrone",
				Level = 1,
				IsGolden = false,
				Equipped = true,
			},
		}
		state.DronePathClassId = "BasicDrone"
		toastMsg = "Reset fleet to 1 Basic Drone"
	elseif cmd == "SetLevel" then
		local maxLv = PlanetConfig.MaxPlayerLevel or 45
		local lvl = math.clamp(math.floor(tonumber(arg1) or 5), 1, maxLv)
		state.Level = lvl
		state.XP = 0
		state.XPToNextLevel = PlanetConfig.GetXPForLevel(lvl)
		local earnedPts = 0
		for lv = 2, lvl do
			earnedPts += PlanetConfig.GetStatPointsForLevelUp(lv)
		end
		local spentPts = getTotalUpgradeLevels(state)
		state.UpgradePoints = math.max(0, earnedPts - spentPts)
		rebuildPlayerPlanet(player)
		toastMsg = string.format("Set Player Level -> Lv.%d (%d Free Stat Pts)", lvl, state.UpgradePoints)
	elseif cmd == "AddLevels" then
		local maxLv = PlanetConfig.MaxPlayerLevel or 45
		local oldLv = state.Level or 1
		local delta = math.clamp(math.floor(tonumber(arg1) or 5), 1, maxLv)
		local newLv = math.clamp(oldLv + delta, 1, maxLv)
		local addPts = 0
		for lv = oldLv + 1, newLv do
			addPts += PlanetConfig.GetStatPointsForLevelUp(lv)
		end
		state.Level = newLv
		state.XP = 0
		state.XPToNextLevel = PlanetConfig.GetXPForLevel(state.Level)
		state.UpgradePoints = (state.UpgradePoints or 0) + addPts
		rebuildPlayerPlanet(player)
		toastMsg = string.format("+%d Levels -> Now Lv.%d (+%d Pts)", newLv - oldLv, state.Level, addPts)
	elseif cmd == "ResetAllLv1" then
		clearAllPlayerBombs(player, state)
		state.Level = 1
		state.XP = 0
		state.XPToNextLevel = PlanetConfig.GetXPForLevel(1)
		state.UpgradePoints = 0
		for k, _ in pairs(state.PlanetUpgrades) do
			state.PlanetUpgrades[k] = 0
		end
		state.Companions = {
			{
				Uid = "Drone_PathMain",
				Id = "BasicDrone",
				Level = 1,
				IsGolden = false,
				Equipped = true,
			},
		}
		state.DronePathClassId = "BasicDrone"
		rebuildPlayerPlanet(player)
		toastMsg = "Reset to Lv.1 + Starter Basic Drone"
	elseif cmd == "AddUpgradePoints" then
		local addPts = math.clamp(math.floor(tonumber(arg1) or 10), 1, 100)
		state.UpgradePoints = (state.UpgradePoints or 0) + addPts
		toastMsg = string.format("+%d [Q] Stat Points", addPts)
	elseif cmd == "BoostCombatStats" then
		for _, sDef in ipairs(PlanetConfig.DiepStats) do
			state.PlanetUpgrades[sDef.Id] = sDef.MaxLevel or 7
		end
		rebuildPlayerPlanet(player)
		toastMsg = "Maxed all 8 Diep.io Stats (7/7)!"
	elseif cmd == "ResetCombatStats" then
		for _, sDef in ipairs(PlanetConfig.DiepStats) do
			state.PlanetUpgrades[sDef.Id] = 0
		end
		rebuildPlayerPlanet(player)
		toastMsg = "Reset all 8 [Q] Stats to 0/7"
	elseif cmd == "LevelUpDrones" then
		local addLv = math.clamp(math.floor(tonumber(arg1) or 5), 1, 25)
		for _, d in ipairs(state.Companions) do
			if d.Equipped then
				d.Level = math.clamp((d.Level or 1) + addLv, 1, PlanetConfig.MaxDroneLevel)
			end
		end
		toastMsg = string.format("Leveled up equipped drones +%d", addLv)
	elseif cmd == "GiveResources" then
		state.Resources.Minerals += 10000
		state.Gems += 5000
		toastMsg = "+10,000 Minerals & +5,000 Gems"
	elseif cmd == "EnterSpace" then
		enterSpaceArena(player)
		toastMsg = "Launched into Space Arena!"
	elseif cmd == "GoHub" then
		returnPlayerToHub(player)
		toastMsg = "Returned to Hub Observation Deck!"
	elseif cmd == "SpawnRogueCore" or cmd == "SpawnTestAsteroids" then
		if not state.InSpaceArena then
			enterSpaceArena(player)
		end
		local dir = (typeof(arg1) == "Vector3" and arg1.Magnitude > 0.01) and arg1.Unit or Vector3.new(0, 0, -1)
		local spawned = SpaceWorldBuilder.SpawnAdminTestAsteroids(state.PlanetPosition, dir)
		toastMsg = string.format("Spawned %d Diep.io Space Shapes & Rogue Core ahead!", spawned)
	elseif cmd == "UnlockAllStations" then
		for _, st in ipairs(PlanetConfig.SpaceStations) do
			state.UnlockedStations[st.Id] = true
		end
		toastMsg = "Unlocked all Deep-Space Stations!"
	elseif cmd == "SpawnWorldBoss" then
		extraModules.Boss.ForceSpawnNextBoss()
		toastMsg = "Summoning Cosmic World Boss near Center Nest!"
	elseif cmd == "ClearOwnedGamepasses" then
		state.OwnedGamepasses = {}
		toastMsg = "Cleared saved test Gamepasses! Set real PassIds in PlanetConfig.luau to test live prompts."
	else
		return
	end

	syncStateToClient(player)
	NotificationEvent:FireClient(player, "🛠️ [ADMIN] " .. toastMsg, Color3.fromRGB(255, 215, 65))
end)

-- H2F. Interactive Tutorial Actions, Galactic Contracts Claim & Permanent Star Mastery
extraRemotes.TutorialAction.OnServerEvent:Connect(function(player: Player, action: string)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(action) ~= "string" then
		return
	end
	if action == "Boosted" then
		if extraModules.AdvanceTutorial then
			extraModules.AdvanceTutorial(player, state, "BoostFlight")
		end
	elseif action == "Skip" then
		state.TutorialCompleted = true
		syncStateToClient(player)
		NotificationEvent:FireClient(player, "📘 Tutorial skipped. Visit Cadet Guide at the Hub anytime to replay!", Color3.fromRGB(165, 200, 245))
	elseif action == "Restart" then
		state.TutorialStep = 1
		state.TutorialCompleted = false
		state.TutorialMineCount = 0
		syncStateToClient(player)
		NotificationEvent:FireClient(player, "📘 Interactive Academy Tutorial restarted at Step 1!", Color3.fromRGB(56, 235, 255))
	end
end)

extraRemotes.ClaimContract.OnServerEvent:Connect(function(player: Player, slotIdx: number)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(slotIdx) ~= "number" then
		return
	end
	local ok, claimed = extraModules.Prog.ClaimContract(state, math.floor(slotIdx))
	if not ok or not claimed then
		return
	end
	state.Resources.Minerals += (claimed.RewardMinerals or 0)
	state.Gems += (claimed.RewardGems or 0)
	grantPlayerXP(player, state, claimed.RewardXP or 0)
	extraRemotes.SoundCue:FireClient(player, "ContractComplete", 1.1)
	NotificationEvent:FireClient(
		player,
		string.format(
			"🎯 CONTRACT CLAIMED (%s)! +%d XP, +%d Minerals, +%d 💎 (New Contract Rolled!)",
			claimed.Title,
			claimed.RewardXP,
			claimed.RewardMinerals,
			claimed.RewardGems
		),
		Color3.fromRGB(78, 248, 165)
	)
	if extraModules.AdvanceTutorial then
		extraModules.AdvanceTutorial(player, state, "ClaimContract")
	end
	syncStateToClient(player)
end)

extraRemotes.BuyMastery.OnServerEvent:Connect(function(player: Player, upgradeId: string)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(upgradeId) ~= "string" then
		return
	end
	local spec = PlanetConfig.StarMasteryUpgrades[upgradeId]
	if not spec then
		return
	end
	state.StarMastery = state.StarMastery or {}
	local curLv = tonumber((state.StarMastery :: any)[upgradeId]) or 0
	if curLv >= (spec.MaxLevel or 10) then
		NotificationEvent:FireClient(player, spec.Name .. " is already at MAX Lv.10!", Color3.fromRGB(255, 215, 75))
		return
	end
	local cost = extraModules.Prog.GetMasteryCost(upgradeId, curLv)
	if state.Gems < cost.Gems or state.Resources.Minerals < cost.Minerals then
		NotificationEvent:FireClient(
			player,
			string.format("Need %s 💎 & %s Minerals for %s!", PlanetConfig.FormatNumber(cost.Gems), PlanetConfig.FormatNumber(cost.Minerals), spec.Name),
			Color3.fromRGB(255, 95, 95)
		)
		return
	end
	state.Gems -= cost.Gems
	state.Resources.Minerals -= cost.Minerals;
	(state.StarMastery :: any)[upgradeId] = curLv + 1
	extraRemotes.SoundCue:FireClient(player, "Purchase", 1.15)
	syncStateToClient(player)
	NotificationEvent:FireClient(
		player,
		string.format("⭐ STAR MASTERY UPGRADED: %s -> Lv.%d (%s)!", spec.Name, curLv + 1, spec.BonusPerLevelText),
		Color3.fromRGB(85, 235, 255)
	)
end)

-- H2G. Daily Login Calendar & Monetization Store Handlers
extraRemotes.ClaimDailyReward.OnServerEvent:Connect(function(player: Player)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup then
		return
	end
	local ok, reward = extraModules.Prog.ClaimDailyReward(state)
	if not ok or not reward then
		NotificationEvent:FireClient(
			player,
			"⏰ Daily Reward already claimed today! Return tomorrow to keep your streak!",
			Color3.fromRGB(255, 165, 75)
		)
		return
	end

	local gemPay = tonumber(reward.Gems) or 0
	local minPay = tonumber(reward.Minerals) or 0
	local spinPay = tonumber(reward.Spins) or 0
	state.Gems += gemPay
	state.Resources.Minerals += minPay
	state.FreeSpins = (state.FreeSpins or 0) + spinPay

	local extraTxt = ""
	if spinPay > 0 then
		extraTxt ..= string.format(" +%d Spins!", spinPay)
	end
	if type(reward.BoosterId) == "string" and (reward.BoosterSecs or 0) > 0 then
		state.ActiveBoosters[reward.BoosterId] = (state.ActiveBoosters[reward.BoosterId] or 0) + reward.BoosterSecs
		extraTxt ..= " +15m Hyper Booster!"
	end

	recalculateRates(player, state)
	extraRemotes.SoundCue:FireClient(player, (reward.Day == 7) and "SpinJackpot" or "ContractComplete", 1.15)
	syncStateToClient(player)
	task.spawn(function()
		extraModules.Data.SaveProfile(player, state)
	end)

	NotificationEvent:FireClient(
		player,
		string.format("📅 DAY %d CLAIMED (%s)! +%d 💎, +%s Minerals%s", reward.Day, reward.Title, gemPay, PlanetConfig.FormatNumber(minPay), extraTxt),
		Color3.fromRGB(255, 215, 72)
	)
end)

extraRemotes.StorePurchase.OnServerEvent:Connect(function(player: Player, kind: string, itemId: string)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(kind) ~= "string" or type(itemId) ~= "string" then
		return
	end
	extraModules.Store.HandleStoreRequest(player, state, kind, itemId)
end)

extraRemotes.ActivateOverdrive.OnServerEvent:Connect(function(player: Player)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or not state.InSpaceArena then
		return
	end
	local now = os.clock()
	if now < (state.OverdriveEndsAt or 0) then
		return
	end
	if (state.OverdriveCharge or 0) < 100 then
		NotificationEvent:FireClient(
			player,
			string.format("⚡ Overdrive charging (%d%% / 100%%) — shatter shapes or rivals to charge!", math.floor(state.OverdriveCharge or 0)),
			Color3.fromRGB(255, 195, 75)
		)
		return
	end
	state.OverdriveCharge = 0
	state.OverdriveEndsAt = now + 8.0
	state.ShieldUntil = math.max(state.ShieldUntil or 0, now + 2.5)
	recalculateRates(player, state)
	extraRemotes.SoundCue:FireClient(player, "ClassEvolve", 1.18)
	NotificationEvent:FireClient(
		player,
		"⚡ COSMIC OVERDRIVE ACTIVATED! (+45% Fire Rate, +35% Speed, +30% DMG for 8s!)",
		Color3.fromRGB(255, 224, 72)
	)
	syncStateToClient(player)
end)

extraRemotes.ApplyBuildPreset.OnServerEvent:Connect(function(player: Player, presetKey: string)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(presetKey) ~= "string" then
		return
	end
	local preset = PlanetConfig.StatBuildPresets and PlanetConfig.StatBuildPresets[presetKey]
	if not preset or type(preset.Order) ~= "table" then
		return
	end
	if (state.UpgradePoints or 0) <= 0 then
		NotificationEvent:FireClient(player, "⭐ No free Stat Points right now — level up in Space Arena first!", Color3.fromRGB(255, 115, 95))
		return
	end
	local spentNow = 0
	local maxPt = PlanetConfig.MaxStatPointLevel or 7
	while (state.UpgradePoints or 0) > 0 do
		local allocatedOne = false
		for _, statId in ipairs(preset.Order) do
			if (state.UpgradePoints or 0) <= 0 then
				break
			end
			local cur = state.PlanetUpgrades[statId] or 0
			if cur < maxPt then
				state.PlanetUpgrades[statId] = cur + 1
				state.UpgradePoints -= 1
				spentNow += 1
				allocatedOne = true
			end
		end
		if not allocatedOne then
			break
		end
	end
	if spentNow > 0 then
		rebuildPlayerPlanet(player)
		extraRemotes.SoundCue:FireClient(player, "Purchase", 1.12)
		if extraModules.AdvanceTutorial then
			extraModules.AdvanceTutorial(player, state, "SpendStat")
		end
		NotificationEvent:FireClient(
			player,
			string.format("⚡ APPLIED %s BUILD PRESET (+%d Stat Pts)!", string.upper(preset.Name), spentNow),
			Color3.fromRGB(85, 240, 175)
		)
	end
end)

extraModules.Store.Init({
	GetState = function(plr: Player)
		return playerStates[plr]
	end,
	OnPurchaseGranted = function(plr: Player, st: { [string]: any }, msg: string, isGold: boolean?)
		recalculateRates(plr, st :: PlayerState)
		syncStateToClient(plr)
		extraRemotes.SoundCue:FireClient(plr, "Purchase", 1.15)
		NotificationEvent:FireClient(
			plr,
			msg,
			isGold and Color3.fromRGB(255, 215, 65) or Color3.fromRGB(165, 210, 255)
		)
		task.spawn(function()
			extraModules.Data.SaveProfile(plr, st)
		end)
	end,
	SummonWorldBoss = function()
		extraModules.Boss.ForceSpawnNextBoss()
	end,
	ActivateServerBoost = function(buyerName: string, seconds: number)
		if extraModules.ActivateServerBoost then
			extraModules.ActivateServerBoost(buyerName, seconds)
		end
	end,
})

-- Start Cosmic World Boss Cycle (Solar Dreadnought & Void Leviathan)
extraModules.Boss.Start({
	SyncRemote = extraRemotes.BossEventSync,
	NotificationRemote = NotificationEvent,
	SoundCueRemote = extraRemotes.SoundCue,
	DroneBeamFXRemote = DroneBeamFXEvent,
	BossTelegraphRemote = extraRemotes.BossTelegraphFX,
	IsPlayerInArena = function(plr: Player): boolean
		local st = playerStates[plr]
		return st ~= nil and st.InSpaceArena == true
	end,
	GetPlayerPlanetPos = function(plr: Player): Vector3?
		local st = playerStates[plr]
		return st and st.PlanetPosition or nil
	end,
	GetPlayerPlanetModel = function(plr: Player): Model?
		local st = playerStates[plr]
		return st and st.PlanetModel or nil
	end,
	DamagePlayer = function(plr: Player, dmg: number, sourceName: string)
		applyPvPDamage(nil, nil, plr, dmg, sourceName)
	end,
	OnPlayerHitBoss = function(plr: Player, dmg: number)
		local st = playerStates[plr]
		if not st then
			return
		end
		local doneContracts = extraModules.Prog.RecordContractProgress(st, "BossDamage", dmg)
		if #doneContracts > 0 then
			extraRemotes.SoundCue:FireClient(plr, "ContractComplete", 1.0)
			NotificationEvent:FireClient(plr, "🎯 CONTRACT READY TO CLAIM: " .. doneContracts[1] .. "!", Color3.fromRGB(78, 245, 165))
		else
			extraRemotes.SoundCue:FireClient(plr, "HitMarker", 0.95)
		end
		if (st.TutorialStep or 1) == 7 and not st.TutorialCompleted and extraModules.AdvanceTutorial then
			extraModules.AdvanceTutorial(plr, st, "ClaimContract")
		end
	end,
	OnPylonDestroyed = function(attacker: Player?, remainingPylons: number, _pos: Vector3)
		if attacker then
			local st = playerStates[attacker]
			if st then
				st.Gems += 25
				grantPlayerXP(attacker, st, 150)
				syncStateToClient(attacker)
			end
		end
		extraRemotes.SoundCue:FireAllClients("ExplosionBig", 1.0)
		local attackerName = attacker and attacker.DisplayName or "Arena Fleet"
		if remainingPylons <= 0 then
			NotificationEvent:FireAllClients(
				string.format("🔥 %s SHATTERED ALL 6 SHIELD PYLONS! BOSS CORE TAKES +35%% BONUS DMG!", attackerName),
				Color3.fromRGB(75, 245, 255)
			)
		else
			NotificationEvent:FireAllClients(
				string.format("🛡️ %s shattered a Boss Shield Pylon! (%d/6 shields remaining)", attackerName, remainingPylons),
				Color3.fromRGB(95, 225, 255)
			)
		end
		extraRemotes.KillFeed:FireAllClients({
			Kind = "Pylon",
			Killer = attackerName,
			Victim = string.format("Boss Pylon (%d left)", remainingPylons),
		})
	end,
	OnBossDefeated = function(killer: Player?, tmpl: any, contributions: { [number]: number }, totalDmg: number)
		for uid, dmg in pairs(contributions) do
			local p = Players:GetPlayerByUserId(uid)
			local st = p and playerStates[p]
			if p and st then
				local share = math.clamp(dmg / math.max(1, totalDmg), 0.15, 1.0)
				local isKiller = (killer == p)
				local bonusMult = share + (isKiller and 0.65 or 0)
				local xpPay = math.max(150, math.floor(tmpl.RewardXP * bonusMult + 0.5))
				local minPay = math.max(400, math.floor(tmpl.RewardMinerals * bonusMult + 0.5))
				local gemPay = math.max(30, math.floor(tmpl.RewardGems * bonusMult + 0.5))
				st.Resources.Minerals += minPay
				st.Gems += gemPay
				if isKiller then
					st.FreeSpins = (st.FreeSpins or 0) + 1
				end
				grantPlayerXP(p, st, xpPay)
				extraRemotes.SoundCue:FireClient(p, "ClassEvolve", 1.05)
				local killerTag = isKiller and " (+FINAL BLOW JACKPOT +1 SPIN!)" or ""
				NotificationEvent:FireClient(
					p,
					string.format("👑 WORLD BOSS DEFEATED! +%s XP, +%s Minerals, +%d 💎%s", PlanetConfig.FormatNumber(xpPay), PlanetConfig.FormatNumber(minPay), gemPay, killerTag),
					Color3.fromRGB(255, 215, 65)
				)
				syncStateToClient(p)
			end
		end
		local kName = killer and killer.DisplayName or "The Arena Fleet"
		NotificationEvent:FireAllClients(
			string.format("🏆 %s vanquished %s at Center Nest!", kName, tmpl.Name),
			Color3.fromRGB(255, 220, 75)
		)
		extraRemotes.KillFeed:FireAllClients({
			Kind = "Boss",
			Killer = kName,
			Victim = tmpl.Name,
		})
	end,
})

-- H3. Buy Timed Booster with Star Gems
BuyBoosterEvent.OnServerEvent:Connect(function(player: Player, boosterId: string)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(boosterId) ~= "string" then
		return
	end

	local bDef = nil
	for _, b in ipairs(PlanetConfig.Boosters) do
		if b.Id == boosterId then
			bDef = b
			break
		end
	end
	if not bDef then
		return
	end

	if state.Gems < bDef.GemCost then
		NotificationEvent:FireClient(
			player,
			string.format("Need %d Star Gems to activate %s!", bDef.GemCost, bDef.Name),
			Color3.fromRGB(255, 95, 95)
		)
		return
	end

	state.Gems -= bDef.GemCost
	state.ActiveBoosters[boosterId] = (state.ActiveBoosters[boosterId] or 0) + bDef.Duration
	syncStateToClient(player)

	NotificationEvent:FireClient(
		player,
		string.format("ACTIVATED %s (+15 Minutes)!", bDef.Name),
		bDef.Color
	)
end)

-- H4. Claim Timed Playtime Gift
ClaimPlaytimeGiftEvent.OnServerEvent:Connect(function(player: Player, giftId: number)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(giftId) ~= "number" then
		return
	end

	local gDef = PlanetConfig.PlaytimeRewards[giftId]
	if not gDef then
		return
	end
	if state.ClaimedPlaytimeGifts[giftId] then
		NotificationEvent:FireClient(player, "Gift already claimed!", Color3.fromRGB(255, 195, 75))
		return
	end
	if state.PlaytimeSeconds < gDef.TimeReq then
		NotificationEvent:FireClient(player, "Keep playing to unlock this Playtime Gift!", Color3.fromRGB(255, 110, 95))
		return
	end

	state.ClaimedPlaytimeGifts[giftId] = true
	if gDef.Gems then
		state.Gems += gDef.Gems
	end
	if type(gDef.Resources) == "table" then
		for rKey, rAmt in pairs(gDef.Resources :: any) do
			if (state.Resources :: any)[rKey] ~= nil then
				(state.Resources :: any)[rKey] += rAmt
			end
		end
	elseif type(gDef.Resources) == "number" then
		local amt = math.floor(gDef.Resources)
		state.Resources.Minerals += amt
		state.Resources.Biomass += amt
		state.Resources.Energy += amt
		state.Resources.Tech += amt
	end
	if gDef.BoosterId and gDef.BoosterSecs then
		state.ActiveBoosters[gDef.BoosterId] = (state.ActiveBoosters[gDef.BoosterId] or 0) + gDef.BoosterSecs
	end
	if gDef.AllBoostSecs then
		for _, b in ipairs(PlanetConfig.Boosters) do
			state.ActiveBoosters[b.Id] = (state.ActiveBoosters[b.Id] or 0) + gDef.AllBoostSecs
		end
	end

	syncStateToClient(player)
	NotificationEvent:FireClient(
		player,
		string.format("CLAIMED %s: %s!", gDef.Label, gDef.RewardText),
		Color3.fromRGB(105, 255, 155)
	)
end)

-- H5. Redeem Simulator Promo Code
RedeemPromoCodeEvent.OnServerEvent:Connect(function(player: Player, rawCode: string)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(rawCode) ~= "string" then
		return
	end

	local code = string.upper(string.gsub(rawCode, "%s+", ""))
	local cDef = (PlanetConfig.PromoCodes :: any)[code]
	if not cDef then
		NotificationEvent:FireClient(
			player,
			"Invalid Code! Try: DIEPIO, FREESPIN, COSMIC2026, STARFARER, GALAXY, GEMS500",
			Color3.fromRGB(255, 95, 95)
		)
		return
	end
	if state.RedeemedCodes[code] then
		NotificationEvent:FireClient(player, "You already redeemed code " .. code .. "!", Color3.fromRGB(255, 195, 75))
		return
	end

	state.RedeemedCodes[code] = true
	if cDef.Gems then
		state.Gems += cDef.Gems
	end
	if cDef.Resources then
		state.Resources.Minerals += cDef.Resources
	end
	if cDef.FreeSpins then
		state.FreeSpins = (state.FreeSpins or 0) + cDef.FreeSpins
	end
	if cDef.BoosterId and cDef.BoosterSecs then
		state.ActiveBoosters[cDef.BoosterId] = (state.ActiveBoosters[cDef.BoosterId] or 0) + cDef.BoosterSecs
	end

	syncStateToClient(player)
	NotificationEvent:FireClient(
		player,
		string.format("CODE REDEEMED (%s): %s!", code, cDef.Desc),
		Color3.fromRGB(95, 245, 255)
	)
end)

-- H5B. Lucky Spin Wheel Handler (Timed Free Spins + Gem Spins!)
SpinWheelEvent.OnServerEvent:Connect(function(player: Player, mode: string?)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup then
		return
	end

	local now = os.clock()
	local cd = PlanetConfig.SpinCooldownSeconds or 300
	if (state.FreeSpins or 0) < 1 and (now - (state.LastFreeSpinTime or 0)) >= cd then
		state.FreeSpins = 1
		state.LastFreeSpinTime = now
	end

	if (state.FreeSpins or 0) >= 1 and mode ~= "ForceGems" then
		state.FreeSpins -= 1
		state.LastFreeSpinTime = now
	else
		local cost = PlanetConfig.SpinCostGems or 75
		if (state.Gems or 0) < cost then
			NotificationEvent:FireClient(
				player,
				string.format("Need %d Star Gems (or wait for your Free Spin)!", cost),
				Color3.fromRGB(255, 95, 95)
			)
			return
		end
		state.Gems -= cost
	end

	local prizes = PlanetConfig.SpinWheelPrizes or {}
	local totalW = 0
	for _, pr in ipairs(prizes) do
		totalW += (pr.Weight or 10)
	end
	local roll = math.random() * math.max(1, totalW)
	local chosenIdx = 1
	local chosenPrize = prizes[1]
	local acc = 0
	for idx, pr in ipairs(prizes) do
		acc += (pr.Weight or 10)
		if roll <= acc then
			chosenIdx = idx
			chosenPrize = pr
			break
		end
	end

	if chosenPrize then
		if chosenPrize.RewardType == "Minerals" then
			state.Resources.Minerals += (chosenPrize.Amount or 150)
		elseif chosenPrize.RewardType == "Gems" then
			state.Gems += (chosenPrize.Amount or 75)
		elseif chosenPrize.RewardType == "Booster" and chosenPrize.BoosterId then
			state.ActiveBoosters[chosenPrize.BoosterId] = (state.ActiveBoosters[chosenPrize.BoosterId] or 0) + (chosenPrize.Amount or 300)
		elseif chosenPrize.RewardType == "Drone" and #state.Companions < 50 then
			nextCompanionUid += 1
			table.insert(state.Companions, {
				Uid = "Drone_Spin_" .. tostring(nextCompanionUid),
				Id = chosenPrize.DroneId or "BasicDrone",
				Level = chosenPrize.Level or 3,
				IsGolden = chosenPrize.IsGolden == true,
				Equipped = (getEquippedCount(state) < state.MaxEquippedDrones),
			})
			state.DronesHatched += 1
		end
	end

	syncStateToClient(player)
	SpinResultEvent:FireClient(player, chosenIdx, chosenPrize)
end)

-- H5C. Join Group & Free Community Chest Handler
ClaimGroupRewardEvent.OnServerEvent:Connect(function(player: Player)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup then
		return
	end
	if state.ClaimedGroupReward then
		NotificationEvent:FireClient(player, "You already claimed the Community Group Chest!", Color3.fromRGB(255, 195, 75))
		return
	end
	local grpId = PlanetConfig.GroupId or 0
	if grpId > 0 then
		local ok, inGroup = pcall(function()
			return player:IsInGroup(grpId)
		end)
		if ok and not inGroup then
			NotificationEvent:FireClient(player, "Join the game's Roblox Group first to unlock this Chest!", Color3.fromRGB(255, 115, 95))
			return
		end
	end

	local rw = PlanetConfig.GroupReward or { Gems = 250, Minerals = 150, FreeSpins = 1 }
	state.ClaimedGroupReward = true
	state.Gems += (rw.Gems or 250)
	state.Resources.Minerals += (rw.Minerals or 150)
	state.FreeSpins = (state.FreeSpins or 0) + (rw.FreeSpins or 1)
	syncStateToClient(player)
	NotificationEvent:FireClient(
		player,
		string.format("⭐ CLAIMED GROUP REWARD: +%d Gems, +%d Minerals & +%d Free Spin!", rw.Gems or 250, rw.Minerals or 150, rw.FreeSpins or 1),
		Color3.fromRGB(88, 245, 155)
	)
end)

-- H6. Buy Permanent Cosmic Shard Upgrade
BuyShardUpgradeEvent.OnServerEvent:Connect(function(player: Player, shardUpgId: string)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup or type(shardUpgId) ~= "string" then
		return
	end

	local sDef = nil
	for _, s in ipairs(PlanetConfig.ShardUpgrades) do
		if s.Id == shardUpgId then
			sDef = s
			break
		end
	end
	if not sDef then
		return
	end

	local lvl = state.ShardUpgrades[shardUpgId] or 0
	if lvl >= sDef.MaxLevel then
		NotificationEvent:FireClient(player, "Shard Mastery already at Max Level!", Color3.fromRGB(255, 215, 80))
		return
	end

	local cost = math.max(1, math.floor(sDef.BaseShardCost * math.pow(sDef.CostScale, lvl)))
	if state.CosmicShards < cost then
		NotificationEvent:FireClient(
			player,
			string.format("Need %d Cosmic Shards! (Ascend your planet to earn Shards!)", cost),
			Color3.fromRGB(255, 95, 95)
		)
		return
	end

	state.CosmicShards -= cost
	state.ShardUpgrades[shardUpgId] = lvl + 1
	syncStateToClient(player)

	NotificationEvent:FireClient(
		player,
		string.format("SHARD MASTERY UPGRADED: %s (Lv.%d)!", sDef.Name, lvl + 1),
		Color3.fromRGB(215, 115, 255)
	)
end)

-- I. Planetary Ascension / Rebirth Handler
AscendPlanetEvent.OnServerEvent:Connect(function(player: Player)
	local state = playerStates[player]
	if not state or not state.HasCompletedSetup then
		return
	end
	local reqValue = math.floor(32000 * math.pow(4.2, state.Ascensions))
	if state.PlanetValueScore < reqValue then
		NotificationEvent:FireClient(
			player,
			string.format("Need %s Planet Value Score to Ascend!", PlanetConfig.FormatNumber(reqValue)),
			Color3.fromRGB(255, 105, 105)
		)
		return
	end

	local shardsEarned = math.max(1, 1 + math.floor(state.Ascensions * 0.8) + math.floor(state.RankIndex / 4))
	state.Ascensions += 1
	state.CosmicShards += shardsEarned
	local newMult = math.pow(2.5, state.Ascensions)

	-- Keep Gems, CosmicShards, Companions, DroneSlotLevel, UnlockedStations, and ShardUpgrades!
	state.Resources = { Minerals = 0, Biomass = 0, Energy = 0, Tech = 0 }
	state.Population = 15.0 * math.pow(1.5, state.Ascensions)
	state.Level = 1
	state.XP = 0
	state.XPToNextLevel = PlanetConfig.GetXPForLevel(1)
	state.UpgradePoints = 0
	state.TotalScore = 0
	state.PlanetUpgrades = {
		HealthRegen = 0,
		MaxHealth = 0,
		BodyDamage = 0,
		BulletSpeed = 0,
		BulletPenetration = 0,
		DroneAttackDamage = 0,
		DroneReloadSpeed = 0,
		MovementSpeed = 0,
	}
	state.MachineTiers = {}
	state.RankIndex = 1
	state.HighestRankReached = 1
	returnPlayerToHub(player)

	NotificationEvent:FireClient(
		player,
		string.format(
			"ASCENSION #%d COMPLETE! +%d Cosmic Shards & Permanent %sx All Yields!",
			state.Ascensions,
			shardsEarned,
			PlanetConfig.FormatNumber(newMult)
		),
		Color3.fromRGB(255, 215, 65)
	)
end)

-- J. Instant Warp Back to Walkable Hub Deck
TeleportToHubEvent.OnServerEvent:Connect(function(player: Player)
	returnPlayerToHub(player, "Returned to Hub Observation Deck!", Color3.fromRGB(0, 235, 255))
end)

-- ============================================================================
-- 6. PROCEDURAL SPACE CHUNK STREAMING LOOP (Every 0.60s)
-- ============================================================================
task.spawn(function()
	while true do
		task.wait(0.60)
		local activePositions: { Vector3 } = {}
		for _, state in pairs(playerStates) do
			if state.HasCompletedSetup and state.InSpaceArena then
				table.insert(activePositions, state.PlanetPosition)
			end
		end
		if #activePositions > 0 then
			SpaceWorldBuilder.UpdateProceduralChunks(activePositions)
		end
	end
end)

-- 6B. DIEP.IO HEARTBEAT LOOP (Shield Regen + Rammer Body Damage + Black Hole Hazard, Every 0.25s)
task.spawn(function()
	while true do
		task.wait(0.25)
		local now = os.clock()
		for player, state in pairs(playerStates) do
			if not state.InSpaceArena then
				local char = player.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if (not char) or (not hrp) or (hum and hum.Health <= 0) then
					local hubSpawn = Workspace:FindFirstChild("HubSpawnLocation")
					if hubSpawn and hubSpawn:IsA("SpawnLocation") then
						player.RespawnLocation = hubSpawn
					end
					if not state._LastReloadAt or (now - state._LastReloadAt) > 2.5 then
						state._LastReloadAt = now
						task.spawn(function()
							pcall(function()
								player:LoadCharacter()
							end)
						end)
					end
				elseif (hrp.Position - HUB_LOBBY_SPAWN).Magnitude > 145 or hrp.Position.Y < (SpaceWorldBuilder.HUB_ORIGIN.Y - 30) then
					pcall(function()
						player:RequestStreamAroundAsync(HUB_LOBBY_SPAWN)
					end)
					hrp.Anchored = false
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.AssemblyAngularVelocity = Vector3.zero
					char:PivotTo(CFrame.new(HUB_LOBBY_SPAWN))
				end
			else
				-- Health Regen (Out-of-combat surge after 2s + 15% constant trickle)
				if state.HP < state.MaxHP then
					local outOfCombat = (now - (state.LastDamageTime or 0)) >= 2.0
					local regenRate = (state.Rates.HealthRegenRate or 5) * (outOfCombat and 1.0 or 0.15)
					state.HP = math.min(state.MaxHP, state.HP + regenRate * 0.25)
					syncPlanetWorldHUD(state)
				end

				-- Center Black Hole Singularity Hazard Core (< 36 studs)
				if (state.PlanetPosition - SpaceWorldBuilder.CENTER_NEST_POS).Magnitude < 36 and now >= (state.ShieldUntil or 0) then
					applyPvPDamage(nil, nil, player, 12)
				end

				-- Rammer Planet Body Collision Damage (Shapes, Rival Planets, Bots, Boss & Pylons)
				local planetRad = 18 * getPlanetScaleFactor(state)
				local bodyDmg = state.Rates.BodyDamage or 24
				if (now - (state.LastRamTime or 0)) >= 0.35 then
					local nearbyShapes = findAvailableNodesInRadius(state.PlanetPosition, planetRad + 9, nil)
					if #nearbyShapes > 0 then
						state.LastRamTime = now
						for _, item in ipairs(nearbyShapes) do
							local _, shapeBroken = applyDamageToNode(player, state, item.Model, item.Root, bodyDmg, math.max(1, state.Rates.DrillPower or 1))
							local nodeType = tostring(item.Model:GetAttribute("NodeType") or "Meteorite")
							local baseShapeDmg = (nodeType == "RogueCore") and 42
								or ((nodeType == "NebulaGeode") and 26
								or ((nodeType == "CrystalComet") and 16 or 9))
							local selfContactDmg = math.max(2, math.floor(baseShapeDmg / (1 + (state.PlanetUpgrades.BodyDamage or 0) * 0.25) + 0.5))
							applyPvPDamage(
								nil,
								nil,
								player,
								selfContactDmg,
								item.Model.Name,
								item.Root.Position,
								true,
								shapeBroken and nil or item.Model,
								78
							)
							if not state.InSpaceArena then
								break
							end
						end
					end

					if state.InSpaceArena then
						for rivalPlr, rState in pairs(playerStates) do
							if rivalPlr ~= player and rState.InSpaceArena then
								local rivalRad = 18 * getPlanetScaleFactor(rState)
								if (state.PlanetPosition - rState.PlanetPosition).Magnitude <= (planetRad + rivalRad - 2) then
									state.LastRamTime = now
									local rivalPos = rState.PlanetPosition
									local myPos = state.PlanetPosition
									applyPvPDamage(player, state, rivalPlr, bodyDmg, nil, myPos, true, state.PlanetModel, 98)
									applyPvPDamage(rivalPlr, rState, player, rState.Rates.BodyDamage or 24, nil, rivalPos, true, rState.PlanetModel, 98)
								end
							end
						end
					end

					if state.InSpaceArena then
						for _, bot in pairs(aiBots) do
							if bot.Alive then
								local botRad = 18 * math.clamp(0.95 + ((bot.Level or 1) - 1) * 0.025, 0.95, 2.2)
								if (state.PlanetPosition - bot.Position).Magnitude <= (planetRad + botRad - 2) then
									state.LastRamTime = now
									local _, botDead = applyBotDamage(player, state, bot, bodyDmg)
									applyPvPDamage(
										nil,
										nil,
										player,
										bot.BodyDamage or 22,
										bot.Name,
										bot.Position,
										true,
										botDead and nil or bot.PlanetModel,
										96
									)
								end
							end
						end
					end

					if state.InSpaceArena then
						for _, pEntry in ipairs(extraModules.Boss.GetActivePylons()) do
							local pyPos = pEntry.Root.Position
							if (state.PlanetPosition - pyPos).Magnitude <= (planetRad + 10) then
								state.LastRamTime = now
								local _, pyBroken = extraModules.Boss.ApplyPylonDamage(player, pEntry.Model, bodyDmg)
								applyPvPDamage(nil, nil, player, 28, "Boss Shield Pylon", pyPos, true, pyBroken and nil or pEntry.Model, 110)
								break
							end
						end
					end

					if state.InSpaceArena then
						local activeBoss = extraModules.Boss.GetActiveBoss()
						if activeBoss and (state.PlanetPosition - activeBoss.Position).Magnitude <= (planetRad + 22) then
							state.LastRamTime = now
							extraModules.Boss.ApplyDamage(player, bodyDmg)
							applyPvPDamage(nil, nil, player, 46, activeBoss.Name, activeBoss.Position, true, activeBoss.Model, 125)
						end
					end

					-- Heavy Solar Corona Burn Contact Damage (flying into Destructible Cosmic Stars!)
					if state.InSpaceArena and (now - ((state :: any).LastStarBurnTime or 0)) >= 0.45 then
						local starsChunk = nodesFolder:FindFirstChild("SpaceChunk_CosmicStars")
						if starsChunk then
							for _, starModel in ipairs(starsChunk:GetChildren()) do
								if starModel:IsA("Model") and starModel:GetAttribute("Available") == true then
									local sRoot = starModel.PrimaryPart
									local starRad = tonumber(starModel:GetAttribute("StarRadius")) or 100
									if sRoot and (state.PlanetPosition - sRoot.Position).Magnitude <= (starRad * 1.15 + planetRad) then
										local sAny = state :: any
										sAny.LastStarBurnTime = now
										local burnDmg = math.max(24, math.floor((state.MaxHP or 150) * 0.18))
										local starName = tostring(starModel:GetAttribute("NodeTitle") or "Cosmic Star")
										if (now - (sAny.LastStarWarnTime or 0)) >= 2.5 then
											sAny.LastStarWarnTime = now
											NotificationEvent:FireClient(
												player,
												"🔥 SOLAR CORONA BURN! Pull back from the star!",
												Color3.fromRGB(255, 118, 42)
											)
										end
										applyPvPDamage(nil, nil, player, burnDmg, starName .. " (Solar Burn)", sRoot.Position, true, nil, 135)
										break
									end
								end
							end
						end
					end
				end
			end
		end
	end
end)

-- 6B-BOTS. AI RIVAL PLANET BOTS (6 Widely-Spread Organic Lv.1 Miners That Evolve Over Time)
do
	local BOT_ROSTER = {
		{ Id = -101, Name = "NovaMiner", PreferredBiome = "Oceanic", OrbitRadius = 640, StartAngle = 0 },
		{ Id = -102, Name = "StarDrifter", PreferredBiome = "Terrestrial", OrbitRadius = 820, StartAngle = 60 },
		{ Id = -103, Name = "VoidSeeker", PreferredBiome = "Volcanic", OrbitRadius = 980, StartAngle = 120 },
		{ Id = -104, Name = "SolarForge", PreferredBiome = "Bioluminescent", OrbitRadius = 1140, StartAngle = 180 },
		{ Id = -105, Name = "NebulaPilot", PreferredBiome = "Terrestrial", OrbitRadius = 740, StartAngle = 240 },
		{ Id = -106, Name = "OceanicVoyager", PreferredBiome = "CryoGlacial", OrbitRadius = 1320, StartAngle = 300 },
	}

	local STAT_KEYS = { "HealthRegen", "MaxHealth", "BodyDamage", "BulletSpeed", "BulletPenetration", "BulletDamage", "Reload", "MovementSpeed" }

	local NATURAL_BOT_BIOMES = {
		Oceanic = { WaterColor = { 24, 96, 198 }, LandColor = { 62, 168, 92 }, TreeColor = { 34, 134, 68 }, RockColor = { 108, 118, 134 }, AtmosphereColor = { 96, 190, 245 } },
		Terrestrial = { WaterColor = { 22, 92, 186 }, LandColor = { 68, 174, 82 }, TreeColor = { 34, 136, 54 }, RockColor = { 118, 124, 136 }, AtmosphereColor = { 110, 192, 248 } },
		CryoGlacial = { WaterColor = { 26, 86, 152 }, LandColor = { 164, 204, 228 }, TreeColor = { 92, 158, 192 }, RockColor = { 126, 146, 172 }, AtmosphereColor = { 142, 212, 246 } },
		Bioluminescent = { WaterColor = { 18, 74, 146 }, LandColor = { 46, 158, 122 }, TreeColor = { 36, 188, 154 }, RockColor = { 82, 96, 124 }, AtmosphereColor = { 78, 216, 192 } },
		Volcanic = { WaterColor = { 224, 96, 26 }, LandColor = { 66, 58, 66 }, TreeColor = { 88, 68, 68 }, RockColor = { 54, 48, 56 }, AtmosphereColor = { 245, 132, 62 } },
	}

	local function pickBotBiome(_preferred: string?): string
		local order = PlanetConfig.PlanetTypeOrder or { "Terrestrial", "Oceanic", "Volcanic", "CryoGlacial", "Crystalline", "Bioluminescent", "CyberForge", "GasGiant", "BlackHole" }
		return order[math.random(1, #order)]
	end

	local function getBotEvoTier(level: number?): number
		return PlanetConfig.GetPlanetEvolutionTier(level or 1).Tier
	end

	local function getBotScale(bot: any): number
		return math.clamp(1.0 + ((bot.Level or 1) - 1) * 0.022, 1.0, 2.05)
	end

	local function buildBotLook(chosenBiome: string): any
		local pt = PlanetConfig.PlanetTypes[chosenBiome] or PlanetConfig.PlanetTypes.Terrestrial
		local colors = pt and pt.DefaultColors or {}
		return {
			Biome = chosenBiome,
			PlanetType = chosenBiome,
			CoreShape = "RoundSphere",
			RingStyle = "None",
			MoonStyle = "None",
			WaterColor = colors.WaterColor or { 22, 92, 186 },
			LandColor = colors.LandColor or { 68, 174, 82 },
			TreeColor = colors.TreeColor or { 34, 136, 54 },
			RockColor = colors.RockColor or { 118, 124, 136 },
			AtmosphereColor = colors.AtmosphereColor or { 110, 192, 248 },
		}
	end

	local function rebuildBotPlanetModel(bot: any)
		local look = buildBotLook(bot.Biome or "Terrestrial")
		if bot.PlanetModel and bot.PlanetModel.Parent then
			bot.PlanetModel:Destroy()
		end
		local pm = PlanetGenerator.BuildPlanetModel(bot.Name, look, nil, nil, getBotScale(bot), false, getBotEvoTier(bot.Level))
		pm:SetAttribute("OwnerUserId", bot.BotId)
		pm:SetAttribute("IsAIBot", true)
		pm:SetAttribute("BotTargetPos", bot.Position)
		pm:SetAttribute("BotSpinAngle", bot.SpinAngle or 0)
		pm:SetAttribute("BotScale", getBotScale(bot))
		pm:PivotTo(CFrame.new(bot.Position))
		pm.Parent = planetsFolder
		bot.PlanetModel = pm
		bot.DroneModel = nil
	end

	local function rebuildBotDroneModel(bot: any)
		if not bot.PlanetModel or not bot.PlanetModel.Parent then
			return
		end
		if bot.DroneModel and bot.DroneModel.Parent then
			bot.DroneModel:Destroy()
		end
		local dm = PlanetGenerator.BuildCompanionDroneModel(bot.DroneId or "BasicDrone", false, bot.Level or 1)
		dm.Name = "BotDrone_" .. bot.Name
		dm:PivotTo(CFrame.new(bot.Position + Vector3.new(20, 4, 0)))
		dm.Parent = bot.PlanetModel
		bot.DroneModel = dm
	end

	local function evolveBotAtLevel(bot: any)
		local node = (PlanetConfig.DroneEvolutionTree :: any)[bot.DroneId or "BasicDrone"]
		if not node or not node.NextChoices or #node.NextChoices == 0 then
			return
		end
		local nextId = node.NextChoices[math.random(1, #node.NextChoices)]
		local nextNode = (PlanetConfig.DroneEvolutionTree :: any)[nextId]
		if nextNode and (bot.Level or 1) >= (nextNode.UnlockLevel or 99) then
			bot.DroneId = nextId
			rebuildBotDroneModel(bot)
		end
	end

	local function applyBotStats(bot: any)
		local st = bot.Stats
		local oldMax = bot.MaxHP or 150
		bot.MaxHP = 150 + (bot.Level - 1) * 6 + (st.MaxHealth or 0) * 55
		if bot.MaxHP > oldMax then
			bot.HP = math.min(bot.MaxHP, (bot.HP or 150) + (bot.MaxHP - oldMax))
		end
		bot.HealthRegenRate = 4 + (st.HealthRegen or 0) * 6
		bot.BodyDamage = 14 + (st.BodyDamage or 0) * 18
		bot.MoveSpeed = 52 + (st.MovementSpeed or 0) * 7
		bot.ReloadFactor = 1 + (st.Reload or 0) * 0.12
	end

	local function grantBotXP(bot: any, xpAmount: number)
		local gain = math.max(1, math.floor(xpAmount + 0.5))
		bot.XP = (bot.XP or 0) + gain
		bot.TotalScore = (bot.TotalScore or 0) + gain
		local maxBotLv = 45
		local evolved = false
		while bot.Level < maxBotLv and bot.XP >= PlanetConfig.GetXPForLevel(bot.Level) do
			bot.XP -= PlanetConfig.GetXPForLevel(bot.Level)
			bot.Level += 1
			local pts = PlanetConfig.GetStatPointsForLevelUp(bot.Level)
			for _ = 1, pts do
				local candidates = {}
				for _, sk in ipairs(STAT_KEYS) do
					if (bot.Stats[sk] or 0) < 7 then
						table.insert(candidates, sk)
					end
				end
				if #candidates > 0 then
					local pick = candidates[math.random(1, #candidates)]
					bot.Stats[pick] = (bot.Stats[pick] or 0) + 1
				end
			end
			applyBotStats(bot)
			if bot.Level == 5 or bot.Level == 15 or bot.Level == 30 then
				evolveBotAtLevel(bot)
				evolved = true
			end
			if bot.Level == 10 or bot.Level == 25 or bot.Level == 45 then
				rebuildBotPlanetModel(bot)
				rebuildBotDroneModel(bot)
				evolved = true
			end
		end
		if not evolved and bot.PlanetModel then
			bot.PlanetModel:SetAttribute("BotScale", getBotScale(bot))
		end
		syncBotWorldHUD(bot)
	end

	local function applyBotDamageToNode(bot: any, targetModel: Model, targetRoot: BasePart, rawDmg: number)
		if not targetRoot or not targetRoot.Parent or targetRoot:GetAttribute("Available") ~= true then
			return
		end
		local maxHP = (targetRoot:GetAttribute("MaxHP") :: number) or 40
		local curHP = (targetRoot:GetAttribute("HP") :: number) or maxHP
		local dmg = math.max(1, math.floor(rawDmg + 0.5))
		local newHP = math.max(0, curHP - dmg)
		targetModel:SetAttribute("HP", newHP)
		targetRoot:SetAttribute("HP", newHP)
		if newHP <= 0 then
			targetModel:SetAttribute("Available", false)
			targetRoot:SetAttribute("Available", false)
			setModelVisibility(targetModel, false)
			local xpReward = (targetRoot:GetAttribute("XPReward") :: number) or 22
			grantBotXP(bot, xpReward)
			local savedModel = targetModel
			local savedRoot = targetRoot
			local savedMaxHP = maxHP
			local respawnDelay = tonumber(targetModel:GetAttribute("RespawnTime")) or 20
			task.delay(respawnDelay, function()
				respawnNodeAtRandomPos(savedModel, savedRoot, savedMaxHP)
			end)
		end
	end

	local function spawnBot(def: any)
		local ang = math.rad(def.StartAngle + math.random(-15, 15))
		local r = def.OrbitRadius + math.random(-80, 80)
		local spawnPos = Vector3.new(math.cos(ang) * r, 48 + math.random(-35, 35), math.sin(ang) * r)
		local chosenBiome = pickBotBiome(def.PreferredBiome)

		local bot = aiBots[def.Id] or {}
		bot.BotId = def.Id
		bot.Name = def.Name
		bot.Biome = chosenBiome
		bot.DroneId = "BasicDrone"
		bot.OrbitRadius = def.OrbitRadius
		bot.Level = 1
		bot.XP = 0
		bot.TotalScore = 0
		bot.Kills = 0
		bot.Stats = {
			HealthRegen = 0,
			MaxHealth = 0,
			BodyDamage = 0,
			BulletSpeed = 0,
			BulletPenetration = 0,
			BulletDamage = 0,
			Reload = 0,
			MovementSpeed = 0,
		}
		bot.MaxHP = 150
		bot.HP = 150
		applyBotStats(bot)

		bot.Position = spawnPos
		bot.HeadingAngle = ang + math.pi * 0.5
		bot.SpinAngle = math.random() * math.pi * 2
		bot.Alive = true
		bot.AggroPlayer = nil
		bot.AggroUntil = 0
		bot.LastDamageTime = os.clock()
		bot.LastShotTime = os.clock() + math.random() * 0.8

		rebuildBotPlanetModel(bot)
		rebuildBotDroneModel(bot)
		syncBotWorldHUD(bot)
		aiBots[def.Id] = bot
	end

	for _, def in ipairs(BOT_ROSTER) do
		spawnBot(def)
	end

	task.spawn(function()
		while true do
			local dt = 0.15
			task.wait(dt)
			local now = os.clock()

			for _, def in ipairs(BOT_ROSTER) do
				local bot = aiBots[def.Id]
				if bot then
					if not bot.Alive then
						if now >= (bot.RespawnAt or 0) then
							spawnBot(def)
						end
					else
						-- Out-of-combat HP regeneration (3s delay)
						if bot.HP < bot.MaxHP and (now - (bot.LastDamageTime or 0)) >= 3.0 then
							bot.HP = math.min(bot.MaxHP, bot.HP + (bot.HealthRegenRate or 4) * dt)
							syncBotWorldHUD(bot)
						end

						local bPos = bot.Position
						-- Only engage a player if they attacked this bot OR came within 135 studs!
						local combatPlr: Player? = nil
						local combatPlrPos: Vector3? = nil
						if bot.AggroPlayer and now < (bot.AggroUntil or 0) then
							local aggSt = playerStates[bot.AggroPlayer]
							if aggSt and aggSt.InSpaceArena and aggSt.PlanetModel and now >= (aggSt.ShieldUntil or 0) and not aggSt.IsCloaked then
								local d = (aggSt.PlanetPosition - bPos).Magnitude
								if d <= 340 then
									combatPlr = bot.AggroPlayer
									combatPlrPos = aggSt.PlanetPosition
								end
							end
						end
						if not combatPlr then
							local closeDist = 135
							for plr, st in pairs(playerStates) do
								if st.InSpaceArena and st.PlanetModel and now >= (st.ShieldUntil or 0) and not st.IsCloaked then
									local d = (st.PlanetPosition - bPos).Magnitude
									if d < closeDist then
										closeDist = d
										combatPlr = plr
										combatPlrPos = st.PlanetPosition
									end
								end
							end
						end

						-- Steering: Peaceful mining toward nearby Space Shape, or kite/retaliate on combatPlr!
						local nearNodes = findAvailableNodesInRadius(bPos, 260, nil)
						local mineTarget = (#nearNodes > 0) and nearNodes[1] or nil
						local desiredPos: Vector3
						local centerPos = SpaceWorldBuilder.CENTER_NEST_POS
						local centerDist = (bPos - centerPos).Magnitude
						if centerDist < 125 then
							desiredPos = bPos + (bPos - centerPos).Unit * 140
						elseif combatPlr and combatPlrPos then
							local distToPlr = (combatPlrPos - bPos).Magnitude
							if distToPlr < 95 then
								desiredPos = bPos + (bPos - combatPlrPos).Unit * 80
							else
								desiredPos = combatPlrPos
							end
						elseif mineTarget and mineTarget.Dist > 70 then
							desiredPos = mineTarget.Root.Position
						else
							bot.HeadingAngle += dt * 0.14
							local ty = 48 + math.sin(bot.HeadingAngle * 2.0 + math.abs(bot.BotId)) * 32
							desiredPos = Vector3.new(math.cos(bot.HeadingAngle) * bot.OrbitRadius, ty, math.sin(bot.HeadingAngle) * bot.OrbitRadius)
						end

						local moveVec = desiredPos - bPos
						if moveVec.Magnitude > 1.5 then
							bPos += moveVec.Unit * ((bot.MoveSpeed or 52) * dt)
						end
						bot.Position = Vector3.new(
							math.clamp(bPos.X, -2400, 2400),
							math.clamp(bPos.Y, -160, 280),
							math.clamp(bPos.Z, -2400, 2400)
						)
						bot.SpinAngle += dt * 0.75

						-- Replicate smooth target attributes instead of choppy 6Hz CFrame snaps; client Lerps at 60 FPS!
						local pm = bot.PlanetModel
						if pm and pm.Parent then
							local aimLook = combatPlrPos
								or (mineTarget and mineTarget.Root.Position)
								or (bot.Position + Vector3.new(math.cos(bot.SpinAngle), 0, math.sin(bot.SpinAngle)) * 45)
							pm:SetAttribute("BotTargetPos", bot.Position)
							pm:SetAttribute("BotSpinAngle", bot.SpinAngle)
							pm:SetAttribute("BotAimPos", aimLook)
							pm:SetAttribute("BotScale", getBotScale(bot))
						end

						-- AI Mining / Defensive Combat Firing
						local dStats = PlanetConfig.GetDroneStats(bot.DroneId or "BasicDrone", bot.Level or 1, false)
						local fireInterval = math.max(0.55, ((dStats.FireCooldown or 0.7) * 1.45) / (bot.ReloadFactor or 1))
						if (now - (bot.LastShotTime or 0)) >= fireInterval then
							local targetM: Model? = nil
							local targetR: BasePart? = nil
							local targetP: Vector3? = nil
							local targetPlr: Player? = nil

							if combatPlr and combatPlrPos then
								local pSt = playerStates[combatPlr]
								if pSt and pSt.PlanetModel and pSt.PlanetModel.PrimaryPart then
									targetM = pSt.PlanetModel
									targetR = pSt.PlanetModel.PrimaryPart
									targetP = combatPlrPos
									targetPlr = combatPlr
								end
							elseif mineTarget then
								targetM = mineTarget.Model
								targetR = mineTarget.Root
								targetP = mineTarget.Root.Position
							end

							if targetM and targetR and targetP then
								bot.LastShotTime = now
								local shotDir = (targetP - bot.Position).Magnitude > 0.1 and (targetP - bot.Position).Unit or Vector3.new(0, 0, -1)
								local arcDir = (CFrame.lookAt(Vector3.zero, shotDir) * CFrame.Angles(0, math.rad(12), 0)).LookVector
								local bDmgLvl = (bot.Stats and bot.Stats.BulletDamage) or 0
								local botDmg = math.floor(6 + (bot.Level or 1) * 0.45 + bDmgLvl * 2.2)
								local killed = false

								if targetPlr then
									local dealt, isDead = applyPvPDamage(nil, nil, targetPlr, botDmg, bot.Name)
									botDmg = dealt
									killed = isDead
								else
									applyBotDamageToNode(bot, targetM, targetR, math.max(10, botDmg * 1.5))
								end

								DroneBeamFXEvent:FireAllClients(bot.BotId, targetM, botDmg, killed, targetP, {
									Style = dStats.ProjectileStyle or "Standard",
									DroneUid = "Bot_" .. tostring(bot.BotId),
									BeamColor = dStats.BeamColor or Color3.fromRGB(255, 115, 95),
									BulletRadius = dStats.BulletRadius or 1.45,
									BulletSpeed = math.min(240, dStats.BulletSpeed or 200),
									Bullets = { { Dir = arcDir, HitPos = targetP, TargetModel = targetM } },
								})
							end
						end
					end
				end
			end
		end
	end)
end

-- 6C. TOP-10 DIEP.IO LIVE LEADERBOARD, #1 KING CROWN & HUB WALLBOARD SYNC (Every 1.5s)
task.spawn(function()
	local leaderCrown: Model? = nil
	local lastLeaderId: number? = nil
	while true do
		task.wait(1.5)
		local board: { { UserId: number, Name: string, Level: number, Score: number, ClassName: string, Kills: number } } = {}
		for player, state in pairs(playerStates) do
			local cDef = PlanetConfig.Companions[state.DronePathClassId or "BasicDrone"]
			local isVip = (state.OwnedGamepasses and state.OwnedGamepasses.VIPCommander == true)
			table.insert(board, {
				UserId = player.UserId,
				Name = (isVip and "[VIP] " or "") .. player.DisplayName,
				Level = state.Level or 1,
				Score = math.max(state.TotalScore or 0, state.PlanetValueScore or 0),
				ClassName = cDef and cDef.Name or "Basic",
				Kills = state.Kills or 0,
			})
		end
		for _, bot in pairs(aiBots) do
			if bot.Alive then
				local cDef = PlanetConfig.Companions[bot.DroneId or "BasicDrone"]
				table.insert(board, {
					UserId = bot.BotId,
					Name = "[AI] " .. bot.Name,
					Level = bot.Level or 1,
					Score = bot.TotalScore or 0,
					ClassName = cDef and cDef.Name or "Rival",
					Kills = bot.Kills or 0,
				})
			end
		end
		table.sort(board, function(a, b)
			return a.Score > b.Score
		end)
		local top10 = {}
		for i = 1, math.min(10, #board) do
			table.insert(top10, board[i])
		end

		-- Attach/Update #1 King Leader Crown & Compass Data
		local kingRec = top10[1]
		local kingModel: Model? = nil
		if kingRec then
			for _, pm in ipairs(planetsFolder:GetChildren()) do
				if pm:IsA("Model") and tonumber(pm:GetAttribute("OwnerUserId")) == kingRec.UserId then
					kingModel = pm
					break
				end
			end
		end
		local kingInfo: { [string]: any }? = nil
		if kingRec and kingModel and kingModel.PrimaryPart then
			local kp = kingModel:GetPivot().Position
			kingInfo = {
				UserId = kingRec.UserId,
				Name = kingRec.Name,
				Level = kingRec.Level,
				Position = kp,
			}
			if (not leaderCrown) or (not leaderCrown.Parent) or lastLeaderId ~= kingRec.UserId then
				if leaderCrown then
					leaderCrown:Destroy()
				end
				leaderCrown = PlanetGenerator.BuildLeaderCrown(12)
				leaderCrown.Parent = kingModel
				lastLeaderId = kingRec.UserId
			end
			local kr = kingModel.PrimaryPart.Size.Y * 0.5
			leaderCrown:PivotTo(CFrame.new(kp + Vector3.new(0, kr + 6, 0)))
		elseif leaderCrown then
			leaderCrown:Destroy()
			leaderCrown = nil
			lastLeaderId = nil
		end

		LeaderboardSyncEvent:FireAllClients(top10, kingInfo)

		-- Update 3D Hub Leaderboard Monument
		local hubWall = cosmosModel:FindFirstChild("HubLeaderboardSurfaceGui", true)
		local wallBg = hubWall and hubWall:FindFirstChildOfClass("Frame")
		if wallBg then
			for r = 1, 8 do
				local rowLbl = wallBg:FindFirstChild("Row_" .. r) :: TextLabel?
				if rowLbl then
					local rec = top10[r]
					if rec then
						rowLbl.Visible = true
						rowLbl.Text = string.format("  #%d  %s  (Lv.%d • %s)  —  %s", r, rec.Name, rec.Level, rec.ClassName, PlanetConfig.FormatNumber(rec.Score))
					else
						rowLbl.Visible = false
					end
				end
			end
		end
	end
end)

-- 7. Continuous Economy, Free Spin Cooldown, Playtime & Booster Tick Loop (Every 1.0 Second)
task.spawn(function()
	while true do
		task.wait(1.0)
		local now = os.clock()
		local spinCd = PlanetConfig.SpinCooldownSeconds or 300
		for player, state in pairs(playerStates) do
			if state.HasCompletedSetup then
				state.PlaytimeSeconds += 1
				for bKey, rem in pairs(state.ActiveBoosters) do
					if rem > 0 then
						state.ActiveBoosters[bKey] = math.max(0, rem - 1)
					end
				end
				if (state.FreeSpins or 0) < 1 and (now - (state.LastFreeSpinTime or 0)) >= spinCd then
					state.FreeSpins = 1
					state.LastFreeSpinTime = now
					NotificationEvent:FireClient(player, "🎡 Your FREE Lucky Spin at the Hub Wheel is READY!", Color3.fromRGB(247, 117, 214))
				end
			end

			extraModules.Prog.DecayCombo(state, now)
			recalculateRates(player, state)
			state.BestLevel = math.max(state.BestLevel or 1, state.Level or 1)
			state.BestScore = math.max(state.BestScore or 0, math.floor(math.max(state.TotalScore or 0, state.PlanetValueScore or 0)))
			extraModules.GlobalLB.UpdatePlayerRecords(player, state)
			syncStateToClient(player)
		end
	end
end)

-- 8. Social Loop: Squads/Alliances (Friendly-Fire Off + 15% Assist XP) & King-of-the-Hill Center Nest Control
local function updatePlayerSquadAttributes()
	for plr, st in pairs(playerStates) do
		if st.PlanetModel and st.PlanetModel.Parent then
			st.PlanetModel:SetAttribute("SquadId", playerSquadId[plr.UserId] or "")
		end
	end
end

local function broadcastSocialSync()
	local now = os.clock()
	local onlineList: { { UserId: number, Name: string, SquadId: string } } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		table.insert(onlineList, {
			UserId = p.UserId,
			Name = p.DisplayName,
			SquadId = playerSquadId[p.UserId] or "",
		})
	end
	for _, p in ipairs(Players:GetPlayers()) do
		local sqId = playerSquadId[p.UserId] or ""
		local membersList: { { UserId: number, Name: string, IsLeader: boolean } } = {}
		local sq = (sqId ~= "") and squadsById[sqId] or nil
		if sq then
			for _, mUid in ipairs(sq.Members) do
				local mPlr = Players:GetPlayerByUserId(mUid)
				table.insert(membersList, {
					UserId = mUid,
					Name = mPlr and mPlr.DisplayName or ("Player " .. tostring(mUid)),
					IsLeader = (sq.LeaderId == mUid),
				})
			end
		end
		local inv = pendingSquadInvites[p.UserId]
		if inv and now > inv.ExpiresAt then
			pendingSquadInvites[p.UserId] = nil
			inv = nil
		end
		extraRemotes.SocialSync:FireClient(p, {
			SquadId = sqId,
			SquadMembers = membersList,
			PendingInvite = inv and { FromUserId = inv.FromUserId, FromName = inv.FromName, SquadId = inv.SquadId } or nil,
			OnlinePlayers = onlineList,
			Nest = {
				OwnerUserId = nestControl.OwnerUserId,
				OwnerName = nestControl.OwnerName,
				OwnerSquadId = nestControl.OwnerSquadId,
				CapturerUserId = nestControl.CapturerUserId,
				CapturerName = nestControl.CapturerName,
				Progress = math.floor(nestControl.Progress + 0.5),
				Contested = nestControl.Contested,
			},
		})
	end
end

extraRemotes.SquadAction.OnServerEvent:Connect(function(player: Player, action: string, targetUserId: number?)
	if type(action) ~= "string" then
		return
	end
	local uid = player.UserId
	if action == "Invite" and type(targetUserId) == "number" then
		local tgt = Players:GetPlayerByUserId(math.floor(targetUserId))
		if not tgt or tgt == player then
			return
		end
		local sqId = playerSquadId[uid]
		local sq = sqId and squadsById[sqId] or nil
		if not sq then
			nextSquadSeq += 1
			sqId = "SQ_" .. tostring(nextSquadSeq)
			sq = { Id = sqId, LeaderId = uid, Members = { uid } }
			squadsById[sqId] = sq
			playerSquadId[uid] = sqId
			updatePlayerSquadAttributes()
		end
		if #sq.Members >= 4 then
			NotificationEvent:FireClient(player, "🛡️ Your squad is full (max 4 commanders)!", Color3.fromRGB(255, 195, 75))
			return
		end
		if playerSquadId[tgt.UserId] == sqId then
			return
		end
		pendingSquadInvites[tgt.UserId] = {
			FromUserId = uid,
			FromName = player.DisplayName,
			SquadId = sqId :: string,
			ExpiresAt = os.clock() + 30,
		}
		NotificationEvent:FireClient(player, "🛡️ Invited " .. tgt.DisplayName .. " to your squad!", Color3.fromRGB(115, 225, 255))
		NotificationEvent:FireClient(tgt, "🛡️ " .. player.DisplayName .. " invited you to their Squad!", Color3.fromRGB(115, 225, 255))
		broadcastSocialSync()
	elseif action == "Accept" then
		local inv = pendingSquadInvites[uid]
		pendingSquadInvites[uid] = nil
		if not inv or os.clock() > inv.ExpiresAt then
			NotificationEvent:FireClient(player, "Squad invite expired.", Color3.fromRGB(255, 165, 85))
			broadcastSocialSync()
			return
		end
		local sq = squadsById[inv.SquadId]
		if not sq or #sq.Members >= 4 then
			NotificationEvent:FireClient(player, "That squad is unavailable or full.", Color3.fromRGB(255, 115, 115))
			broadcastSocialSync()
			return
		end
		removePlayerFromSquad(uid)
		table.insert(sq.Members, uid)
		playerSquadId[uid] = sq.Id
		updatePlayerSquadAttributes()
		for _, mUid in ipairs(sq.Members) do
			local mp = Players:GetPlayerByUserId(mUid)
			if mp then
				NotificationEvent:FireClient(mp, "🛡️ " .. player.DisplayName .. " joined the Squad! (Friendly-Fire OFF • +15% Assist XP)", Color3.fromRGB(92, 245, 196))
			end
		end
		broadcastSocialSync()
	elseif action == "Decline" then
		local inv = pendingSquadInvites[uid]
		pendingSquadInvites[uid] = nil
		if inv then
			local fromPlr = Players:GetPlayerByUserId(inv.FromUserId)
			if fromPlr then
				NotificationEvent:FireClient(fromPlr, player.DisplayName .. " declined your squad invite.", Color3.fromRGB(185, 200, 225))
			end
		end
		broadcastSocialSync()
	elseif action == "Leave" then
		local oldSqId = playerSquadId[uid]
		removePlayerFromSquad(uid)
		updatePlayerSquadAttributes()
		NotificationEvent:FireClient(player, "You left your squad.", Color3.fromRGB(185, 200, 225))
		if oldSqId and squadsById[oldSqId] then
			for _, mUid in ipairs(squadsById[oldSqId].Members) do
				local mp = Players:GetPlayerByUserId(mUid)
				if mp then
					NotificationEvent:FireClient(mp, player.DisplayName .. " left the squad.", Color3.fromRGB(205, 215, 232))
				end
			end
		end
		broadcastSocialSync()
	end
end)

task.spawn(function()
	local nestCenter = SpaceWorldBuilder.CENTER_NEST_POS
	local tickCount = 0
	while true do
		task.wait(0.5)
		tickCount += 1

		-- Release nest if owner left Space Arena
		if nestControl.OwnerUserId ~= 0 then
			local ownerPlr = Players:GetPlayerByUserId(nestControl.OwnerUserId)
			local ownerSt = ownerPlr and playerStates[ownerPlr]
			if (not ownerPlr) or (not ownerSt) or (not ownerSt.InSpaceArena) then
				local sqAlive = false
				if nestControl.OwnerSquadId ~= "" and squadsById[nestControl.OwnerSquadId] then
					for _, mUid in ipairs(squadsById[nestControl.OwnerSquadId].Members) do
						local mp = Players:GetPlayerByUserId(mUid)
						local ms = mp and playerStates[mp]
						if mp and ms and ms.InSpaceArena then
							nestControl.OwnerUserId = mp.UserId
							nestControl.OwnerName = mp.DisplayName
							sqAlive = true
							break
						end
					end
				end
				if not sqAlive then
					nestControl.OwnerUserId = 0
					nestControl.OwnerName = ""
					nestControl.OwnerSquadId = ""
					nestControl.Progress = 0
				end
			end
		end

		local groups: { [string]: { Plr: Player, SqId: string } } = {}
		local groupCount = 0
		for plr, st in pairs(playerStates) do
			if st.InSpaceArena and (st.PlanetPosition - nestCenter).Magnitude <= 360 then
				local sqId = playerSquadId[plr.UserId] or ""
				local gKey = (sqId ~= "") and sqId or ("U_" .. tostring(plr.UserId))
				if not groups[gKey] then
					groups[gKey] = { Plr = plr, SqId = sqId }
					groupCount += 1
				end
			end
		end

		local changed = false
		if groupCount == 0 then
			if nestControl.Contested then
				nestControl.Contested = false
				changed = true
			end
			if nestControl.OwnerUserId == 0 and nestControl.Progress > 0 then
				nestControl.Progress = math.max(0, nestControl.Progress - 3)
				if nestControl.Progress == 0 then
					nestControl.CapturerUserId = 0
					nestControl.CapturerName = ""
				end
				changed = true
			end
		elseif groupCount >= 2 then
			if not nestControl.Contested then
				nestControl.Contested = true
				changed = true
			end
		else
			if nestControl.Contested then
				nestControl.Contested = false
				changed = true
			end
			local _, solo = next(groups)
			if solo then
				local isOwnerGroup = (nestControl.OwnerUserId == solo.Plr.UserId)
					or (solo.SqId ~= "" and solo.SqId == nestControl.OwnerSquadId)
				if isOwnerGroup then
					if nestControl.Progress < 100 then
						nestControl.Progress = 100
						changed = true
					end
					nestControl.CapturerUserId = 0
					nestControl.CapturerName = ""
				else
					if nestControl.CapturerUserId ~= solo.Plr.UserId then
						nestControl.CapturerUserId = solo.Plr.UserId
						nestControl.CapturerName = solo.Plr.DisplayName
						nestControl.Progress = 0
					end
					nestControl.Progress = math.min(100, nestControl.Progress + 6.25)
					changed = true
					if nestControl.Progress >= 100 then
						nestControl.OwnerUserId = solo.Plr.UserId
						nestControl.OwnerName = solo.Plr.DisplayName
						nestControl.OwnerSquadId = solo.SqId
						nestControl.CapturerUserId = 0
						nestControl.CapturerName = ""
						NotificationEvent:FireAllClients(
							string.format("👑 %s CAPTURED THE CENTER NEST! (+35%% XP & +25%% Ore/Gems!)", string.upper(solo.Plr.DisplayName)),
							Color3.fromRGB(255, 224, 92)
						)
						broadcastSocialSync()
					end
				end
			end
		end

		if changed or (tickCount % 2 == 0) then
			broadcastSocialSync()
		end
	end
end)
