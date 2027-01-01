--!strict
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlanetConfig = require(Shared:WaitForChild("PlanetConfig"))
local PlanetGenerator = require(Shared:WaitForChild("PlanetGenerator"))
local AssetManifest = require(Shared:WaitForChild("AssetManifest"))

local Remotes = ReplicatedStorage:WaitForChild("PlanetRemotes")
local UpgradePlanetValueEvent = Remotes:WaitForChild("UpgradePlanetValue") :: RemoteEvent
local WarpToSectorEvent = Remotes:WaitForChild("WarpToSector") :: RemoteEvent
local UnlockSpaceStationEvent = Remotes:WaitForChild("UnlockSpaceStation") :: RemoteEvent
local HatchCompanionPodEvent = Remotes:WaitForChild("HatchCompanionPod") :: RemoteEvent
local CompanionActionEvent = Remotes:WaitForChild("CompanionAction") :: RemoteEvent
local BuyDroneSlotEvent = Remotes:WaitForChild("BuyDroneSlot") :: RemoteEvent
local SetDroneTargetEvent = Remotes:WaitForChild("SetDroneTarget") :: RemoteEvent
local DroneBeamFXEvent = Remotes:WaitForChild("DroneBeamFX") :: RemoteEvent
local EvolveDronePathEvent = Remotes:WaitForChild("EvolveDronePath") :: RemoteEvent
local DetonateStickyBombsEvent = Remotes:WaitForChild("DetonateStickyBombs") :: RemoteEvent
local StickyBombFXEvent = Remotes:WaitForChild("StickyBombFX") :: RemoteEvent
local BuyBoosterEvent = Remotes:WaitForChild("BuyBooster") :: RemoteEvent
local ClaimPlaytimeGiftEvent = Remotes:WaitForChild("ClaimPlaytimeGift") :: RemoteEvent
local RedeemPromoCodeEvent = Remotes:WaitForChild("RedeemPromoCode") :: RemoteEvent
local BuyShardUpgradeEvent = Remotes:WaitForChild("BuyShardUpgrade") :: RemoteEvent
local AscendPlanetEvent = Remotes:WaitForChild("AscendPlanet") :: RemoteEvent
local FlightSyncEvent = Remotes:WaitForChild("FlightSync") :: RemoteEvent
local RequestInitialStateEvent = Remotes:WaitForChild("RequestInitialState") :: RemoteEvent
local StateSyncEvent = Remotes:WaitForChild("StateSync") :: RemoteEvent
local NotificationEvent = Remotes:WaitForChild("Notification") :: RemoteEvent

-- Shared HUD, Remotes & Projectiles container (keeps top-level Luau locals minimal!)
local diepHUD: { [string]: any } = {
	EnterSpaceArena = Remotes:WaitForChild("EnterSpaceArena") :: RemoteEvent,
	ReturnToHub = Remotes:WaitForChild("ReturnToHub") :: RemoteEvent,
	LeaderboardSync = Remotes:WaitForChild("LeaderboardSync") :: RemoteEvent,
	SpinWheel = Remotes:WaitForChild("SpinWheel") :: RemoteEvent,
	SpinResult = Remotes:WaitForChild("SpinResult") :: RemoteEvent,
	ClaimGroupReward = Remotes:WaitForChild("ClaimGroupReward") :: RemoteEvent,
	SelectPlanetSkin = Remotes:WaitForChild("SelectPlanetSkin") :: RemoteEvent,
	TutorialAction = Remotes:WaitForChild("TutorialAction") :: RemoteEvent,
	ClaimContract = Remotes:WaitForChild("ClaimContract") :: RemoteEvent,
	BuyMastery = Remotes:WaitForChild("BuyMastery") :: RemoteEvent,
	BossEventSync = Remotes:WaitForChild("BossEventSync") :: RemoteEvent,
	SoundCue = Remotes:WaitForChild("SoundCue") :: RemoteEvent,
	ClaimDailyReward = Remotes:WaitForChild("ClaimDailyReward") :: RemoteEvent,
	StorePurchase = Remotes:WaitForChild("StorePurchase") :: RemoteEvent,
	KillFeed = Remotes:WaitForChild("KillFeed") :: RemoteEvent,
	BossTelegraphFX = Remotes:WaitForChild("BossTelegraphFX") :: RemoteEvent,
	DamageTickFX = Remotes:WaitForChild("DamageTickFX") :: RemoteEvent,
	ActivateOverdrive = Remotes:WaitForChild("ActivateOverdrive") :: RemoteEvent,
	ApplyBuildPreset = Remotes:WaitForChild("ApplyBuildPreset") :: RemoteEvent,
	ServerBoostSync = Remotes:WaitForChild("ServerBoostSync") :: RemoteEvent,
	SquadAction = Remotes:WaitForChild("SquadAction") :: RemoteEvent,
	SocialSync = Remotes:WaitForChild("SocialSync") :: RemoteEvent,
	SocialState = nil :: any,
	KillFovKick = 0,
	Threats = {} :: { { WorldPos: Vector3, ExpiresAt: number } },
	RecoilVel = Vector3.zero,
	ServerBoostEndsAt = 0,
	ServerBoostActivator = "",
	WasInSpaceArena = false,
	WasBoosting = false,
	LastBoostSfx = 0,
	SentBoostTutorial = false,
	AutoFireEnabled = false,
	LastAutoOpenPts = 0,
	ShakeIntensity = 0,
	BossState = nil,
	KingInfo = nil,
	ActiveProjectiles = {},
}

-- ============================================================================
-- 1. USER SETTINGS & CURATED ZERO-POLLUTION AUDIO ENGINE
-- ============================================================================
local userSettings = {
	SfxVolume = 0.75, -- 0.0..1.0
	MusicVolume = 0.55, -- Ambient cosmic space pad
	ThrusterHum = 0.5, -- 0.0 (Off), 0.5 (Subtle)
	ScreenShake = true,
	StarDensity = 90,
	ShowCollectibleIcons = true,
	BaseFOV = 70,
}

local sfxFolder = SoundService:FindFirstChild("PlanetGameSFX")
if sfxFolder then
	sfxFolder:Destroy()
end
sfxFolder = Instance.new("Folder")
sfxFolder.Name = "PlanetGameSFX"
sfxFolder.Parent = SoundService

local function createSound(name: string, soundId: string, baseVolume: number, speed: number, looped: boolean?): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = soundId
	s.Volume = baseVolume
	s.PlaybackSpeed = speed
	s.Looped = looped or false
	s.Parent = sfxFolder
	return s
end

-- Named marker handles (mapped cleanly to curated AssetManifest cues inside playSFX)
local sfxClick = createSound("UIClick", AssetManifest.Audio.UIClick.Id, 0.18, 1.0)
local sfxHover = createSound("UIHover", AssetManifest.Audio.UIClick.Id, 0.0, 1.35)
local sfxUpgrade = createSound("Purchase", AssetManifest.Audio.Purchase.Id, 0.24, 1.0)
local sfxEvolve = createSound("ClassEvolve", AssetManifest.Audio.ClassEvolve.Id, 0.34, 1.12)
local sfxLaunch = createSound("PortalLaunch", AssetManifest.Audio.PortalLaunch.Id, 0.28, 0.92)
local sfxThrusterLoop = createSound("ThrusterLoop", AssetManifest.Audio.ThrusterLoop.Id, 0.0, 0.45, true)
local sfxAmbientLoop = createSound("SpaceAmbient", AssetManifest.Audio.SpaceAmbient.Id, 0.04, 1.0, true)
pcall(function()
	sfxThrusterLoop:Play()
	sfxAmbientLoop:Play()
end)

do
	local lastPlayed: { [string]: number } = {}
	local soundPool: { [string]: Sound } = {}
	local activeVoices = 0

	function diepHUD.AddScreenShake(amount: number)
		if userSettings.ScreenShake then
			diepHUD.ShakeIntensity = math.min(2.4, (diepHUD.ShakeIntensity or 0) + amount)
		end
	end

	function diepHUD.PlayAudio(eventKey: string, pitchOverride: number?, volScale: number?)
		local spec = AssetManifest.Audio[eventKey]
		if not spec then
			return
		end
		if (spec.Category or "SFX") == "Music" then
			return
		end
		if userSettings.SfxVolume <= 0.01 then
			return
		end

		local now = os.clock()
		local cd = spec.Cooldown or 0.05
		if lastPlayed[eventKey] and (now - lastPlayed[eventKey]) < cd then
			return
		end
		if activeVoices >= 6 then
			return
		end
		lastPlayed[eventKey] = now

		local snd = soundPool[eventKey]
		if not snd then
			snd = createSound("Cue_" .. eventKey, spec.Id, spec.Volume, spec.Pitch, false)
			soundPool[eventKey] = snd
		end

		activeVoices += 1
		task.delay(0.45, function()
			activeVoices = math.max(0, activeVoices - 1)
		end)

		pcall(function()
			local v = spec.Volume * (volScale or 1.0) * userSettings.SfxVolume
			snd.Volume = math.clamp(v, 0, 0.55)
			local jitter = (eventKey == "LaserRapid" or eventKey == "LaserStandard" or eventKey == "HitMarker")
				and ((math.random() - 0.5) * 0.08)
				or 0
			snd.PlaybackSpeed = math.clamp((pitchOverride or spec.Pitch) + jitter, 0.4, 2.2)
			snd:Play()
		end)
	end

	function diepHUD.PlayKenneySFX(filename: string, baseVol: number?, pitch: number?)
		local lower = string.lower(filename or "")
		if string.find(lower, "computernoise", 1, true) then
			return -- Permanently muted!
		end
		local mapped = "UIClick"
		if string.find(lower, "lasersmall", 1, true) then
			mapped = (pitch and pitch > 1.15) and "LaserRapid" or "LaserStandard"
		elseif string.find(lower, "laserlarge", 1, true) then
			mapped = (pitch and pitch > 1.15) and "LaserSniper" or "LaserHeavy"
		elseif string.find(lower, "explosion", 1, true) then
			mapped = (baseVol and baseVol >= 0.4) and "ExplosionBig" or "ExplosionSmall"
		elseif string.find(lower, "thruster", 1, true) then
			mapped = "BoostWhoosh"
		elseif string.find(lower, "door", 1, true) then
			mapped = "PortalLaunch"
		elseif string.find(lower, "forcefield", 1, true) then
			mapped = "Purchase"
		end
		diepHUD.PlayAudio(mapped, pitch, baseVol and (baseVol / 0.35) or 1.0)
	end
end

local function playSFX(snd: Sound, baseVol: number, _pitchJitter: number?)
	if snd == sfxHover or userSettings.SfxVolume <= 0.01 then
		return
	end
	if snd and snd.Name and AssetManifest.Audio[snd.Name] then
		diepHUD.PlayAudio(snd.Name, nil, baseVol and (baseVol / 0.30) or 1.0)
	end
end

diepHUD.SoundCue.OnClientEvent:Connect(function(cueName: string, pitch: number?)
	if type(cueName) ~= "string" then
		return
	end
	diepHUD.PlayAudio(cueName, pitch, 1.0)
	if cueName == "ClassEvolve" then
		diepHUD.AddScreenShake(1.1)
	elseif cueName == "LevelUp" then
		diepHUD.AddScreenShake(0.65)
	elseif cueName == "KillConfirmed" then
		diepHUD.AddScreenShake(0.95)
		diepHUD.KillFovKick = 4.2
		if diepHUD.PulseKillReticle then
			diepHUD.PulseKillReticle()
		end
	elseif cueName == "BossWarning" then
		diepHUD.AddScreenShake(0.8)
	end
end)

-- ============================================================================
-- 2. LOCAL STATE MIRROR
-- ============================================================================
local HUB_SPAWN_POS = Vector3.new(0, 60006, 52)

local currentState: any = {
	HasCompletedSetup = true,
	InSpaceArena = false,
	HP = 120,
	MaxHP = 120,
	Kills = 0,
	Killstreak = 0,
	TotalScore = 0,
	ShieldActive = false,
	IsCloaked = false,
	Resources = { Minerals = 0, Biomass = 0, Energy = 0, Tech = 0 },
	Gems = 0,
	CosmicShards = 0,
	Level = 1,
	XP = 0,
	XPToNextLevel = 35,
	UpgradePoints = 0,
	Population = 1.0,
	PlanetValueScore = 100,
	RankIndex = 1,
	Ascensions = 0,
	MissionIndex = 1,
	OrbsHarvested = 0,
	DronesHatched = 1,
	DroneLevels = 0,
	DroneSlotLevel = 0,
	DronePathClassId = "BasicDrone",
	StickyBombCount = 0,
	PlaytimeSeconds = 0,
	ClaimedPlaytimeGifts = {},
	RedeemedCodes = {},
	UnlockedStations = { Hub = true },
	ActiveBoosters = { YieldBoost = 0, GemBoost = 0, SpeedBoost = 0 },
	ShardUpgrades = { PermValue = 0, PermGems = 0, ExtraDroneSlots = 0, PermSpeed = 0 },
	Companions = {
		{
			Uid = "Drone_PathMain",
			Id = "BasicDrone",
			Level = 1,
			IsGolden = false,
			Equipped = true,
		},
	},
	MaxEquippedDrones = 5,
	Look = table.clone(PlanetConfig.DefaultPlanetLook),
	SpeciesId = "Terranauts",
	UnlockedEvolutions = { Awakening = true },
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
		DrillSpeed = 1.0,
		MaxHP = 120,
		HealthRegenRate = 4,
		BodyDamage = 18,
		BulletSpeedMult = 1.0,
		PenetrationMult = 1.0,
		DroneDPS = 7,
		EquippedDroneCount = 0,
		GlobalYieldMult = 1.0,
		GemMultiplier = 1.0,
		CompanionMult = 1.0,
		InHubSanctuary = true,
		ActiveDistrictName = "",
		CurrentSectorName = "Hub Observation Deck",
		CurrentZoneTier = 1,
		CurrentZoneReqDrill = 1,
	},
	PlanetPosition = HUB_SPAWN_POS,
}

local localPlanetPos = HUB_SPAWN_POS
local localVelocity = Vector3.zero
local spinAngle = 0
local currentBankRoll = 0
local currentBankPitch = 0
local syncTimer = 0

local function getRotationSpeedValue(): number
	local rotId = currentState.Look.RotationSpeedId or "Normal"
	for _, r in ipairs(PlanetConfig.RotationSpeeds) do
		if r.Id == rotId then
			return r.Speed
		end
	end
	return 0.42
end

local function getLocalPlanetScaleFactor(): number
	local evoSpec = PlanetConfig.GetPlanetEvolutionTier(currentState.Level or 1)
	local sum = 0
	if type(currentState.PlanetUpgrades) == "table" then
		for _, lvl in pairs(currentState.PlanetUpgrades) do
			sum += (lvl or 0)
		end
	end
	local rankDef = PlanetConfig.PlanetaryRanks[currentState.RankIndex or 1] or PlanetConfig.PlanetaryRanks[1]
	local rankBonus = rankDef.SizeBonus or 0
	return evoSpec.ScaleMult * (1.0 + math.min(sum * 0.015 + rankBonus * 0.35, 0.75))
end

-- ============================================================================
-- 3. CLIENT-RENDERED ACTIVE PLANET & INFINITE 3D SCATTERED STARFIELD
-- ============================================================================
local activeClientPlanetFolder = Workspace:FindFirstChild("ClientActivePlanet")
if activeClientPlanetFolder then
	activeClientPlanetFolder:Destroy()
end
activeClientPlanetFolder = Instance.new("Folder")
activeClientPlanetFolder.Name = "ClientActivePlanet"
activeClientPlanetFolder.Parent = Workspace

local clientStarsFolder = Workspace:FindFirstChild("ClientInfiniteStarfield")
if clientStarsFolder then
	clientStarsFolder:Destroy()
end
clientStarsFolder = Instance.new("Folder")
clientStarsFolder.Name = "ClientInfiniteStarfield"
clientStarsFolder.Parent = Workspace

-- Build 240 local 3D stars that wrap infinitely around the camera as you fly anywhere in space!
local starPool: { { Part: Part, Offset: Vector3 } } = {}
do
	local rng = Random.new(90210)
	local sCols = {
		Color3.fromRGB(255, 252, 245),
		Color3.fromRGB(205, 230, 255),
		Color3.fromRGB(255, 232, 175),
		Color3.fromRGB(255, 195, 140),
		Color3.fromRGB(185, 220, 255),
	}
	for i = 1, 240 do
		local off = Vector3.new(
			rng:NextNumber(-900, 900),
			rng:NextNumber(-550, 550),
			rng:NextNumber(-900, 900)
		)
		local isBright = (i % 9 == 0)
		local sz = isBright and rng:NextNumber(2.8, 4.8) or rng:NextNumber(1.1, 2.2)
		local col = sCols[rng:NextInteger(1, #sCols)]

		local p = Instance.new("Part")
		p.Name = "InfStar_" .. i
		p.Shape = Enum.PartType.Ball
		p.Anchored = true
		p.CanCollide = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = col
		p.Size = Vector3.new(sz, sz, sz)
		p.CFrame = CFrame.new(off)
		p.Parent = clientStarsFolder

		if isBright then
			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.new(sz * 3.0, 0, sz * 3.0, 0)
			bb.AlwaysOnTop = false
			bb.LightInfluence = 0
			bb.MaxDistance = 3000
			bb.Adornee = p
			bb.Parent = p

			local img = Instance.new("ImageLabel")
			img.Size = UDim2.fromScale(1, 1)
			img.BackgroundTransparency = 1
			img.Image = "rbxasset://textures/particles/sparkles_main.dds"
			img.ImageColor3 = col
			img.ImageTransparency = 0.18
			img.Parent = bb
		end

		table.insert(starPool, { Part = p, Offset = off })
	end
end

local lastStarUpdatePos = Vector3.new(999999, 999999, 999999)
local lastStarDensity = -1

local function updateInfiniteStarfield(centerPos: Vector3)
	if (centerPos - lastStarUpdatePos).Magnitude < 14 and userSettings.StarDensity == lastStarDensity then
		return
	end
	lastStarUpdatePos = centerPos
	lastStarDensity = userSettings.StarDensity

	local boxX, boxY, boxZ = 1800, 1100, 1800
	local halfX, halfY, halfZ = boxX * 0.5, boxY * 0.5, boxZ * 0.5
	for idx, item in ipairs(starPool) do
		if idx <= userSettings.StarDensity then
			local dx = (item.Offset.X - centerPos.X) % boxX
			local dy = (item.Offset.Y - centerPos.Y) % boxY
			local dz = (item.Offset.Z - centerPos.Z) % boxZ
			local wx = centerPos.X + dx - halfX
			local wy = centerPos.Y + dy - halfY
			local wz = centerPos.Z + dz - halfZ
			local worldPos = Vector3.new(wx, wy, wz)
			if (worldPos - centerPos).Magnitude < 85 then
				worldPos = worldPos + Vector3.new(0, 140, 0)
			end
			item.Part.CFrame = CFrame.new(worldPos)
			item.Part.Transparency = 0
		else
			item.Part.Transparency = 1
		end
	end
end

local localActivePlanetModel: Model? = nil
local lastBuiltPlanetSignature = ""
local lastBuilt2DMenuSignature = ""

local function computePlanetSignature(): string
	local l = currentState.Look or {}
	local wc = l.WaterColor or { 0, 0, 0 }
	local lc = l.LandColor or { 0, 0, 0 }
	local tc = l.TreeColor or { 0, 0, 0 }
	local rc = l.RockColor or { 0, 0, 0 }
	local ac = l.AtmosphereColor or { 0, 0, 0 }
	local cc = l.CloudColor or { 0, 0, 0 }
	local rgc = l.RingColor or { 0, 0, 0 }
	return string.format(
		"%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%d|%.3f|%d_%d_%d|%d_%d_%d|%d_%d_%d|%d_%d_%d|%d_%d_%d|%d_%d_%d|%d_%d_%d",
		tostring(l.PlanetName),
		tostring(l.Biome),
		tostring(l.CoreShape),
		tostring(l.LandCoverage),
		tostring(l.SurfaceFeature),
		tostring(l.RingStyle),
		tostring(l.MoonStyle),
		tostring(l.Atmosphere),
		tostring(l.WaterMaterial),
		tostring(l.LandMaterial),
		tostring(l.RockMaterial),
		tostring(currentState.SpeciesId),
		tostring(currentState.ActiveEvolutionId),
		PlanetConfig.GetPlanetEvolutionTier(currentState.Level or 1).Tier,
		getLocalPlanetScaleFactor(),
		wc[1] or 0, wc[2] or 0, wc[3] or 0,
		lc[1] or 0, lc[2] or 0, lc[3] or 0,
		tc[1] or 0, tc[2] or 0, tc[3] or 0,
		rc[1] or 0, rc[2] or 0, rc[3] or 0,
		ac[1] or 0, ac[2] or 0, ac[3] or 0,
		cc[1] or 0, cc[2] or 0, cc[3] or 0,
		rgc[1] or 0, rgc[2] or 0, rgc[3] or 0
	)
end

local hiddenServerModels: { [Instance]: boolean } = {}
local function hideServerDuplicateOfMyPlanet(forceScan: boolean?)
	local folder = Workspace:FindFirstChild("PlayerPlanets")
	if not folder then
		return
	end
	for _, model in ipairs(folder:GetChildren()) do
		if model:IsA("Model") and model:GetAttribute("OwnerUserId") == localPlayer.UserId then
			if forceScan or not hiddenServerModels[model] then
				hiddenServerModels[model] = true
				for _, desc in ipairs(model:GetDescendants()) do
					if desc:IsA("BasePart") then
						desc.LocalTransparencyModifier = 1
					elseif desc:IsA("BillboardGui") or desc:IsA("ParticleEmitter") or desc:IsA("Trail") or desc:IsA("Highlight") then
						(desc :: any).Enabled = false
					end
				end
			end
		end
	end
end

-- ============================================================================
-- 4. GUI HELPERS & 2D/3D VIEWPORT FACTORIES
-- ============================================================================
local playerGui = localPlayer:WaitForChild("PlayerGui")
local oldGui = playerGui:FindFirstChild("CosmicPlanetUI")
if oldGui then
	oldGui:Destroy()
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "CosmicPlanetUI"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

local function addCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addBorderStroke(parent: Instance, color: Color3, thickness: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 2.8
	s.Transparency = (color.R < 0.18 and color.G < 0.18 and color.B < 0.18) and 0 or 0.12
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function addTextStroke(parent: Instance, thickness: number?, color: Color3?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or Color3.fromRGB(12, 16, 22)
	s.Thickness = math.min(thickness or 1.6, 2.6)
	s.Transparency = 0.08
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = parent
	return s
end

local function addGradient(parent: Instance, topColor: Color3, bottomColor: Color3, rot: number?)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(topColor, bottomColor)
	g.Rotation = rot or 90
	g.Parent = parent
end

-- Grow a Planet Dark Glassmorphic Sci-Fi Design System (deep translucent navy + crisp slate borders + warm gold/cyan/emerald accents)
local UITheme = {
	Outline = Color3.fromRGB(42, 59, 85),
	SlateTop = Color3.fromRGB(16, 25, 42),
	SlateBot = Color3.fromRGB(10, 16, 28),
	InsetBg = Color3.fromRGB(18, 28, 46),
	BlueTop = Color3.fromRGB(19, 30, 50),
	BlueBot = Color3.fromRGB(13, 21, 36),
	Palettes = {
		Gold = {
			Top = Color3.fromRGB(238, 200, 88),
			Bot = Color3.fromRGB(205, 158, 52),
			Lip = Color3.fromRGB(162, 120, 32),
			Ink = Color3.fromRGB(22, 18, 10),
		},
		Teal = {
			Top = Color3.fromRGB(36, 178, 198),
			Bot = Color3.fromRGB(22, 132, 156),
			Lip = Color3.fromRGB(16, 98, 118),
			Ink = Color3.fromRGB(240, 250, 255),
		},
		Pink = {
			Top = Color3.fromRGB(168, 86, 215),
			Bot = Color3.fromRGB(122, 52, 168),
			Lip = Color3.fromRGB(92, 36, 132),
			Ink = Color3.fromRGB(250, 245, 255),
		},
		Ice = {
			Top = Color3.fromRGB(30, 48, 76),
			Bot = Color3.fromRGB(20, 34, 56),
			Lip = Color3.fromRGB(42, 68, 104),
			Ink = Color3.fromRGB(215, 236, 255),
		},
		Red = {
			Top = Color3.fromRGB(214, 72, 82),
			Bot = Color3.fromRGB(168, 44, 56),
			Lip = Color3.fromRGB(122, 28, 38),
			Ink = Color3.fromRGB(255, 245, 246),
		},
		Slate = {
			Top = Color3.fromRGB(22, 34, 54),
			Bot = Color3.fromRGB(14, 22, 38),
			Lip = Color3.fromRGB(42, 59, 85),
			Ink = Color3.fromRGB(232, 242, 255),
		},
	},
}

function UITheme.StyleSlatePanel(frame: GuiObject, radius: number?)
	local rad = radius or 14
	frame.BackgroundColor3 = Color3.fromRGB(13, 21, 36)
	frame.BackgroundTransparency = 0.14
	addCorner(frame, rad)
	local bStroke = addBorderStroke(frame, UITheme.Outline, 1.35)
	bStroke.Transparency = 0.16
	addGradient(frame, UITheme.SlateTop, UITheme.SlateBot, 90)

	if not frame:FindFirstChild("ForgeInnerRim") then
		local rim = Instance.new("Frame")
		rim.Name = "ForgeInnerRim"
		rim.Size = UDim2.new(1, -2, 1, -2)
		rim.Position = UDim2.new(0, 1, 0, 1)
		rim.BackgroundTransparency = 1
		rim.ZIndex = math.max(1, frame.ZIndex)
		rim.Parent = frame
		addCorner(rim, math.max(4, rad - 1))
		local rimStroke = Instance.new("UIStroke")
		rimStroke.Color = Color3.fromRGB(135, 195, 255)
		rimStroke.Thickness = 1.0
		rimStroke.Transparency = 0.84
		rimStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		rimStroke.Parent = rim

		local topSpec = Instance.new("Frame")
		topSpec.Name = "ForgeTopSpecular"
		topSpec.Size = UDim2.new(1, -28, 0, 1)
		topSpec.Position = UDim2.new(0, 14, 0, 1)
		topSpec.BackgroundColor3 = Color3.fromRGB(186, 228, 255)
		topSpec.BackgroundTransparency = 0.78
		topSpec.BorderSizePixel = 0
		topSpec.ZIndex = math.max(1, frame.ZIndex)
		topSpec.Parent = frame
		addCorner(topSpec, 1)
	end
end

function UITheme.StyleBevelButton(btn: TextButton, paletteKey: string, radius: number?): UIStroke
	local p = (UITheme.Palettes :: any)[paletteKey] or UITheme.Palettes.Slate
	btn.BackgroundColor3 = p.Top
	btn.BackgroundTransparency = (paletteKey == "Slate" or paletteKey == "Ice") and 0.14 or 0.04
	btn.BorderSizePixel = 0
	btn.TextColor3 = p.Ink

	local corner = btn:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = UDim.new(0, radius or 10)
	else
		addCorner(btn, radius or 10)
	end

	local stroke = btn:FindFirstChildOfClass("UIStroke") :: UIStroke?
	if not stroke then
		stroke = addBorderStroke(btn, (paletteKey == "Gold") and Color3.fromRGB(255, 225, 130) or UITheme.Outline, 1.3)
	else
		stroke.Color = (paletteKey == "Gold") and Color3.fromRGB(255, 225, 130) or UITheme.Outline
		stroke.Thickness = 1.3
		stroke.Transparency = 0.18
	end

	if not btn:FindFirstChildOfClass("UIGradient") then
		addGradient(btn, Color3.fromRGB(255, 255, 255), Color3.fromRGB(228, 234, 244), 90)
	end

	local topGloss = btn:FindFirstChild("TopGloss") :: Frame?
	if topGloss then
		topGloss.BackgroundTransparency = 0.90
	else
		topGloss = Instance.new("Frame")
		topGloss.Name = "TopGloss"
		topGloss.Size = UDim2.new(1, -12, 0.28, 0)
		topGloss.Position = UDim2.new(0, 6, 0, 2)
		topGloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		topGloss.BackgroundTransparency = 0.90
		topGloss.BorderSizePixel = 0
		topGloss.ZIndex = btn.ZIndex + 1
		topGloss.Parent = btn
		addCorner(topGloss, math.max(3, (radius or 10) - 3))
	end

	local bottomLip = btn:FindFirstChild("BottomLip") :: Frame?
	if bottomLip then
		bottomLip.BackgroundTransparency = 1
	end

	return stroke :: UIStroke
end

function UITheme.BuildBlueHeaderBar(parent: GuiObject, titleText: string, height: number?, onClose: (() -> ())?): (Frame, TextLabel)
	local h = height or 42
	local hdr = Instance.new("Frame")
	hdr.Name = "BlueSteelHeader"
	hdr.Size = UDim2.new(1, 0, 0, h)
	hdr.Position = UDim2.new(0, 0, 0, 0)
	hdr.BackgroundColor3 = Color3.fromRGB(16, 26, 44)
	hdr.BackgroundTransparency = 0.08
	hdr.ZIndex = parent.ZIndex + 2
	hdr.Parent = parent
	addCorner(hdr, 12)
	local hStroke = addBorderStroke(hdr, UITheme.Outline, 1.2)
	hStroke.Transparency = 0.25
	addGradient(hdr, UITheme.BlueTop, UITheme.BlueBot, 90)

	local divider = Instance.new("Frame")
	divider.Size = UDim2.new(1, -16, 0, 1)
	divider.Position = UDim2.new(0, 8, 1, -1)
	divider.BackgroundColor3 = Color3.fromRGB(68, 98, 138)
	divider.BackgroundTransparency = 0.45
	divider.BorderSizePixel = 0
	divider.ZIndex = hdr.ZIndex + 1
	divider.Parent = hdr

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, onClose and -58 or -28, 1, -2)
	titleLbl.Position = UDim2.new(0, 16, 0, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = titleText
	titleLbl.TextColor3 = Color3.fromRGB(238, 245, 255)
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = (h >= 42) and 16 or 13
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextYAlignment = Enum.TextYAlignment.Center
	titleLbl.ZIndex = hdr.ZIndex + 2
	titleLbl.Parent = hdr

	if onClose then
		local xBtn = Instance.new("TextButton")
		xBtn.Size = UDim2.new(0, h - 14, 0, h - 14)
		xBtn.Position = UDim2.new(1, -(h - 8), 0.5, -(h - 14) * 0.5)
		xBtn.BackgroundColor3 = Color3.fromRGB(22, 34, 54)
		xBtn.Text = "✕"
		xBtn.TextColor3 = Color3.fromRGB(185, 210, 242)
		xBtn.Font = Enum.Font.GothamBold
		xBtn.TextSize = (h >= 42) and 15 or 13
		xBtn.ZIndex = hdr.ZIndex + 3
		xBtn.Parent = hdr
		addCorner(xBtn, 8)
		addBorderStroke(xBtn, UITheme.Outline, 1.2)
		xBtn.MouseButton1Click:Connect(onClose)
	end

	return hdr, titleLbl
end

local function attachBounceAndSFX(btn: GuiButton)
	local origSize = btn.Size
	btn.MouseEnter:Connect(function()
		playSFX(sfxHover, 0.10, 0.08)
		TweenService:Create(btn, TweenInfo.new(0.11, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.new(origSize.X.Scale, origSize.X.Offset + 4, origSize.Y.Scale, origSize.Y.Offset + 3),
		}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = origSize,
		}):Play()
	end)
end

local function create3DViewportThumbnail(parent: Instance, size: UDim2, pos: UDim2, model: Model, camOffset: Vector3): ViewportFrame
	local vf = Instance.new("ViewportFrame")
	vf.Size = size
	vf.Position = pos
	vf.BackgroundColor3 = Color3.fromRGB(14, 18, 30)
	vf.Ambient = Color3.fromRGB(175, 182, 198)
	vf.LightColor = Color3.fromRGB(240, 244, 255)
	vf.LightDirection = Vector3.new(-1, -1, -1)
	vf.Parent = parent
	addCorner(vf, 10)
	addBorderStroke(vf, Color3.fromRGB(75, 135, 195), 1.5)

	local worldModel = Instance.new("WorldModel")
	worldModel.Parent = vf

	model:PivotTo(CFrame.Angles(math.rad(14), math.rad(32), 0))
	model.Parent = worldModel

	local vpCam = Instance.new("Camera")
	vpCam.CFrame = CFrame.lookAt(camOffset, Vector3.zero)
	vpCam.Parent = vf
	vf.CurrentCamera = vpCam

	return vf
end

local function formatCost(cost: { [string]: number? }): string
	local parts = {}
	if cost.Gems and cost.Gems > 0 then
		table.insert(parts, string.format("%s💎", PlanetConfig.FormatNumber(cost.Gems)))
	end
	if cost.Minerals and cost.Minerals > 0 then
		table.insert(parts, string.format("%s⛏", PlanetConfig.FormatNumber(cost.Minerals)))
	end
	if cost.Biomass and cost.Biomass > 0 then
		table.insert(parts, string.format("%s🌿", PlanetConfig.FormatNumber(cost.Biomass)))
	end
	if cost.Energy and cost.Energy > 0 then
		table.insert(parts, string.format("%s⚡", PlanetConfig.FormatNumber(cost.Energy)))
	end
	if cost.Tech and cost.Tech > 0 then
		table.insert(parts, string.format("%s🔬", PlanetConfig.FormatNumber(cost.Tech)))
	end
	if #parts == 0 then
		return "FREE"
	end
	return table.concat(parts, "  ")
end

-- Forward declaration for `refreshUI`
local refreshUI: () -> ()

local function is2DMenuActive(): boolean
	return false
end

local function refreshShowroomAndActivePlanetModels()
	hideServerDuplicateOfMyPlanet(true)
	local sig = computePlanetSignature()

	if currentState.HasCompletedSetup and currentState.InSpaceArena then
		if not localActivePlanetModel or not localActivePlanetModel.Parent or sig ~= lastBuiltPlanetSignature then
			lastBuiltPlanetSignature = sig
			if localActivePlanetModel then
				localActivePlanetModel:Destroy()
			end
			local evoTier = PlanetConfig.GetPlanetEvolutionTier(currentState.Level or 1).Tier
			local newActive = PlanetGenerator.BuildPlanetModel(
				localPlayer.DisplayName,
				currentState.Look,
				nil,
				nil,
				getLocalPlanetScaleFactor(),
				true,
				evoTier
			)
			newActive:PivotTo(CFrame.new(localPlanetPos) * CFrame.Angles(0, spinAngle, math.rad(8)))
			newActive.Parent = activeClientPlanetFolder
			localActivePlanetModel = newActive
		end
	elseif localActivePlanetModel then
		localActivePlanetModel:Destroy()
		localActivePlanetModel = nil
		lastBuiltPlanetSignature = ""
	end
end

-- ============================================================================
-- 6. IN-GAME SIMULATOR HUD (REFERENCE CARTOON-ARCADE SLATE + GLOSSY VECTOR UI)
-- ============================================================================
local inGameHUD = Instance.new("Frame")
inGameHUD.Name = "SimulatorInGameHUD"
inGameHUD.Size = UDim2.new(1, 0, 1, 0)
inGameHUD.BackgroundTransparency = 1
inGameHUD.Visible = true
inGameHUD.Parent = screenGui

-- All 10 @classicdivines BONUS Vector Icons (`rbxasset://cosmic_ui/`)
local CUSTOM_UI_ICONS = {
	-- Classic mapped slots + full vector set (Color, Dark ink, White ink)
	Basket = "rbxassetid://131324389791523",
	BasketDark = "rbxassetid://72220276216013",
	BasketWhite = "rbxassetid://87777975330946",
	Box = "rbxassetid://104648694185643",
	BoxDark = "rbxassetid://94214883957799",
	BoxWhite = "rbxassetid://104812411677864",
	Coin = "rbxassetid://89534782765956",
	CoinDark = "rbxassetid://136520274477755",
	CoinWhite = "rbxassetid://116568889128575",
	Dice = "rbxassetid://129854680042923",
	DiceDark = "rbxassetid://74930907224693",
	DiceWhite = "rbxassetid://83993120126243",
	Gear = "rbxassetid://124318382563948",
	GearDark = "rbxassetid://117809914002196",
	GearWhite = "rbxassetid://73291933476674",
	Gem = "rbxassetid://86479618109698",
	GemDark = "rbxassetid://132272730345365",
	GemWhite = "rbxassetid://108527221378194",
	Hoverboard = "rbxassetid://92641366286383",
	HoverboardDark = "rbxassetid://95337904564679",
	HoverboardWhite = "rbxassetid://75505221690206",
	Key = "rbxassetid://95021268316462",
	KeyDark = "rbxassetid://103635840098127",
	KeyWhite = "rbxassetid://110972765229904",
	Paw = "rbxassetid://81482281206367",
	PawDark = "rbxassetid://79273938299881",
	PawWhite = "rbxassetid://103964904268541",
	Rebirth = "rbxassetid://96243496795809",
	RebirthDark = "rbxassetid://76650577585273",
	RebirthWhite = "rbxassetid://88496701307749",
	Drones = "rbxassetid://104648694185643",
	Shop = "rbxassetid://131324389791523",
	Quests = "rbxassetid://129854680042923",
	Stations = "rbxassetid://92641366286383",
	Evolve = "rbxassetid://81482281206367",
	Customize = "rbxassetid://124318382563948",
}

-- Forward declaration for modal tab opener used by top-left [+] buttons
local toggleTab: (tabKey: string, titleText: string) -> ()

-- A. TOP-CENTER SLANTED STATUS BANNER + ORANGE-RED SUB-BANNER (Hover/Click expands Telemetry & Quests)
local topInfoPinned = false
local topBarHovered = false
local topDrawerHovered = false

local topCompactBtn = Instance.new("TextButton")
topCompactBtn.Name = "TopStatusBanner"
topCompactBtn.Size = UDim2.new(0, 316, 0, 44)
topCompactBtn.AnchorPoint = Vector2.new(0.5, 0)
topCompactBtn.Position = UDim2.new(0.5, 0, 0, 10)
topCompactBtn.BackgroundColor3 = Color3.fromRGB(20, 27, 45)
topCompactBtn.AutoButtonColor = false
topCompactBtn.Text = ""
topCompactBtn.Visible = false
topCompactBtn.Parent = nil
addCorner(topCompactBtn, 10)
local topCompactStroke = addBorderStroke(topCompactBtn, Color3.fromRGB(8, 12, 22), 3.0)

-- Decorative racing stripes on the right of the top banner (matching reference screenshot)
do
	local stripe1 = Instance.new("Frame")
	stripe1.Size = UDim2.new(0, 14, 1, 0)
	stripe1.Position = UDim2.new(1, -54, 0, 0)
	stripe1.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	stripe1.BackgroundTransparency = 0.78
	stripe1.BorderSizePixel = 0
	stripe1.Parent = topCompactBtn

	local stripe2 = Instance.new("Frame")
	stripe2.Size = UDim2.new(0, 8, 1, 0)
	stripe2.Position = UDim2.new(1, -34, 0, 0)
	stripe2.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	stripe2.BackgroundTransparency = 0.84
	stripe2.BorderSizePixel = 0
	stripe2.Parent = topCompactBtn

	local topBannerIcon = Instance.new("TextLabel")
	topBannerIcon.Size = UDim2.new(0, 32, 0, 32)
	topBannerIcon.Position = UDim2.new(0, 10, 0.5, -16)
	topBannerIcon.BackgroundTransparency = 1
	topBannerIcon.Text = "🪐"
	topBannerIcon.TextSize = 20
	topBannerIcon.Font = Enum.Font.GothamBlack
	topBannerIcon.Parent = topCompactBtn
end

local topCompactSummaryLbl = Instance.new("TextLabel")
topCompactSummaryLbl.Size = UDim2.new(1, -84, 0, 22)
topCompactSummaryLbl.Position = UDim2.new(0, 42, 0, 3)
topCompactSummaryLbl.BackgroundTransparency = 1
topCompactSummaryLbl.Text = "NOW: Sanctuary Orbit"
topCompactSummaryLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
topCompactSummaryLbl.Font = Enum.Font.GothamBlack
topCompactSummaryLbl.TextSize = 15
topCompactSummaryLbl.Parent = topCompactBtn
addTextStroke(topCompactSummaryLbl, 2.0)

local topCompactBadge = Instance.new("TextLabel")
topCompactBadge.Size = UDim2.new(1, -84, 0, 16)
topCompactBadge.Position = UDim2.new(0, 42, 0, 24)
topCompactBadge.BackgroundTransparency = 1
topCompactBadge.Text = "0/2 Drones  •  Hover for Info"
topCompactBadge.TextColor3 = Color3.fromRGB(200, 218, 245)
topCompactBadge.Font = Enum.Font.GothamBold
topCompactBadge.TextSize = 11
topCompactBadge.Parent = topCompactBtn
addTextStroke(topCompactBadge, 1.4)

-- Orange-Red Sub-Banner directly underneath ("🔥 DRILL: 1 • DPS: 7", matching "🔥 RALLY x8")
local topRallyBanner = Instance.new("TextButton")
topRallyBanner.Name = "TopOrangeSubBanner"
topRallyBanner.Size = UDim2.new(0, 210, 0, 24)
topRallyBanner.AnchorPoint = Vector2.new(0.5, 0)
topRallyBanner.Position = UDim2.new(0.5, 0, 0, 56)
topRallyBanner.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
topRallyBanner.AutoButtonColor = false
topRallyBanner.Text = ""
topRallyBanner.Visible = false
topRallyBanner.Parent = nil
addCorner(topRallyBanner, 7)
addBorderStroke(topRallyBanner, Color3.fromRGB(10, 14, 24), 2.5)
addGradient(topRallyBanner, Color3.fromRGB(255, 92, 38), Color3.fromRGB(214, 42, 22), 90)

local topRallyText = Instance.new("TextLabel")
topRallyText.Size = UDim2.new(1, -12, 1, 0)
topRallyText.Position = UDim2.new(0, 6, 0, 0)
topRallyText.BackgroundTransparency = 1
topRallyText.Text = "🔥 DRILL x1  •  DPS 7"
topRallyText.TextColor3 = Color3.fromRGB(255, 255, 255)
topRallyText.Font = Enum.Font.GothamBlack
topRallyText.TextSize = 12
topRallyText.Parent = topRallyBanner
addTextStroke(topRallyText, 1.8)

-- Top-Center Grow a Planet Era Pill + Live XP Fill + 5 Diamond Era Progress Pips!
local levelXPBarBg = Instance.new("Frame")
levelXPBarBg.Name = "TopLevelXPBar"
levelXPBarBg.Size = UDim2.new(0, 326, 0, 28)
levelXPBarBg.AnchorPoint = Vector2.new(0.5, 0)
levelXPBarBg.Position = UDim2.new(0.5, 0, 0, 12)
levelXPBarBg.BackgroundColor3 = Color3.fromRGB(13, 21, 36)
levelXPBarBg.BackgroundTransparency = 0.14
levelXPBarBg.Parent = inGameHUD
addCorner(levelXPBarBg, 14)
addBorderStroke(levelXPBarBg, UITheme.Outline, 1.3)

local levelXPBarFill = Instance.new("Frame")
levelXPBarFill.Size = UDim2.new(0, 0, 1, 0)
levelXPBarFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
levelXPBarFill.BackgroundTransparency = 0.58
levelXPBarFill.BorderSizePixel = 0
levelXPBarFill.Parent = levelXPBarBg
addCorner(levelXPBarFill, 14)
addGradient(levelXPBarFill, Color3.fromRGB(72, 188, 255), Color3.fromRGB(238, 200, 88), 0)

local levelXPBarText = Instance.new("TextLabel")
levelXPBarText.Size = UDim2.new(1, -16, 1, 0)
levelXPBarText.Position = UDim2.new(0, 8, 0, 0)
levelXPBarText.BackgroundTransparency = 1
levelXPBarText.Text = "LEVEL 1  •  0 / 45 XP"
levelXPBarText.TextColor3 = Color3.fromRGB(240, 246, 255)
levelXPBarText.Font = Enum.Font.GothamBold
levelXPBarText.TextSize = 12
levelXPBarText.ZIndex = 2
levelXPBarText.Parent = levelXPBarBg

-- A1-DIEP. DIEP.IO LIVE EVOLUTION CHOICE BANNER (Auto-appears below XP bar at Level 3 & Level 8!)
local isDiepBannerMinimized = false
local diepToggleBtn: TextButton
local diepEvoPanel: Frame
local diepCardsRow: Frame
local lastDiepSig = ""
local updateDiepEvoBanner: () -> ()
do
	diepToggleBtn = Instance.new("TextButton")
	diepToggleBtn.Name = "DiepEvoToggleChip"
	diepToggleBtn.Size = UDim2.new(0, 236, 0, 28)
	diepToggleBtn.AnchorPoint = Vector2.new(0.5, 0)
	diepToggleBtn.Position = UDim2.new(0.5, 0, 0, 48)
	diepToggleBtn.Text = "🧬 DRONE PATH READY! [SHOW]"
	diepToggleBtn.Font = Enum.Font.GothamBlack
	diepToggleBtn.TextSize = 11
	diepToggleBtn.Visible = false
	diepToggleBtn.ZIndex = 7
	diepToggleBtn.Parent = inGameHUD
	UITheme.StyleBevelButton(diepToggleBtn, "Teal", 9)

	diepEvoPanel = Instance.new("Frame")
	diepEvoPanel.Name = "DiepEvoChoiceBanner"
	diepEvoPanel.Size = UDim2.new(0, 620, 0, 152)
	diepEvoPanel.AnchorPoint = Vector2.new(0.5, 0)
	diepEvoPanel.Position = UDim2.new(0.5, 0, 0, 56)
	diepEvoPanel.Visible = false
	diepEvoPanel.ZIndex = 7
	diepEvoPanel.Parent = inGameHUD
	UITheme.StyleSlatePanel(diepEvoPanel, 16)
	local _, diepHeaderLbl = UITheme.BuildBlueHeaderBar(
		diepEvoPanel,
		"CHOOSE YOUR DRONE PATH (LV.5)",
		34,
		function()
			playSFX(sfxClick, 0.25)
			isDiepBannerMinimized = true
			if updateDiepEvoBanner then
				updateDiepEvoBanner()
			end
		end
	)
	diepHeaderLbl.TextSize = 13

	diepCardsRow = Instance.new("Frame")
	diepCardsRow.Size = UDim2.new(1, -16, 1, -38)
	diepCardsRow.Position = UDim2.new(0, 8, 0, 32)
	diepCardsRow.BackgroundTransparency = 1
	diepCardsRow.ZIndex = 8
	diepCardsRow.Parent = diepEvoPanel

	local diepCardsLayout = Instance.new("UIListLayout")
	diepCardsLayout.FillDirection = Enum.FillDirection.Horizontal
	diepCardsLayout.Padding = UDim.new(0, 8)
	diepCardsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	diepCardsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	diepCardsLayout.Parent = diepCardsRow

	diepToggleBtn.MouseButton1Click:Connect(function()
		playSFX(sfxClick, 0.25)
		isDiepBannerMinimized = false
		if updateDiepEvoBanner then
			updateDiepEvoBanner()
		end
	end)
end

-- Collapsible Telemetry & Quest Drawer (Detached so only the Level & XP bar shows at top-center)
local topProgressionCard = Instance.new("Frame")
topProgressionCard.Name = "TopTelemetryDrawer"
topProgressionCard.Size = UDim2.new(0, 480, 0, 168)
topProgressionCard.AnchorPoint = Vector2.new(0.5, 0)
topProgressionCard.Position = UDim2.new(0.5, 0, 0, 112)
topProgressionCard.BackgroundColor3 = Color3.fromRGB(22, 34, 68)
topProgressionCard.Visible = false
topProgressionCard.Parent = nil
addCorner(topProgressionCard, 14)
addBorderStroke(topProgressionCard, Color3.fromRGB(10, 14, 26), 3.0)
addGradient(topProgressionCard, Color3.fromRGB(36, 58, 112), Color3.fromRGB(20, 32, 64), 90)

local rankTitleLbl = Instance.new("TextLabel")
rankTitleLbl.Size = UDim2.new(1, -28, 0, 20)
rankTitleLbl.Position = UDim2.new(0, 14, 0, 8)
rankTitleLbl.BackgroundTransparency = 1
rankTitleLbl.Text = "RANK 1 // PROTO-PLANETOID (1.0x YIELD)"
rankTitleLbl.TextColor3 = Color3.fromRGB(255, 225, 85)
rankTitleLbl.Font = Enum.Font.GothamBlack
rankTitleLbl.TextSize = 13
rankTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
rankTitleLbl.Parent = topProgressionCard
addTextStroke(rankTitleLbl, 1.6)

local rankBarBg = Instance.new("Frame")
rankBarBg.Size = UDim2.new(1, -28, 0, 18)
rankBarBg.Position = UDim2.new(0, 14, 0, 30)
rankBarBg.BackgroundColor3 = Color3.fromRGB(14, 20, 38)
rankBarBg.BorderSizePixel = 0
rankBarBg.Parent = topProgressionCard
addCorner(rankBarBg, 6)
addBorderStroke(rankBarBg, Color3.fromRGB(8, 12, 22), 2.0)

local rankBarFill = Instance.new("Frame")
rankBarFill.Size = UDim2.new(0.25, 0, 1, 0)
rankBarFill.BackgroundColor3 = Color3.fromRGB(88, 232, 44)
rankBarFill.BorderSizePixel = 0
rankBarFill.Parent = rankBarBg
addCorner(rankBarFill, 6)

local rankBarText = Instance.new("TextLabel")
rankBarText.Size = UDim2.new(1, -12, 1, 0)
rankBarText.Position = UDim2.new(0, 6, 0, 0)
rankBarText.BackgroundTransparency = 1
rankBarText.Text = "Planet Value: 100 / 1.2K  •  Next: Awakening World"
rankBarText.TextColor3 = Color3.fromRGB(255, 255, 255)
rankBarText.Font = Enum.Font.GothamBlack
rankBarText.TextSize = 10
rankBarText.Parent = rankBarBg
addTextStroke(rankBarText, 1.4)

local zoneTitleLbl = Instance.new("TextLabel")
zoneTitleLbl.Size = UDim2.new(1, -28, 0, 18)
zoneTitleLbl.Position = UDim2.new(0, 14, 0, 52)
zoneTitleLbl.BackgroundTransparency = 1
zoneTitleLbl.Text = "GALACTIC NEXUS HUB  •  WASD + Shift Boost + Click Nodes to Mine"
zoneTitleLbl.TextColor3 = Color3.fromRGB(125, 240, 255)
zoneTitleLbl.Font = Enum.Font.GothamBold
zoneTitleLbl.TextSize = 11
zoneTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
zoneTitleLbl.Parent = topProgressionCard
addTextStroke(zoneTitleLbl, 1.3)

local boosterStatusLbl = Instance.new("TextLabel")
boosterStatusLbl.Size = UDim2.new(1, -28, 0, 18)
boosterStatusLbl.Position = UDim2.new(0, 14, 0, 70)
boosterStatusLbl.BackgroundTransparency = 1
boosterStatusLbl.Text = "Drones: 0/2  •  Drill Power: 1  •  Next Gate: Belt Outpost"
boosterStatusLbl.TextColor3 = Color3.fromRGB(215, 230, 255)
boosterStatusLbl.Font = Enum.Font.GothamBold
boosterStatusLbl.TextSize = 10
boosterStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
boosterStatusLbl.Parent = topProgressionCard
addTextStroke(boosterStatusLbl, 1.2)

-- Embedded Quest / Directive Tracker inside the collapsible drawer
local missionCard = Instance.new("Frame")
missionCard.Name = "EmbeddedQuestBox"
missionCard.Size = UDim2.new(1, -24, 0, 66)
missionCard.Position = UDim2.new(0, 12, 0, 92)
missionCard.BackgroundColor3 = Color3.fromRGB(16, 24, 48)
missionCard.Parent = topProgressionCard
addCorner(missionCard, 10)
addBorderStroke(missionCard, Color3.fromRGB(10, 14, 24), 2.0)

local missionHeader = Instance.new("TextLabel")
missionHeader.Size = UDim2.new(0.62, -12, 0, 18)
missionHeader.Position = UDim2.new(0, 10, 0, 4)
missionHeader.BackgroundTransparency = 1
missionHeader.Text = "QUEST #1: FIRST DRONE ROLL"
missionHeader.TextColor3 = Color3.fromRGB(255, 220, 75)
missionHeader.Font = Enum.Font.GothamBlack
missionHeader.TextSize = 11
missionHeader.TextXAlignment = Enum.TextXAlignment.Left
missionHeader.Parent = missionCard
addTextStroke(missionHeader, 1.4)

local missionRewardLbl = Instance.new("TextLabel")
missionRewardLbl.Size = UDim2.new(0.38, -10, 0, 18)
missionRewardLbl.Position = UDim2.new(0.62, 0, 0, 4)
missionRewardLbl.BackgroundTransparency = 1
missionRewardLbl.Text = "+25💎 +60⛏"
missionRewardLbl.TextColor3 = Color3.fromRGB(105, 245, 165)
missionRewardLbl.Font = Enum.Font.GothamBlack
missionRewardLbl.TextSize = 10
missionRewardLbl.TextXAlignment = Enum.TextXAlignment.Right
missionRewardLbl.Parent = missionCard
addTextStroke(missionRewardLbl, 1.3)

local missionDescLbl = Instance.new("TextLabel")
missionDescLbl.Size = UDim2.new(1, -20, 0, 18)
missionDescLbl.Position = UDim2.new(0, 10, 0, 22)
missionDescLbl.BackgroundTransparency = 1
missionDescLbl.Text = "Destroy Space Shapes (Meteorites, Comets, Geodes) to level up!"
missionDescLbl.TextColor3 = Color3.fromRGB(225, 236, 255)
missionDescLbl.Font = Enum.Font.GothamBold
missionDescLbl.TextSize = 10
missionDescLbl.TextTruncate = Enum.TextTruncate.AtEnd
missionDescLbl.TextXAlignment = Enum.TextXAlignment.Left
missionDescLbl.Parent = missionCard

local missionBarBg = Instance.new("Frame")
missionBarBg.Size = UDim2.new(1, -20, 0, 16)
missionBarBg.Position = UDim2.new(0, 10, 0, 44)
missionBarBg.BackgroundColor3 = Color3.fromRGB(10, 15, 28)
missionBarBg.BorderSizePixel = 0
missionBarBg.Parent = missionCard
addCorner(missionBarBg, 5)
addBorderStroke(missionBarBg, Color3.fromRGB(8, 12, 22), 1.5)

local missionBarFill = Instance.new("Frame")
missionBarFill.Size = UDim2.new(0, 0, 1, 0)
missionBarFill.BackgroundColor3 = Color3.fromRGB(88, 232, 44)
missionBarFill.BorderSizePixel = 0
missionBarFill.Parent = missionBarBg
addCorner(missionBarFill, 5)

local missionBarText = Instance.new("TextLabel")
missionBarText.Size = UDim2.new(1, 0, 1, 0)
missionBarText.BackgroundTransparency = 1
missionBarText.Text = "0 / 1"
missionBarText.TextColor3 = Color3.fromRGB(255, 255, 255)
missionBarText.Font = Enum.Font.GothamBlack
missionBarText.TextSize = 10
missionBarText.Parent = missionBarBg
addTextStroke(missionBarText, 1.4)

-- A2. ACTIVE TARGET LOCK HUD BAR (Shows when mining an asteroid, enemy, or rival planet)
local targetLockCard = Instance.new("Frame")
targetLockCard.Name = "ActiveTargetLockCard"
targetLockCard.Size = UDim2.new(0, 316, 0, 44)
targetLockCard.AnchorPoint = Vector2.new(0.5, 0)
targetLockCard.Position = UDim2.new(0.5, 0, 0, 112)
targetLockCard.BackgroundColor3 = Color3.fromRGB(20, 27, 45)
targetLockCard.Visible = false
targetLockCard.Parent = nil
addCorner(targetLockCard, 10)
local targetLockStroke = addBorderStroke(targetLockCard, Color3.fromRGB(10, 14, 24), 2.8)

local targetLockTitle = Instance.new("TextLabel")
targetLockTitle.Size = UDim2.new(1, -20, 0, 18)
targetLockTitle.Position = UDim2.new(0, 10, 0, 4)
targetLockTitle.BackgroundTransparency = 1
targetLockTitle.Text = "TARGET // SPACE SHAPE"
targetLockTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
targetLockTitle.Font = Enum.Font.GothamBlack
targetLockTitle.TextSize = 11
targetLockTitle.TextXAlignment = Enum.TextXAlignment.Left
targetLockTitle.Parent = targetLockCard
addTextStroke(targetLockTitle, 1.6)

local targetLockBarBg = Instance.new("Frame")
targetLockBarBg.Size = UDim2.new(1, -20, 0, 15)
targetLockBarBg.Position = UDim2.new(0, 10, 0, 24)
targetLockBarBg.BackgroundColor3 = Color3.fromRGB(12, 16, 30)
targetLockBarBg.BorderSizePixel = 0
targetLockBarBg.Parent = targetLockCard
addCorner(targetLockBarBg, 5)
addBorderStroke(targetLockBarBg, Color3.fromRGB(8, 10, 18), 1.5)

local targetLockBarFill = Instance.new("Frame")
targetLockBarFill.Size = UDim2.new(1, 0, 1, 0)
targetLockBarFill.BackgroundColor3 = Color3.fromRGB(88, 232, 44)
targetLockBarFill.BorderSizePixel = 0
targetLockBarFill.Parent = targetLockBarBg
addCorner(targetLockBarFill, 5)

local targetLockBarText = Instance.new("TextLabel")
targetLockBarText.Size = UDim2.new(1, 0, 1, 0)
targetLockBarText.BackgroundTransparency = 1
targetLockBarText.Text = "HP: 35 / 35"
targetLockBarText.TextColor3 = Color3.fromRGB(255, 255, 255)
targetLockBarText.Font = Enum.Font.GothamBlack
targetLockBarText.TextSize = 10
targetLockBarText.Parent = targetLockBarBg
addTextStroke(targetLockBarText, 1.4)

local function updateTopTelemetryVisibility()
	local show = topInfoPinned or topBarHovered or topDrawerHovered
	topProgressionCard.Visible = show
	topCompactStroke.Color = show and Color3.fromRGB(88, 232, 44) or Color3.fromRGB(8, 12, 22)
	targetLockCard.Position = show and UDim2.new(0.5, 0, 0, 286) or UDim2.new(0.5, 0, 0, 112)
end

topCompactBtn.MouseEnter:Connect(function()
	topBarHovered = true
	updateTopTelemetryVisibility()
end)
topCompactBtn.MouseLeave:Connect(function()
	topBarHovered = false
	task.delay(0.08, updateTopTelemetryVisibility)
end)
topRallyBanner.MouseEnter:Connect(function()
	topBarHovered = true
	updateTopTelemetryVisibility()
end)
topRallyBanner.MouseLeave:Connect(function()
	topBarHovered = false
	task.delay(0.08, updateTopTelemetryVisibility)
end)
topProgressionCard.MouseEnter:Connect(function()
	topDrawerHovered = true
	updateTopTelemetryVisibility()
end)
topProgressionCard.MouseLeave:Connect(function()
	topDrawerHovered = false
	task.delay(0.08, updateTopTelemetryVisibility)
end)
topCompactBtn.MouseButton1Click:Connect(function()
	playSFX(sfxClick, 0.25)
	topInfoPinned = not topInfoPinned
	updateTopTelemetryVisibility()
end)
topRallyBanner.MouseButton1Click:Connect(function()
	playSFX(sfxClick, 0.25)
	topInfoPinned = not topInfoPinned
	updateTopTelemetryVisibility()
end)

-- B. TOP-LEFT STACKED BEVELED CURRENCY BARS (Matching Reference Screenshot: Dark Navy Pill + Icon + Outlined Value + Green [+] Button)
local statCards: { [string]: { ValueLabel: TextLabel, RateLabel: TextLabel } } = {}
do
	local function makeDummyStatEntry()
		local v = Instance.new("TextLabel")
		local r = Instance.new("TextLabel")
		return { ValueLabel = v, RateLabel = r }
	end
	for _, k in ipairs({ "Gems", "DroneFleet", "Minerals", "Energy", "Biomass", "Tech", "PlanetValue", "CosmicShards", "Population" }) do
		statCards[k] = makeDummyStatEntry()
	end
end

local function createTopRightCurrencyPill(xRightOffset: number, width: number, accentColor: Color3, iconAsset: string, statKey: string, onPlusClick: () -> ())
	local bar = Instance.new("Frame")
	bar.Name = statKey .. "CurrencyBar"
	bar.Size = UDim2.new(0, width, 0, 32)
	bar.AnchorPoint = Vector2.new(1, 0)
	bar.Position = UDim2.new(1, xRightOffset, 0, 12)
	bar.Parent = inGameHUD
	UITheme.StyleSlatePanel(bar, 16)

	local badgeIcon = Instance.new("ImageLabel")
	badgeIcon.Size = UDim2.new(0, 18, 0, 18)
	badgeIcon.Position = UDim2.new(0, 8, 0.5, -9)
	badgeIcon.BackgroundTransparency = 1
	badgeIcon.Image = iconAsset
	badgeIcon.ScaleType = Enum.ScaleType.Fit
	badgeIcon.ZIndex = 3
	badgeIcon.Parent = bar

	local valLbl = Instance.new("TextLabel")
	valLbl.Size = UDim2.new(1, -60, 1, 0)
	valLbl.Position = UDim2.new(0, 30, 0, 0)
	valLbl.BackgroundTransparency = 1
	valLbl.Text = "0"
	valLbl.TextColor3 = Color3.fromRGB(240, 246, 255)
	valLbl.Font = Enum.Font.GothamBold
	valLbl.TextSize = 13
	valLbl.TextXAlignment = Enum.TextXAlignment.Left
	valLbl.TextTruncate = Enum.TextTruncate.AtEnd
	valLbl.ZIndex = 3
	valLbl.Parent = bar
	addTextStroke(valLbl, 1.1, UITheme.Outline)

	local plusBtn = Instance.new("TextButton")
	plusBtn.Size = UDim2.new(0, 22, 0, 22)
	plusBtn.Position = UDim2.new(1, -26, 0.5, -11)
	plusBtn.BackgroundColor3 = Color3.fromRGB(28, 44, 70)
	plusBtn.BackgroundTransparency = 0.08
	plusBtn.Text = "+"
	plusBtn.TextColor3 = accentColor
	plusBtn.Font = Enum.Font.GothamBlack
	plusBtn.TextSize = 14
	plusBtn.ZIndex = 4
	plusBtn.Parent = bar
	addCorner(plusBtn, 11)
	local pStroke = addBorderStroke(plusBtn, accentColor, 1.1)
	pStroke.Transparency = 0.35
	plusBtn.MouseEnter:Connect(function()
		plusBtn.BackgroundColor3 = Color3.fromRGB(40, 62, 96)
		pStroke.Transparency = 0.05
	end)
	plusBtn.MouseLeave:Connect(function()
		plusBtn.BackgroundColor3 = Color3.fromRGB(28, 44, 70)
		pStroke.Transparency = 0.35
	end)
	plusBtn.MouseButton1Click:Connect(onPlusClick)

	statCards[statKey].ValueLabel = valLbl
end

-- Top-Right Compact Dark-Glass Currency Pills (Grow a Planet style)
createTopRightCurrencyPill(-138, 126, Color3.fromRGB(76, 205, 245), CUSTOM_UI_ICONS.Coin, "Minerals", function()
	if toggleTab then
		toggleTab("Drones", "DRONE SHOP")
	end
end)

createTopRightCurrencyPill(-14, 118, Color3.fromRGB(238, 198, 88), CUSTOM_UI_ICONS.Gem, "Gems", function()
	if toggleTab then
		toggleTab("SpinWheel", "LUCKY SPIN WHEEL")
	end
end)

-- Top-Right Compact Squad/Alliance Pill Button + Mini-Panel + Invite Banner
local squadToggleBtn = Instance.new("TextButton")
squadToggleBtn.Name = "SquadToggleBtn"
squadToggleBtn.Size = UDim2.new(0, 88, 0, 32)
squadToggleBtn.AnchorPoint = Vector2.new(1, 0)
squadToggleBtn.Position = UDim2.new(1, -274, 0, 12)
squadToggleBtn.Text = "🛡️ SQUAD"
squadToggleBtn.Font = Enum.Font.GothamBlack
squadToggleBtn.TextSize = 11
squadToggleBtn.TextColor3 = Color3.fromRGB(215, 238, 255)
squadToggleBtn.ZIndex = 8
squadToggleBtn.Parent = inGameHUD
UITheme.StyleBevelButton(squadToggleBtn, "Slate", 14)

local squadPanel = Instance.new("Frame")
squadPanel.Name = "SquadAlliancePanel"
squadPanel.Size = UDim2.new(0, 280, 0, 290)
squadPanel.AnchorPoint = Vector2.new(1, 0)
squadPanel.Position = UDim2.new(1, -274, 0, 50)
squadPanel.Visible = false
squadPanel.ZIndex = 16
squadPanel.Parent = inGameHUD
UITheme.StyleSlatePanel(squadPanel, 14)

UITheme.BuildBlueHeaderBar(squadPanel, "SQUAD & ALLIANCE", 32, function()
	playSFX(sfxClick, 0.25)
	squadPanel.Visible = false
end)

local squadStatusLbl = Instance.new("TextLabel")
squadStatusLbl.Size = UDim2.new(1, -20, 0, 28)
squadStatusLbl.Position = UDim2.new(0, 10, 0, 36)
squadStatusLbl.BackgroundTransparency = 1
squadStatusLbl.Text = "Solo — Invite friends for Friendly-Fire OFF & +15% Assist XP!"
squadStatusLbl.TextColor3 = Color3.fromRGB(165, 215, 245)
squadStatusLbl.Font = Enum.Font.GothamMedium
squadStatusLbl.TextSize = 10
squadStatusLbl.TextWrapped = true
squadStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
squadStatusLbl.ZIndex = 17
squadStatusLbl.Parent = squadPanel

local squadScroll = Instance.new("ScrollingFrame")
squadScroll.Size = UDim2.new(1, -20, 1, -108)
squadScroll.Position = UDim2.new(0, 10, 0, 68)
squadScroll.BackgroundTransparency = 1
squadScroll.BorderSizePixel = 0
squadScroll.ScrollBarThickness = 4
squadScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
squadScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
squadScroll.ZIndex = 17
squadScroll.Parent = squadPanel
local squadListLayout = Instance.new("UIListLayout")
squadListLayout.Padding = UDim.new(0, 5)
squadListLayout.Parent = squadScroll

local leaveSquadBtn = Instance.new("TextButton")
leaveSquadBtn.Size = UDim2.new(1, -20, 0, 28)
leaveSquadBtn.Position = UDim2.new(0, 10, 1, -36)
leaveSquadBtn.Text = "LEAVE SQUAD"
leaveSquadBtn.Font = Enum.Font.GothamBlack
leaveSquadBtn.TextSize = 10
leaveSquadBtn.Visible = false
leaveSquadBtn.ZIndex = 17
leaveSquadBtn.Parent = squadPanel
UITheme.StyleBevelButton(leaveSquadBtn, "Red", 8)
leaveSquadBtn.MouseButton1Click:Connect(function()
	playSFX(sfxClick, 0.25)
	diepHUD.SquadAction:FireServer("Leave")
end)

squadToggleBtn.MouseButton1Click:Connect(function()
	playSFX(sfxClick, 0.25)
	squadPanel.Visible = not squadPanel.Visible
end)

local squadInviteBanner = Instance.new("Frame")
squadInviteBanner.Name = "SquadInviteBanner"
squadInviteBanner.Size = UDim2.new(0, 320, 0, 44)
squadInviteBanner.AnchorPoint = Vector2.new(0.5, 0)
squadInviteBanner.Position = UDim2.new(0.5, 0, 0, 154)
squadInviteBanner.Visible = false
squadInviteBanner.ZIndex = 18
squadInviteBanner.Parent = inGameHUD
UITheme.StyleSlatePanel(squadInviteBanner, 12)

local inviteLbl = Instance.new("TextLabel")
inviteLbl.Size = UDim2.new(1, -148, 1, -8)
inviteLbl.Position = UDim2.new(0, 10, 0, 4)
inviteLbl.BackgroundTransparency = 1
inviteLbl.Text = "🛡️ Squad Invite"
inviteLbl.TextColor3 = Color3.fromRGB(225, 244, 255)
inviteLbl.Font = Enum.Font.GothamBlack
inviteLbl.TextSize = 10
inviteLbl.TextWrapped = true
inviteLbl.TextXAlignment = Enum.TextXAlignment.Left
inviteLbl.ZIndex = 19
inviteLbl.Parent = squadInviteBanner

local invAcceptBtn = Instance.new("TextButton")
invAcceptBtn.Size = UDim2.new(0, 62, 0, 26)
invAcceptBtn.Position = UDim2.new(1, -132, 0.5, -13)
invAcceptBtn.Text = "ACCEPT"
invAcceptBtn.Font = Enum.Font.GothamBlack
invAcceptBtn.TextSize = 10
invAcceptBtn.ZIndex = 19
invAcceptBtn.Parent = squadInviteBanner
UITheme.StyleBevelButton(invAcceptBtn, "Teal", 7)
invAcceptBtn.MouseButton1Click:Connect(function()
	playSFX(sfxUpgrade, 0.3)
	diepHUD.SquadAction:FireServer("Accept")
end)

local invDeclineBtn = Instance.new("TextButton")
invDeclineBtn.Size = UDim2.new(0, 60, 0, 26)
invDeclineBtn.Position = UDim2.new(1, -66, 0.5, -13)
invDeclineBtn.Text = "DECLINE"
invDeclineBtn.Font = Enum.Font.GothamBlack
invDeclineBtn.TextSize = 10
invDeclineBtn.ZIndex = 19
invDeclineBtn.Parent = squadInviteBanner
UITheme.StyleBevelButton(invDeclineBtn, "Slate", 7)
invDeclineBtn.MouseButton1Click:Connect(function()
	playSFX(sfxClick, 0.25)
	diepHUD.SquadAction:FireServer("Decline")
end)

local function refreshSquadPanel()
	local soc = diepHUD.SocialState
	if type(soc) ~= "table" then
		return
	end
	local members = soc.SquadMembers or {}
	local online = soc.OnlinePlayers or {}
	local mySqId = tostring(soc.SquadId or "")
	local inSq = (#members > 0 and mySqId ~= "")
	squadToggleBtn.Text = inSq and string.format("🛡️ %d/4", #members) or "🛡️ SQUAD"
	leaveSquadBtn.Visible = inSq
	squadStatusLbl.Text = inSq
		and "Allied! Friendly-Fire OFF • +15% Assist XP within 500m"
		or "Solo — Invite friends for Friendly-Fire OFF & +15% Assist XP!"

	for _, ch in ipairs(squadScroll:GetChildren()) do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end

	for _, mem in ipairs(members) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -4, 0, 28)
		row.BackgroundColor3 = Color3.fromRGB(20, 42, 64)
		row.ZIndex = 17
		row.Parent = squadScroll
		addCorner(row, 7)
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -12, 1, 0)
		lbl.Position = UDim2.new(0, 8, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = string.format("✓ %s%s", tostring(mem.Name), mem.IsLeader and " [LEADER]" or "")
		lbl.TextColor3 = Color3.fromRGB(115, 245, 200)
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 10
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.ZIndex = 18
		lbl.Parent = row
	end

	for _, plr in ipairs(online) do
		if plr.UserId ~= localPlayer.UserId and (tostring(plr.SquadId or "") == "" or tostring(plr.SquadId) ~= mySqId) then
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -4, 0, 28)
			row.BackgroundColor3 = Color3.fromRGB(18, 26, 44)
			row.ZIndex = 17
			row.Parent = squadScroll
			addCorner(row, 7)
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -78, 1, 0)
			lbl.Position = UDim2.new(0, 8, 0, 0)
			lbl.BackgroundTransparency = 1
			lbl.Text = tostring(plr.Name)
			lbl.TextColor3 = Color3.fromRGB(220, 232, 248)
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 10
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.ZIndex = 18
			lbl.Parent = row
			local invBtn = Instance.new("TextButton")
			invBtn.Size = UDim2.new(0, 64, 0, 20)
			invBtn.Position = UDim2.new(1, -68, 0.5, -10)
			invBtn.Text = "+ INVITE"
			invBtn.Font = Enum.Font.GothamBlack
			invBtn.TextSize = 9
			invBtn.ZIndex = 18
			invBtn.Parent = row
			UITheme.StyleBevelButton(invBtn, "Teal", 6)
			local targetUid = plr.UserId
			invBtn.MouseButton1Click:Connect(function()
				playSFX(sfxClick, 0.25)
				diepHUD.SquadAction:FireServer("Invite", targetUid)
			end)
		end
	end

	local inv = soc.PendingInvite
	if type(inv) == "table" and inv.FromName then
		inviteLbl.Text = string.format("🛡️ %s invited you to a Squad!", tostring(inv.FromName))
		squadInviteBanner.Visible = true
	else
		squadInviteBanner.Visible = false
	end
end

diepHUD.SocialSync.OnClientEvent:Connect(function(payload: any)
	diepHUD.SocialState = payload
	refreshSquadPanel()
end)

-- First-60-Seconds Starter Onboarding Hint Pill (Visible only for Lv.1–2 in Space Arena!)
local starterHintPill = Instance.new("Frame")
starterHintPill.Name = "StarterQuickHint"
starterHintPill.Size = UDim2.new(0, 440, 0, 24)
starterHintPill.AnchorPoint = Vector2.new(0.5, 1)
starterHintPill.Position = UDim2.new(0.5, 0, 1, -138)
starterHintPill.Visible = false
starterHintPill.ZIndex = 6
starterHintPill.Parent = inGameHUD
UITheme.StyleSlatePanel(starterHintPill, 12)
diepHUD.StarterQuickHint = starterHintPill

local starterHintLbl = Instance.new("TextLabel")
starterHintLbl.Size = UDim2.new(1, -16, 1, 0)
starterHintLbl.Position = UDim2.new(0, 8, 0, 0)
starterHintLbl.BackgroundTransparency = 1
starterHintLbl.Text = UserInputService.TouchEnabled
	and "Left Stick Fly • Drag Right Side to Aim • Tap FIRE / AUTO • [Q] Spend Stat Points"
	or "WASD Fly • Hold Click or [E] Auto-Fire • Shoot Shapes to Level Up • [Q] Spend Stat Points"
starterHintLbl.TextColor3 = Color3.fromRGB(224, 242, 255)
starterHintLbl.Font = Enum.Font.GothamBold
starterHintLbl.TextSize = 10
starterHintLbl.TextTruncate = Enum.TextTruncate.AtEnd
starterHintLbl.ZIndex = 7
starterHintLbl.Parent = starterHintPill

-- Delicate Center Kill-Confirm Reticle Pulse Ring
local killPulseRing = Instance.new("Frame")
killPulseRing.Name = "KillReticlePulse"
killPulseRing.Size = UDim2.new(0, 26, 0, 26)
killPulseRing.AnchorPoint = Vector2.new(0.5, 0.5)
killPulseRing.Position = UDim2.fromScale(0.5, 0.5)
killPulseRing.BackgroundTransparency = 1
killPulseRing.Visible = false
killPulseRing.ZIndex = 5
killPulseRing.Parent = inGameHUD
addCorner(killPulseRing, 999)
local killPulseStroke = Instance.new("UIStroke")
killPulseStroke.Color = Color3.fromRGB(255, 224, 96)
killPulseStroke.Thickness = 2.6
killPulseStroke.Transparency = 1
killPulseStroke.Parent = killPulseRing

diepHUD.PulseKillReticle = function()
	killPulseRing.Size = UDim2.new(0, 26, 0, 26)
	killPulseRing.Visible = true
	killPulseStroke.Thickness = 2.8
	killPulseStroke.Transparency = 0.12
	TweenService:Create(killPulseRing, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.new(0, 88, 0, 88),
	}):Play()
	TweenService:Create(killPulseStroke, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Thickness = 1.0,
		Transparency = 1,
	}):Play()
	task.delay(0.4, function()
		if killPulseStroke.Transparency >= 0.98 then
			killPulseRing.Visible = false
		end
	end)
end

-- Directional Off-Screen Threat Indicator Layer (4 pooled red chevrons on 155px ring!)
local threatLayer = Instance.new("Frame")
threatLayer.Name = "ThreatIndicatorLayer"
threatLayer.Size = UDim2.fromScale(1, 1)
threatLayer.BackgroundTransparency = 1
threatLayer.ZIndex = 5
threatLayer.Parent = inGameHUD

local threatChevrons: { TextLabel } = {}
for tIdx = 1, 4 do
	local chv = Instance.new("TextLabel")
	chv.Name = "ThreatChevron_" .. tIdx
	chv.Size = UDim2.new(0, 26, 0, 26)
	chv.AnchorPoint = Vector2.new(0.5, 0.5)
	chv.Position = UDim2.fromScale(0.5, 0.5)
	chv.BackgroundTransparency = 1
	chv.Text = "▲"
	chv.TextColor3 = Color3.fromRGB(255, 68, 78)
	chv.Font = Enum.Font.GothamBlack
	chv.TextSize = 22
	chv.Visible = false
	chv.ZIndex = 5
	chv.Parent = threatLayer
	addTextStroke(chv, 1.8, Color3.fromRGB(40, 8, 14))
	table.insert(threatChevrons, chv)
end

diepHUD.AddThreatIndicator = function(sourcePos: Vector3)
	table.insert(diepHUD.Threats, { WorldPos = sourcePos, ExpiresAt = os.clock() + 1.85 })
	while #diepHUD.Threats > 4 do
		table.remove(diepHUD.Threats, 1)
	end
end

-- Full Mobile / Touch Controls (`UserInputService.TouchEnabled`)
local mobileControlsState = {
	StickX = 0,
	StickY = 0,
	FireHeld = false,
	BoostHeld = false,
	UpHeld = false,
	DownHeld = false,
	StickTouch = nil :: InputObject?,
	CamTouch = nil :: InputObject?,
}
if UserInputService.TouchEnabled then
	local mHud = Instance.new("Frame")
	mHud.Name = "MobileTouchHUD"
	mHud.Size = UDim2.fromScale(1, 1)
	mHud.BackgroundTransparency = 1
	mHud.Visible = false
	mHud.ZIndex = 9
	mHud.Parent = inGameHUD
	diepHUD.MobileTouchHUD = mHud

	local stickBase = Instance.new("Frame")
	stickBase.Name = "VirtualFlightStick"
	stickBase.Size = UDim2.new(0, 124, 0, 124)
	stickBase.Position = UDim2.new(0, 26, 1, -156)
	stickBase.BackgroundColor3 = Color3.fromRGB(12, 18, 34)
	stickBase.BackgroundTransparency = 0.45
	stickBase.Active = true
	stickBase.ZIndex = 10
	stickBase.Parent = mHud
	addCorner(stickBase, 999)
	addBorderStroke(stickBase, Color3.fromRGB(95, 205, 255), 1.8)

	local stickNub = Instance.new("Frame")
	stickNub.Name = "StickNub"
	stickNub.Size = UDim2.new(0, 48, 0, 48)
	stickNub.AnchorPoint = Vector2.new(0.5, 0.5)
	stickNub.Position = UDim2.fromScale(0.5, 0.5)
	stickNub.BackgroundColor3 = Color3.fromRGB(56, 212, 255)
	stickNub.BackgroundTransparency = 0.25
	stickNub.ZIndex = 11
	stickNub.Parent = stickBase
	addCorner(stickNub, 999)

	local function updateStickFromPos(screenPos: Vector2)
		local center = stickBase.AbsolutePosition + stickBase.AbsoluteSize * 0.5
		local delta = screenPos - center
		local maxR = 46
		local mag = delta.Magnitude
		local clamped = (mag > maxR) and (delta.Unit * maxR) or delta
		stickNub.Position = UDim2.new(0.5, clamped.X, 0.5, clamped.Y)
		mobileControlsState.StickX = math.clamp(clamped.X / maxR, -1, 1)
		mobileControlsState.StickY = math.clamp(clamped.Y / maxR, -1, 1)
	end

	stickBase.InputBegan:Connect(function(inp: InputObject)
		if inp.UserInputType == Enum.UserInputType.Touch and mobileControlsState.StickTouch == nil then
			mobileControlsState.StickTouch = inp
			updateStickFromPos(Vector2.new(inp.Position.X, inp.Position.Y))
		end
	end)
	UserInputService.TouchMoved:Connect(function(inp: InputObject)
		if inp == mobileControlsState.StickTouch then
			updateStickFromPos(Vector2.new(inp.Position.X, inp.Position.Y))
		end
	end)
	UserInputService.TouchEnded:Connect(function(inp: InputObject)
		if inp == mobileControlsState.StickTouch then
			mobileControlsState.StickTouch = nil
			mobileControlsState.StickX = 0
			mobileControlsState.StickY = 0
			stickNub.Position = UDim2.fromScale(0.5, 0.5)
		elseif inp == mobileControlsState.CamTouch then
			mobileControlsState.CamTouch = nil
		end
	end)

	local function makeHoldBtn(name: string, text: string, sizePx: number, pos: UDim2, col: Color3, onState: (boolean) -> ())
		local b = Instance.new("TextButton")
		b.Name = name
		b.Size = UDim2.new(0, sizePx, 0, sizePx)
		b.AnchorPoint = Vector2.new(1, 1)
		b.Position = pos
		b.BackgroundColor3 = col
		b.BackgroundTransparency = 0.28
		b.Text = text
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.Font = Enum.Font.GothamBlack
		b.TextSize = (sizePx >= 64) and 11 or 10
		b.AutoButtonColor = false
		b.ZIndex = 10
		b.Parent = mHud
		addCorner(b, 999)
		addBorderStroke(b, Color3.fromRGB(235, 245, 255), 1.6)
		b.InputBegan:Connect(function(inp: InputObject)
			if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then
				onState(true)
			end
		end)
		b.InputEnded:Connect(function(inp: InputObject)
			if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then
				onState(false)
			end
		end)
	end

	makeHoldBtn("MobileFireBtn", "🔥 FIRE", 76, UDim2.new(1, -24, 1, -110), Color3.fromRGB(232, 86, 58), function(held)
		mobileControlsState.FireHeld = held
	end)
	makeHoldBtn("MobileBoostBtn", "🚀 BOOST", 58, UDim2.new(1, -112, 1, -116), Color3.fromRGB(48, 178, 242), function(held)
		mobileControlsState.BoostHeld = held
	end)
	makeHoldBtn("MobileUpBtn", "▲", 44, UDim2.new(1, -36, 1, -200), Color3.fromRGB(44, 62, 98), function(held)
		mobileControlsState.UpHeld = held
	end)
	makeHoldBtn("MobileDownBtn", "▼", 44, UDim2.new(1, -90, 1, -186), Color3.fromRGB(44, 62, 98), function(held)
		mobileControlsState.DownHeld = held
	end)
end

-- Hidden compatibility handle (Level & XP now sit prominently at Top-Center XP Bar)
local topLeftLevelXPLbl = Instance.new("TextLabel")
topLeftLevelXPLbl.Visible = false

-- C. POPUP TOAST BANNER (Beveled Bottom-Center Notification)
local toastLabel = Instance.new("TextLabel")
toastLabel.Size = UDim2.new(0, 500, 0, 36)
toastLabel.AnchorPoint = Vector2.new(0.5, 1)
toastLabel.Position = UDim2.new(0.5, 0, 1, -152)
toastLabel.BackgroundColor3 = Color3.fromRGB(20, 30, 58)
toastLabel.BackgroundTransparency = 1
toastLabel.TextTransparency = 1
toastLabel.Text = ""
toastLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
toastLabel.Font = Enum.Font.GothamBlack
toastLabel.TextSize = 13
toastLabel.TextWrapped = true
toastLabel.Parent = screenGui
addCorner(toastLabel, 10)
local toastStroke = addBorderStroke(toastLabel, Color3.fromRGB(10, 14, 24), 2.5)
toastStroke.Transparency = 1

local toastId = 0
local function showToast(msg: string, color: Color3)
	toastId += 1
	local myId = toastId
	playSFX(sfxUpgrade, 0.30, 0.08)
	toastLabel.Text = msg
	toastLabel.TextColor3 = color
	toastLabel.BackgroundTransparency = 0.06
	toastLabel.TextTransparency = 0
	toastStroke.Transparency = 0
	task.delay(3.2, function()
		if toastId == myId then
			TweenService:Create(toastLabel, TweenInfo.new(0.35), {
				BackgroundTransparency = 1,
				TextTransparency = 1,
			}):Play()
			TweenService:Create(toastStroke, TweenInfo.new(0.35), {
				Transparency = 1,
			}):Play()
		end
	end)
end
NotificationEvent.OnClientEvent:Connect(showToast)

-- ============================================================================
-- 7. REFERENCE-STYLE MODAL WINDOW: DARK SLATE CHASSIS + OVERHANGING BLUE HEADER + GLOSSY TABS
-- ============================================================================
local modalFrame = Instance.new("Frame")
modalFrame.Name = "SimulatorModalWindow"
modalFrame.Size = UDim2.new(0, 860, 0, 470)
modalFrame.AnchorPoint = Vector2.new(0.5, 0.5)
modalFrame.Position = UDim2.new(0.5, 105, 0.5, 26)
modalFrame.Visible = false
modalFrame.Parent = inGameHUD
UITheme.StyleSlatePanel(modalFrame, 18)

local modalInnerSky = Instance.new("Frame")
modalInnerSky.Name = "ModalSlateInner"
modalInnerSky.Size = UDim2.new(1, -16, 1, -16)
modalInnerSky.Position = UDim2.new(0, 8, 0, 8)
modalInnerSky.BackgroundTransparency = 1
modalInnerSky.BorderSizePixel = 0
modalInnerSky.Parent = modalFrame

-- Overhanging Blue Steel Header Bar (Exact match to MAIN MENU / PAUSED / SETTINGS headers!)
local modalBlueHeader, modalTitleLabel = UITheme.BuildBlueHeaderBar(modalFrame, "DRONE SHOP", 48, nil)

-- Top-Right Mini Currency Pill inside the Blue Steel Header
local modalHeaderOreLbl: TextLabel
do
	local modalHeaderOrePill = Instance.new("Frame")
	modalHeaderOrePill.Size = UDim2.new(0, 140, 0, 32)
	modalHeaderOrePill.Position = UDim2.new(1, -196, 0.5, -16)
	modalHeaderOrePill.BackgroundColor3 = UITheme.InsetBg
	modalHeaderOrePill.ZIndex = modalBlueHeader.ZIndex + 2
	modalHeaderOrePill.Parent = modalBlueHeader
	addCorner(modalHeaderOrePill, 9)
	addBorderStroke(modalHeaderOrePill, UITheme.Outline, 2.4)

	modalHeaderOreLbl = Instance.new("TextLabel")
	modalHeaderOreLbl.Size = UDim2.new(1, -12, 1, 0)
	modalHeaderOreLbl.Position = UDim2.new(0, 6, 0, 0)
	modalHeaderOreLbl.BackgroundTransparency = 1
	modalHeaderOreLbl.Text = "⛏ 0"
	modalHeaderOreLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	modalHeaderOreLbl.Font = Enum.Font.GothamBlack
	modalHeaderOreLbl.TextSize = 15
	modalHeaderOreLbl.ZIndex = modalBlueHeader.ZIndex + 3
	modalHeaderOreLbl.Parent = modalHeaderOrePill
	addTextStroke(modalHeaderOreLbl, 1.8, UITheme.Outline)
end

-- Inset Dark-Blue [X] Close Button inside the Blue Header Bar (matches PAUSED/SETTINGS [X]!)
local closeBtn = Instance.new("TextButton")
closeBtn.Name = "HeaderCloseBtn"
closeBtn.Size = UDim2.new(0, 34, 0, 34)
closeBtn.Position = UDim2.new(1, -44, 0.5, -17)
closeBtn.BackgroundColor3 = Color3.fromRGB(36, 78, 126)
closeBtn.Text = "✕"
closeBtn.TextColor3 = Color3.fromRGB(190, 224, 252)
closeBtn.Font = Enum.Font.GothamBlack
closeBtn.TextSize = 19
closeBtn.ZIndex = modalBlueHeader.ZIndex + 3
closeBtn.Parent = modalBlueHeader
addCorner(closeBtn, 8)
addBorderStroke(closeBtn, UITheme.Outline, 2.4)
attachBounceAndSFX(closeBtn)

-- Floating Top Category Tabs Sitting Above the Blue Header Bar
local topCategoryBar = Instance.new("Frame")
topCategoryBar.Name = "FloatingTopCategoryBar"
topCategoryBar.Size = UDim2.new(1, -20, 0, 40)
topCategoryBar.Position = UDim2.new(0, 6, 0, -48)
topCategoryBar.BackgroundTransparency = 1
topCategoryBar.Parent = modalFrame

local topCategoryBtns: { [string]: { Btn: TextButton, Grad: UIGradient, TextStroke: UIStroke } } = {}
local tabPages: { [string]: GuiObject } = {}
local activeTab: string? = nil

local function updateTopCategoryTabVisuals()
	for k, ui in pairs(topCategoryBtns) do
		local isAct = (k == activeTab)
		if isAct then
			ui.Btn.BackgroundColor3 = UITheme.Palettes.Gold.Top
			ui.Grad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(214, 206, 186))
			ui.Btn.TextColor3 = Color3.fromRGB(26, 32, 44)
			ui.Btn.TextStrokeTransparency = 1
			ui.TextStroke.Enabled = false
		else
			ui.Btn.BackgroundColor3 = Color3.fromRGB(64, 82, 102)
			ui.Grad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(204, 214, 226))
			ui.Btn.TextColor3 = Color3.fromRGB(244, 248, 255)
			ui.Btn.TextStrokeTransparency = 1
			ui.TextStroke.Enabled = true
		end
	end
end

do
	local topCatLayout = Instance.new("UIListLayout")
	topCatLayout.FillDirection = Enum.FillDirection.Horizontal
	topCatLayout.Padding = UDim.new(0, 4)
	topCatLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topCatLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topCatLayout.Parent = topCategoryBar

	local topCategoryDefs = {
		{ Order = 1, Key = "Drones", Label = "DRONES", Title = "DRONE SHOP" },
		{ Order = 2, Key = "DronePath", Label = "CLASS", Title = "DIEP.IO DRONE PATH" },
		{ Order = 3, Key = "PlanetValue", Label = "STATS", Title = "8-STAT ATTRIBUTES" },
		{ Order = 4, Key = "Contracts", Label = "CONTRACTS", Title = "CONTRACTS & STAR MASTERY" },
		{ Order = 5, Key = "DailyRewards", Label = "DAILY", Title = "7-DAY DAILY REWARDS" },
		{ Order = 6, Key = "Store", Label = "STORE", Title = "COSMIC STORE & GAMEPASSES" },
		{ Order = 7, Key = "PlanetSkins", Label = "SKINS", Title = "PLANET SKINS" },
		{ Order = 8, Key = "SpinWheel", Label = "SPIN", Title = "LUCKY SPIN WHEEL" },
		{ Order = 9, Key = "BoostsRewards", Label = "CODES", Title = "CODES & REWARDS" },
		{ Order = 10, Key = "WarpAscend", Label = "STATIONS", Title = "STATIONS & WARP" },
		{ Order = 11, Key = "Settings", Label = "SETTINGS", Title = "SETTINGS & CREDITS" },
	}

	for _, cDef in ipairs(topCategoryDefs) do
		local tBtn = Instance.new("TextButton")
		tBtn.LayoutOrder = cDef.Order
		tBtn.Size = UDim2.new(0, 68, 0, 34)
		tBtn.BackgroundColor3 = Color3.fromRGB(64, 82, 102)
		tBtn.Text = cDef.Label
		tBtn.TextColor3 = Color3.fromRGB(244, 248, 255)
		tBtn.Font = Enum.Font.GothamBlack
		tBtn.TextSize = 10
		tBtn.Parent = topCategoryBar
		addCorner(tBtn, 10)
		addBorderStroke(tBtn, UITheme.Outline, 3.0)
		local txtStroke = addTextStroke(tBtn, 1.5, UITheme.Outline)

		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(204, 214, 226))
		grad.Parent = tBtn

		topCategoryBtns[cDef.Key] = { Btn = tBtn, Grad = grad, TextStroke = txtStroke }
		tBtn.MouseButton1Click:Connect(function()
			toggleTab(cDef.Key, cDef.Title)
		end)
	end
end

local function createTabPage(name: string): ScrollingFrame
	local page = Instance.new("ScrollingFrame")
	page.Name = name .. "Page"
	page.Size = UDim2.new(1, -16, 1, -50)
	page.Position = UDim2.new(0, 8, 0, 42)
	page.BackgroundColor3 = UITheme.InsetBg
	page.BackgroundTransparency = 0.25
	page.BorderSizePixel = 0
	page.ScrollBarThickness = 6
	page.Visible = false
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y
	page.CanvasSize = UDim2.new(0, 0, 0, 0)
	page.Parent = modalInnerSky
	addCorner(page, 12)
	tabPages[name] = page
	return page
end

local planetValuePage = createTabPage("PlanetValue")
local warpAscendPage = createTabPage("WarpAscend")
local boostsRewardsPage = createTabPage("BoostsRewards")
local dronePathPage = createTabPage("DronePath")

-- Drones Page uses a Full Master-Detail Split Frame (Left 62% Rarity Card Grid + Right 38% Circular 3D Spotlight Inspector!)
local dronesPage = Instance.new("Frame")
dronesPage.Name = "DronesMasterDetailPage"
dronesPage.Size = UDim2.new(1, -16, 1, -50)
dronesPage.Position = UDim2.new(0, 8, 0, 42)
dronesPage.BackgroundTransparency = 1
dronesPage.Visible = false
dronesPage.Parent = modalInnerSky
tabPages["Drones"] = dronesPage

toggleTab = function(tabKey: string, titleText: string)
	playSFX(sfxClick, 0.28)
	if modalFrame.Visible and activeTab == tabKey then
		modalFrame.Visible = false
		activeTab = nil
		if updateDiepEvoBanner then
			updateDiepEvoBanner()
		end
		if diepHUD.RefreshProgressionHUD then
			diepHUD.RefreshProgressionHUD()
		end
		return
	end
	activeTab = tabKey
	modalTitleLabel.Text = titleText
	for k, page in pairs(tabPages) do
		page.Visible = (k == tabKey)
	end
	updateTopCategoryTabVisuals()
	modalFrame.Visible = true
	if diepHUD.RefreshContractsAndMastery then
		diepHUD.RefreshContractsAndMastery()
	end
	if diepHUD.RefreshDailyAndStore then
		diepHUD.RefreshDailyAndStore()
	end
	if updateDiepEvoBanner then
		updateDiepEvoBanner()
	end
	if diepHUD.RefreshProgressionHUD then
		diepHUD.RefreshProgressionHUD()
	end
end

closeBtn.MouseButton1Click:Connect(function()
	playSFX(sfxClick, 0.28)
	modalFrame.Visible = false
	activeTab = nil
	if updateDiepEvoBanner then
		updateDiepEvoBanner()
	end
	if diepHUD.RefreshProgressionHUD then
		diepHUD.RefreshProgressionHUD()
	end
end)

-- BUILD PLANET SKINS PAGE (`PlanetSkins`), LUCKY SPIN WHEEL (`SpinWheel`) & SETTINGS (`Settings`) IN ISOLATED SCOPES
do
	-- A) PLANET SKINS PICKER PAGE (9 Imported Planet Models!)
	local planetSkinsPage = createTabPage("PlanetSkins")
	local skinsGrid = Instance.new("UIGridLayout")
	skinsGrid.CellSize = UDim2.new(0, 258, 0, 192)
	skinsGrid.CellPadding = UDim2.new(0, 12, 0, 12)
	skinsGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	skinsGrid.SortOrder = Enum.SortOrder.LayoutOrder
	skinsGrid.Parent = planetSkinsPage

	local skinsPad = Instance.new("UIPadding")
	skinsPad.PaddingTop = UDim.new(0, 10)
	skinsPad.PaddingBottom = UDim.new(0, 12)
	skinsPad.Parent = planetSkinsPage

	diepHUD.SkinEquipBtns = {}
	for idx, skinId in ipairs(PlanetConfig.PlanetTypeOrder) do
		local skinDef = PlanetConfig.PlanetTypes[skinId]
		if skinDef then
			local card = Instance.new("Frame")
			card.LayoutOrder = idx
			card.BackgroundColor3 = Color3.fromRGB(22, 32, 60)
			card.Parent = planetSkinsPage
			addCorner(card, 14)
			addBorderStroke(card, skinDef.ThemeColor or Color3.fromRGB(90, 175, 255), 2.2)

			local vp = Instance.new("ViewportFrame")
			vp.Size = UDim2.new(1, -16, 0, 88)
			vp.Position = UDim2.new(0, 8, 0, 8)
			vp.BackgroundColor3 = Color3.fromRGB(10, 16, 34)
			vp.BorderSizePixel = 0
			vp.Ambient = Color3.fromRGB(185, 200, 225)
			vp.LightColor = Color3.fromRGB(255, 250, 240)
			vp.LightDirection = Vector3.new(-0.5, -0.7, -0.5)
			vp.Parent = card
			addCorner(vp, 10)

			local cam = Instance.new("Camera")
			cam.CFrame = CFrame.lookAt(Vector3.new(0, 3.4, 20.5), Vector3.zero)
			cam.Parent = vp
			vp.CurrentCamera = cam

			local okBuild, previewModel = pcall(function()
				return PlanetGenerator.BuildPlanetModel(skinDef.Name, {
					Biome = skinId,
					PlanetType = skinId,
					CoreShape = "RoundSphere",
					SurfaceFeature = "Forests",
					RingStyle = "None",
					MoonStyle = "None",
					Colors = skinDef.DefaultColors,
				}, nil, nil, 0.46, true, 2)
			end)
			if okBuild and previewModel then
				previewModel:PivotTo(CFrame.Angles(0, math.rad(25), math.rad(8)))
				previewModel.Parent = vp
			end

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(1, -16, 0, 22)
			nameLbl.Position = UDim2.new(0, 8, 0, 100)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Text = string.upper(skinDef.Name)
			nameLbl.TextColor3 = skinDef.ThemeColor or Color3.fromRGB(255, 255, 255)
			nameLbl.Font = Enum.Font.GothamBlack
			nameLbl.TextSize = 14
			nameLbl.Parent = card
			addTextStroke(nameLbl, 1.5, UITheme.Outline)

			local tagLbl = Instance.new("TextLabel")
			tagLbl.Size = UDim2.new(1, -16, 0, 22)
			tagLbl.Position = UDim2.new(0, 8, 0, 121)
			tagLbl.BackgroundTransparency = 1
			tagLbl.Text = skinDef.Tagline or ""
			tagLbl.TextColor3 = Color3.fromRGB(205, 220, 242)
			tagLbl.Font = Enum.Font.GothamBold
			tagLbl.TextSize = 10
			tagLbl.TextWrapped = true
			tagLbl.Parent = card

			local eqBtn = Instance.new("TextButton")
			eqBtn.Size = UDim2.new(1, -20, 0, 34)
			eqBtn.Position = UDim2.new(0, 10, 1, -42)
			eqBtn.Text = "EQUIP SKIN"
			eqBtn.Font = Enum.Font.GothamBlack
			eqBtn.TextSize = 12
			eqBtn.Parent = card
			UITheme.StyleBevelButton(eqBtn, "Teal", 9)

			eqBtn.MouseButton1Click:Connect(function()
				playSFX(sfxBuy, 0.35)
				diepHUD.SelectPlanetSkin:FireServer(skinId)
			end)
			diepHUD.SkinEquipBtns[skinId] = eqBtn
		end
	end

	-- B) LUCKY SPIN WHEEL PAGE (`SpinWheel`)
	local spinWheelPage = createTabPage("SpinWheel")
	local spinLayout = Instance.new("UIListLayout")
	spinLayout.Padding = UDim.new(0, 12)
	spinLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	spinLayout.SortOrder = Enum.SortOrder.LayoutOrder
	spinLayout.Parent = spinWheelPage

	local spinPad = Instance.new("UIPadding")
	spinPad.PaddingTop = UDim.new(0, 10)
	spinPad.PaddingBottom = UDim.new(0, 12)
	spinPad.Parent = spinWheelPage

	local spinBanner = Instance.new("Frame")
	spinBanner.LayoutOrder = 1
	spinBanner.Size = UDim2.new(1, -20, 0, 48)
	spinBanner.BackgroundColor3 = Color3.fromRGB(20, 32, 62)
	spinBanner.Parent = spinWheelPage
	addCorner(spinBanner, 12)
	addBorderStroke(spinBanner, Color3.fromRGB(255, 210, 75), 2.2)

	local spinStatusLbl = Instance.new("TextLabel")
	spinStatusLbl.Size = UDim2.fromScale(1, 1)
	spinStatusLbl.BackgroundTransparency = 1
	spinStatusLbl.Text = "🎡 FREE SPINS READY: 1  |  NEXT FREE SPIN: READY!"
	spinStatusLbl.TextColor3 = Color3.fromRGB(255, 232, 105)
	spinStatusLbl.Font = Enum.Font.GothamBlack
	spinStatusLbl.TextSize = 15
	spinStatusLbl.Parent = spinBanner
	addTextStroke(spinStatusLbl, 1.6, UITheme.Outline)
	diepHUD.SpinStatusLbl = spinStatusLbl

	local wheelGridHost = Instance.new("Frame")
	wheelGridHost.LayoutOrder = 2
	wheelGridHost.Size = UDim2.new(1, -20, 0, 232)
	wheelGridHost.BackgroundTransparency = 1
	wheelGridHost.Parent = spinWheelPage

	local wheelGrid = Instance.new("UIGridLayout")
	wheelGrid.CellSize = UDim2.new(0, 194, 0, 108)
	wheelGrid.CellPadding = UDim2.new(0, 10, 0, 10)
	wheelGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	wheelGrid.SortOrder = Enum.SortOrder.LayoutOrder
	wheelGrid.Parent = wheelGridHost

	local prizes = PlanetConfig.SpinWheelPrizes or {}
	local totalW = 0
	for _, pr in ipairs(prizes) do
		totalW += (pr.Weight or 10)
	end
	diepHUD.SpinPrizeCards = {}
	for i, pr in ipairs(prizes) do
		local tile = Instance.new("Frame")
		tile.LayoutOrder = i
		tile.BackgroundColor3 = Color3.fromRGB(22, 34, 68)
		tile.Parent = wheelGridHost
		addCorner(tile, 12)
		local pStroke = addBorderStroke(tile, pr.Color or Color3.fromRGB(95, 195, 255), 2.4)

		local pct = (pr.Weight or 10) / math.max(1, totalW) * 100
		local pctLbl = Instance.new("TextLabel")
		pctLbl.Size = UDim2.new(1, -12, 0, 20)
		pctLbl.Position = UDim2.new(0, 6, 0, 6)
		pctLbl.BackgroundTransparency = 1
		pctLbl.Text = string.format("SLICE #%d  •  %.0f%% ODDS", i, pct)
		pctLbl.TextColor3 = Color3.fromRGB(180, 205, 235)
		pctLbl.Font = Enum.Font.GothamBold
		pctLbl.TextSize = 10
		pctLbl.Parent = tile

		local shortLbl = Instance.new("TextLabel")
		shortLbl.Size = UDim2.new(1, -12, 0, 32)
		shortLbl.Position = UDim2.new(0, 6, 0, 28)
		shortLbl.BackgroundTransparency = 1
		shortLbl.Text = pr.ShortLabel or pr.Label
		shortLbl.TextColor3 = pr.Color or Color3.fromRGB(255, 255, 255)
		shortLbl.Font = Enum.Font.GothamBlack
		shortLbl.TextSize = 17
		shortLbl.Parent = tile
		addTextStroke(shortLbl, 1.6, UITheme.Outline)

		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(1, -12, 0, 34)
		descLbl.Position = UDim2.new(0, 6, 0, 64)
		descLbl.BackgroundTransparency = 1
		descLbl.Text = pr.Label or ""
		descLbl.TextColor3 = Color3.fromRGB(235, 245, 255)
		descLbl.Font = Enum.Font.GothamBold
		descLbl.TextSize = 11
		descLbl.TextWrapped = true
		descLbl.Parent = tile

		diepHUD.SpinPrizeCards[i] = { Frame = tile, Stroke = pStroke, BaseColor = pr.Color or Color3.fromRGB(95, 195, 255) }
	end

	local spinBtnRow = Instance.new("Frame")
	spinBtnRow.LayoutOrder = 3
	spinBtnRow.Size = UDim2.new(1, -20, 0, 54)
	spinBtnRow.BackgroundTransparency = 1
	spinBtnRow.Parent = spinWheelPage

	local spinFreeBtn = Instance.new("TextButton")
	spinFreeBtn.Size = UDim2.new(0.49, -6, 1, 0)
	spinFreeBtn.Position = UDim2.new(0, 0, 0, 0)
	spinFreeBtn.Text = "🎡 FREE SPIN (1 READY)"
	spinFreeBtn.Font = Enum.Font.GothamBlack
	spinFreeBtn.TextSize = 16
	spinFreeBtn.Parent = spinBtnRow
	UITheme.StyleBevelButton(spinFreeBtn, "Gold", 12)
	diepHUD.SpinFreeBtn = spinFreeBtn

	local spinGemsBtn = Instance.new("TextButton")
	spinGemsBtn.Size = UDim2.new(0.49, -6, 1, 0)
	spinGemsBtn.Position = UDim2.new(0.51, 6, 0, 0)
	spinGemsBtn.Text = string.format("💎 GEM SPIN (%d GEMS)", PlanetConfig.SpinCostGems or 75)
	spinGemsBtn.Font = Enum.Font.GothamBlack
	spinGemsBtn.TextSize = 16
	spinGemsBtn.Parent = spinBtnRow
	UITheme.StyleBevelButton(spinGemsBtn, "Teal", 12)
	diepHUD.SpinGemsBtn = spinGemsBtn

	local isSpinningRoulette = false
	spinFreeBtn.MouseButton1Click:Connect(function()
		if isSpinningRoulette then
			return
		end
		playSFX(sfxClick, 0.35)
		diepHUD.SpinWheel:FireServer("Free")
	end)
	spinGemsBtn.MouseButton1Click:Connect(function()
		if isSpinningRoulette then
			return
		end
		playSFX(sfxClick, 0.35)
		diepHUD.SpinWheel:FireServer("ForceGems")
	end)

	diepHUD.SpinResult.OnClientEvent:Connect(function(chosenIdx: number, chosenPrize: any)
		task.spawn(function()
			isSpinningRoulette = true
			local count = math.max(1, #diepHUD.SpinPrizeCards)
			for step = 1, (count * 2 + chosenIdx) do
				local hi = ((step - 1) % count) + 1
				for idx, cardInfo in ipairs(diepHUD.SpinPrizeCards) do
					if idx == hi then
						cardInfo.Stroke.Color = Color3.fromRGB(255, 255, 255)
						cardInfo.Stroke.Thickness = 4.2
						cardInfo.Frame.BackgroundColor3 = Color3.fromRGB(48, 72, 130)
					else
						cardInfo.Stroke.Color = cardInfo.BaseColor
						cardInfo.Stroke.Thickness = 2.2
						cardInfo.Frame.BackgroundColor3 = Color3.fromRGB(22, 34, 68)
					end
				end
				playSFX(sfxHover, 0.16, 1.0 + step * 0.02)
				task.wait(0.055 + (step * 0.004))
			end
			playSFX(sfxEvolve, 0.45)
			if chosenPrize and chosenPrize.Label then
				showToast("🎡 SPIN WON: " .. tostring(chosenPrize.Label) .. "!", chosenPrize.Color or Color3.fromRGB(255, 232, 95))
			end
			isSpinningRoulette = false
		end)
	end)

	-- C) SETTINGS & CREDITS PAGE (`Settings`)
	local settingsPage = createTabPage("Settings")
	local setList = Instance.new("UIListLayout")
	setList.Padding = UDim.new(0, 10)
	setList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	setList.SortOrder = Enum.SortOrder.LayoutOrder
	setList.Parent = settingsPage

	local setPad = Instance.new("UIPadding")
	setPad.PaddingTop = UDim.new(0, 10)
	setPad.PaddingBottom = UDim.new(0, 12)
	setPad.Parent = settingsPage

	local function makeSettingPillToggle(orderIdx: number, titleText: string, initialOn: boolean, onToggle: (isOn: boolean) -> ())
		local row = Instance.new("Frame")
		row.LayoutOrder = orderIdx
		row.Size = UDim2.new(1, -24, 0, 50)
		row.BackgroundColor3 = Color3.fromRGB(22, 32, 60)
		row.Parent = settingsPage
		addCorner(row, 10)
		addBorderStroke(row, UITheme.Outline, 2.2)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -160, 1, 0)
		lbl.Position = UDim2.new(0, 14, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = titleText
		lbl.TextColor3 = Color3.fromRGB(244, 248, 255)
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 14
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row
		addTextStroke(lbl, 1.5, UITheme.Outline)

		local isOn = initialOn
		local toggleBtn = Instance.new("TextButton")
		toggleBtn.Size = UDim2.new(0, 128, 0, 34)
		toggleBtn.Position = UDim2.new(1, -138, 0.5, -17)
		toggleBtn.Text = isOn and "ON ✓" or "OFF ✕"
		toggleBtn.Font = Enum.Font.GothamBlack
		toggleBtn.TextSize = 13
		toggleBtn.Parent = row
		UITheme.StyleBevelButton(toggleBtn, isOn and "Teal" or "Pink", 9)

		toggleBtn.MouseButton1Click:Connect(function()
			isOn = not isOn
			toggleBtn.Text = isOn and "ON ✓" or "OFF ✕"
			UITheme.StyleBevelButton(toggleBtn, isOn and "Teal" or "Pink", 9)
			onToggle(isOn)
			playSFX(sfxClick, 0.25)
		end)
	end

	local function makeSettingCycleRow(orderIdx: number, titleText: string, options: { { Label: string, Apply: () -> () } }, defaultIndex: number)
		local row = Instance.new("Frame")
		row.LayoutOrder = orderIdx
		row.Size = UDim2.new(1, -24, 0, 54)
		row.BackgroundColor3 = Color3.fromRGB(22, 32, 60)
		row.Parent = settingsPage
		addCorner(row, 10)
		addBorderStroke(row, UITheme.Outline, 2.2)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.45, 0, 1, 0)
		lbl.Position = UDim2.new(0, 14, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = titleText
		lbl.TextColor3 = Color3.fromRGB(244, 248, 255)
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 14
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row
		addTextStroke(lbl, 1.5, UITheme.Outline)

		local idx = defaultIndex
		local cycleBtn = Instance.new("TextButton")
		cycleBtn.Size = UDim2.new(0.5, -18, 0, 36)
		cycleBtn.Position = UDim2.new(0.5, 4, 0.5, -18)
		cycleBtn.Text = options[idx].Label
		cycleBtn.Font = Enum.Font.GothamBlack
		cycleBtn.TextSize = 12
		cycleBtn.Parent = row
		UITheme.StyleBevelButton(cycleBtn, "Gold", 9)

		cycleBtn.MouseButton1Click:Connect(function()
			idx = (idx % #options) + 1
			cycleBtn.Text = options[idx].Label
			options[idx].Apply()
			playSFX(sfxClick, 0.25)
		end)
	end

	makeSettingPillToggle(1, "SOUND EFFECTS (SFX)", true, function(isOn)
		userSettings.SfxVolume = isOn and 0.75 or 0.0
	end)
	makeSettingPillToggle(2, "COSMIC AMBIENT MUSIC", true, function(isOn)
		userSettings.MusicVolume = isOn and 0.55 or 0.0
		if not isOn then
			sfxAmbientLoop.Volume = 0
		end
	end)
	makeSettingPillToggle(3, "THRUSTER AUDIO HUM", true, function(isOn)
		userSettings.ThrusterHum = isOn and 0.5 or 0.0
		if not isOn then
			sfxThrusterLoop.Volume = 0
		end
	end)
	makeSettingPillToggle(4, "CAMERA IMPACT SHAKE", true, function(isOn)
		userSettings.ScreenShake = isOn
	end)
	makeSettingPillToggle(5, "SPACE SHAPE NAMEPLATES", true, function(isOn)
		userSettings.ShowCollectibleIcons = isOn
		local nodes = Workspace:FindFirstChild("CosmicEnvironment") and Workspace.CosmicEnvironment:FindFirstChild("CosmicResourceNodes")
		if nodes then
			for _, d in ipairs(nodes:GetDescendants()) do
				if d:IsA("BillboardGui") and d.Name == "CollectibleIconGui" then
					d.Enabled = isOn
				end
			end
		end
	end)
	makeSettingCycleRow(6, "STARFIELD DENSITY:", {
		{ Label = "HIGH (220 STARS)", Apply = function() userSettings.StarDensity = 220 end },
		{ Label = "ULTRA (240 STARS)", Apply = function() userSettings.StarDensity = 240 end },
		{ Label = "STANDARD (120 STARS)", Apply = function() userSettings.StarDensity = 120 end },
	}, 1)
	makeSettingCycleRow(7, "CAMERA FOV:", {
		{ Label = "70° STANDARD", Apply = function() userSettings.BaseFOV = 70 end },
		{ Label = "78° WIDE COSMIC", Apply = function() userSettings.BaseFOV = 78 end },
		{ Label = "64° CINEMATIC", Apply = function() userSettings.BaseFOV = 64 end },
	}, 1)

	local replayRow = Instance.new("Frame")
	replayRow.LayoutOrder = 8
	replayRow.Size = UDim2.new(1, -24, 0, 50)
	replayRow.BackgroundColor3 = Color3.fromRGB(22, 32, 60)
	replayRow.Parent = settingsPage
	addCorner(replayRow, 10)
	addBorderStroke(replayRow, UITheme.Outline, 2.2)

	local replayLbl = Instance.new("TextLabel")
	replayLbl.Size = UDim2.new(1, -180, 1, 0)
	replayLbl.Position = UDim2.new(0, 14, 0, 0)
	replayLbl.BackgroundTransparency = 1
	replayLbl.Text = "INTERACTIVE ACADEMY TUTORIAL"
	replayLbl.TextColor3 = Color3.fromRGB(244, 248, 255)
	replayLbl.Font = Enum.Font.GothamBlack
	replayLbl.TextSize = 14
	replayLbl.TextXAlignment = Enum.TextXAlignment.Left
	replayLbl.Parent = replayRow
	addTextStroke(replayLbl, 1.5, UITheme.Outline)

	local replayBtn = Instance.new("TextButton")
	replayBtn.Size = UDim2.new(0, 152, 0, 34)
	replayBtn.Position = UDim2.new(1, -162, 0.5, -17)
	replayBtn.Text = "📘 REPLAY GUIDE"
	replayBtn.Font = Enum.Font.GothamBlack
	replayBtn.TextSize = 12
	replayBtn.Parent = replayRow
	UITheme.StyleBevelButton(replayBtn, "Ice", 9)
	replayBtn.MouseButton1Click:Connect(function()
		playSFX(sfxClick, 0.25)
		diepHUD.SentBoostTutorial = false
		diepHUD.TutorialAction:FireServer("Restart")
		modalFrame.Visible = false
		activeTab = nil
	end)

	local creditsCard = Instance.new("Frame")
	creditsCard.LayoutOrder = 9
	creditsCard.Size = UDim2.new(1, -24, 0, 62)
	creditsCard.BackgroundColor3 = Color3.fromRGB(16, 24, 48)
	creditsCard.Parent = settingsPage
	addCorner(creditsCard, 10)
	addBorderStroke(creditsCard, Color3.fromRGB(95, 165, 255), 1.8)

	local creditsLbl = Instance.new("TextLabel")
	creditsLbl.Size = UDim2.new(1, -20, 1, -8)
	creditsLbl.Position = UDim2.new(0, 10, 0, 4)
	creditsLbl.BackgroundTransparency = 1
	creditsLbl.Text = "ATTRIBUTION & CREDITS: This project contains free 3D models from Poly Pizza licensed under CC-BY 3.0. Inspired by classic Diep.io cosmic tank combat."
	creditsLbl.TextColor3 = Color3.fromRGB(190, 222, 255)
	creditsLbl.Font = Enum.Font.GothamBold
	creditsLbl.TextSize = 12
	creditsLbl.TextWrapped = true
	creditsLbl.Parent = creditsCard
end

-- D) GALACTIC CONTRACTS & PERMANENT STAR MASTERY PAGE (`Contracts`)
do
	local contractsPage = createTabPage("Contracts")
	local cLayout = Instance.new("UIListLayout")
	cLayout.Padding = UDim.new(0, 10)
	cLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	cLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cLayout.Parent = contractsPage

	local cPad = Instance.new("UIPadding")
	cPad.PaddingTop = UDim.new(0, 10)
	cPad.PaddingBottom = UDim.new(0, 14)
	cPad.Parent = contractsPage

	local secHdr1 = Instance.new("TextLabel")
	secHdr1.LayoutOrder = 1
	secHdr1.Size = UDim2.new(1, -24, 0, 24)
	secHdr1.BackgroundTransparency = 1
	secHdr1.Text = "🎯 ACTIVE GALACTIC CONTRACTS (CLAIM FOR INSTANT XP, MINERALS & GEMS!)"
	secHdr1.TextColor3 = Color3.fromRGB(255, 220, 92)
	secHdr1.Font = Enum.Font.GothamBlack
	secHdr1.TextSize = 14
	secHdr1.TextXAlignment = Enum.TextXAlignment.Left
	secHdr1.Parent = contractsPage
	addTextStroke(secHdr1, 1.5, UITheme.Outline)

	local contractRowHolder = Instance.new("Frame")
	contractRowHolder.LayoutOrder = 2
	contractRowHolder.Size = UDim2.new(1, -24, 0, 168)
	contractRowHolder.BackgroundTransparency = 1
	contractRowHolder.Parent = contractsPage

	local crGrid = Instance.new("UIGridLayout")
	crGrid.CellSize = UDim2.new(0, 256, 0, 164)
	crGrid.CellPadding = UDim2.new(0, 10, 0, 8)
	crGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	crGrid.Parent = contractRowHolder

	local contractUIList: { any } = {}
	for slot = 1, 3 do
		local card = Instance.new("Frame")
		card.BackgroundColor3 = Color3.fromRGB(16, 26, 52)
		card.Parent = contractRowHolder
		addCorner(card, 12)
		local cStroke = addBorderStroke(card, Color3.fromRGB(95, 165, 255), 2.2)

		local tierBadge = Instance.new("TextLabel")
		tierBadge.Size = UDim2.new(0, 74, 0, 18)
		tierBadge.Position = UDim2.new(0, 10, 0, 8)
		tierBadge.BackgroundColor3 = Color3.fromRGB(36, 58, 104)
		tierBadge.Text = "BRONZE"
		tierBadge.TextColor3 = Color3.fromRGB(255, 225, 110)
		tierBadge.Font = Enum.Font.GothamBlack
		tierBadge.TextSize = 10
		tierBadge.Parent = card
		addCorner(tierBadge, 6)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, -20, 0, 20)
		titleLbl.Position = UDim2.new(0, 10, 0, 28)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Text = "Loading Contract..."
		titleLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		titleLbl.Font = Enum.Font.GothamBlack
		titleLbl.TextSize = 13
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.Parent = card
		addTextStroke(titleLbl, 1.4, UITheme.Outline)

		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(1, -20, 0, 32)
		descLbl.Position = UDim2.new(0, 10, 0, 48)
		descLbl.BackgroundTransparency = 1
		descLbl.Text = ""
		descLbl.TextColor3 = Color3.fromRGB(190, 214, 245)
		descLbl.Font = Enum.Font.GothamMedium
		descLbl.TextSize = 10
		descLbl.TextWrapped = true
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.Parent = card

		local barTrack = Instance.new("Frame")
		barTrack.Size = UDim2.new(1, -20, 0, 16)
		barTrack.Position = UDim2.new(0, 10, 0, 84)
		barTrack.BackgroundColor3 = UITheme.InsetBg
		barTrack.Parent = card
		addCorner(barTrack, 6)

		local barFill = Instance.new("Frame")
		barFill.Size = UDim2.fromScale(0, 1)
		barFill.BackgroundColor3 = Color3.fromRGB(56, 215, 255)
		barFill.Parent = barTrack
		addCorner(barFill, 6)

		local barLbl = Instance.new("TextLabel")
		barLbl.Size = UDim2.fromScale(1, 1)
		barLbl.BackgroundTransparency = 1
		barLbl.Text = "0 / 0"
		barLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		barLbl.Font = Enum.Font.GothamBlack
		barLbl.TextSize = 10
		barLbl.ZIndex = 2
		barLbl.Parent = barTrack

		local rewLbl = Instance.new("TextLabel")
		rewLbl.Size = UDim2.new(1, -20, 0, 16)
		rewLbl.Position = UDim2.new(0, 10, 0, 104)
		rewLbl.BackgroundTransparency = 1
		rewLbl.Text = ""
		rewLbl.TextColor3 = Color3.fromRGB(115, 248, 175)
		rewLbl.Font = Enum.Font.GothamBold
		rewLbl.TextSize = 10
		rewLbl.TextXAlignment = Enum.TextXAlignment.Left
		rewLbl.Parent = card

		local claimBtn = Instance.new("TextButton")
		claimBtn.Size = UDim2.new(1, -20, 0, 32)
		claimBtn.Position = UDim2.new(0, 10, 1, -40)
		claimBtn.Text = "IN PROGRESS"
		claimBtn.Font = Enum.Font.GothamBlack
		claimBtn.TextSize = 12
		claimBtn.Parent = card
		UITheme.StyleBevelButton(claimBtn, "Slate", 9)

		local slotCopy = slot
		claimBtn.MouseButton1Click:Connect(function()
			diepHUD.PlayAudio("UIClick")
			diepHUD.ClaimContract:FireServer(slotCopy)
		end)

		contractUIList[slot] = {
			Stroke = cStroke,
			Tier = tierBadge,
			Title = titleLbl,
			Desc = descLbl,
			Fill = barFill,
			BarText = barLbl,
			Reward = rewLbl,
			Btn = claimBtn,
		}
	end

	local secHdr2 = Instance.new("TextLabel")
	secHdr2.LayoutOrder = 3
	secHdr2.Size = UDim2.new(1, -24, 0, 24)
	secHdr2.BackgroundTransparency = 1
	secHdr2.Text = "⭐ PERMANENT STAR MASTERY (KEEP THESE UPGRADES FOREVER ACROSS RUNS!)"
	secHdr2.TextColor3 = Color3.fromRGB(92, 232, 255)
	secHdr2.Font = Enum.Font.GothamBlack
	secHdr2.TextSize = 14
	secHdr2.TextXAlignment = Enum.TextXAlignment.Left
	secHdr2.Parent = contractsPage
	addTextStroke(secHdr2, 1.5, UITheme.Outline)

	local masteryHolder = Instance.new("Frame")
	masteryHolder.LayoutOrder = 4
	masteryHolder.Size = UDim2.new(1, -24, 0, 240)
	masteryHolder.BackgroundTransparency = 1
	masteryHolder.Parent = contractsPage

	local mGrid = Instance.new("UIGridLayout")
	mGrid.CellSize = UDim2.new(0, 386, 0, 110)
	mGrid.CellPadding = UDim2.new(0, 10, 0, 10)
	mGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	mGrid.Parent = masteryHolder

	local masteryUIList: { [string]: any } = {}
	for _, mId in ipairs(PlanetConfig.StarMasteryOrder or {}) do
		local spec = PlanetConfig.StarMasteryUpgrades[mId]
		if spec then
			local col = Color3.fromRGB(spec.Color[1], spec.Color[2], spec.Color[3])
			local mCard = Instance.new("Frame")
			mCard.BackgroundColor3 = Color3.fromRGB(16, 26, 52)
			mCard.Parent = masteryHolder
			addCorner(mCard, 12)
			addBorderStroke(mCard, col, 2.0)

			local mTitle = Instance.new("TextLabel")
			mTitle.Size = UDim2.new(1, -110, 0, 22)
			mTitle.Position = UDim2.new(0, 12, 0, 8)
			mTitle.BackgroundTransparency = 1
			mTitle.Text = "⭐ " .. spec.Name
			mTitle.TextColor3 = col
			mTitle.Font = Enum.Font.GothamBlack
			mTitle.TextSize = 14
			mTitle.TextXAlignment = Enum.TextXAlignment.Left
			mTitle.Parent = mCard
			addTextStroke(mTitle, 1.4, UITheme.Outline)

			local mLv = Instance.new("TextLabel")
			mLv.Size = UDim2.new(0, 96, 0, 22)
			mLv.Position = UDim2.new(1, -106, 0, 8)
			mLv.BackgroundTransparency = 1
			mLv.Text = "Lv.0 / 10"
			mLv.TextColor3 = Color3.fromRGB(255, 226, 95)
			mLv.Font = Enum.Font.GothamBlack
			mLv.TextSize = 12
			mLv.TextXAlignment = Enum.TextXAlignment.Right
			mLv.Parent = mCard

			local mDesc = Instance.new("TextLabel")
			mDesc.Size = UDim2.new(1, -24, 0, 30)
			mDesc.Position = UDim2.new(0, 12, 0, 32)
			mDesc.BackgroundTransparency = 1
			mDesc.Text = spec.Desc .. " (" .. spec.BonusPerLevelText .. ")"
			mDesc.TextColor3 = Color3.fromRGB(198, 218, 245)
			mDesc.Font = Enum.Font.GothamMedium
			mDesc.TextSize = 10
			mDesc.TextWrapped = true
			mDesc.TextXAlignment = Enum.TextXAlignment.Left
			mDesc.Parent = mCard

			local mBuy = Instance.new("TextButton")
			mBuy.Size = UDim2.new(1, -24, 0, 34)
			mBuy.Position = UDim2.new(0, 12, 1, -42)
			mBuy.Text = "UPGRADE"
			mBuy.Font = Enum.Font.GothamBlack
			mBuy.TextSize = 11
			mBuy.Parent = mCard
			UITheme.StyleBevelButton(mBuy, "Gold", 9)

			local idCopy = mId
			mBuy.MouseButton1Click:Connect(function()
				diepHUD.PlayAudio("UIClick")
				diepHUD.BuyMastery:FireServer(idCopy)
			end)

			masteryUIList[mId] = { Lvl = mLv, Btn = mBuy }
		end
	end

	diepHUD.RefreshContractsAndMastery = function()
		local contracts = currentState.Contracts or {}
		local tierColors: { [string]: Color3 } = {
			BRONZE = Color3.fromRGB(225, 165, 92),
			SILVER = Color3.fromRGB(130, 215, 255),
			GOLD = Color3.fromRGB(255, 212, 68),
		}
		for slot = 1, 3 do
			local c = contracts[slot]
			local ui = contractUIList[slot]
			if c and ui then
				local tc = tierColors[c.Tier or "BRONZE"] or Color3.fromRGB(95, 165, 255)
				ui.Stroke.Color = c.Completed and Color3.fromRGB(78, 245, 155) or tc
				ui.Tier.Text = c.Tier or "CONTRACT"
				ui.Tier.TextColor3 = tc
				ui.Title.Text = c.Title or "Mission"
				ui.Desc.Text = c.Desc or ""
				local prog = tonumber(c.Progress) or 0
				local goal = math.max(1, tonumber(c.Goal) or 1)
				ui.Fill.Size = UDim2.fromScale(math.clamp(prog / goal, 0, 1), 1)
				ui.Fill.BackgroundColor3 = c.Completed and Color3.fromRGB(72, 238, 138) or Color3.fromRGB(56, 215, 255)
				ui.BarText.Text = string.format("%s / %s", PlanetConfig.FormatNumber(prog), PlanetConfig.FormatNumber(goal))
				ui.Reward.Text = string.format("+%d XP • +%d Ore • +%d 💎", c.RewardXP or 0, c.RewardMinerals or 0, c.RewardGems or 0)
				if c.Completed then
					ui.Btn.Text = "✨ CLAIM REWARD!"
					UITheme.StyleBevelButton(ui.Btn, "Teal", 9)
				else
					ui.Btn.Text = string.format("PROGRESS %d%%", math.floor(math.clamp(prog / goal, 0, 1) * 100))
					UITheme.StyleBevelButton(ui.Btn, "Slate", 9)
				end
			end
		end

		local sm = currentState.StarMastery or {}
		local gems = currentState.Gems or 0
		local mins = (currentState.Resources and currentState.Resources.Minerals) or 0
		for _, mId in ipairs(PlanetConfig.StarMasteryOrder or {}) do
			local spec = PlanetConfig.StarMasteryUpgrades[mId]
			local ui = masteryUIList[mId]
			if spec and ui then
				local curLv = tonumber(sm[mId]) or 0
				local maxLv = spec.MaxLevel or 10
				local pct = math.floor(curLv * spec.BonusPerLevel * 100 + 0.5)
				ui.Lvl.Text = string.format("Lv.%d/%d (+%d%%)", curLv, maxLv, pct)
				if curLv >= maxLv then
					ui.Btn.Text = "✓ MAX LEVEL ACHIEVED"
					UITheme.StyleBevelButton(ui.Btn, "Teal", 9)
				else
					local mult = math.pow(1.48, math.max(0, curLv))
					local gemCost = math.floor(spec.BaseGems * mult + 0.5)
					local minCost = math.floor(spec.BaseMinerals * mult + 0.5)
					local canAfford = (gems >= gemCost) and (mins >= minCost)
					ui.Btn.Text = string.format("UPGRADE (%s💎 + %s Ore)", PlanetConfig.FormatNumber(gemCost), PlanetConfig.FormatNumber(minCost))
					UITheme.StyleBevelButton(ui.Btn, canAfford and "Gold" or "Slate", 9)
				end
			end
		end
	end
end

-- BUILD 7-DAY DAILY LOGIN CALENDAR & COSMIC STORE / GAMEPASS TABS
do
	local dailyPage = createTabPage("DailyRewards")
	local dPad = Instance.new("UIPadding")
	dPad.PaddingTop = UDim.new(0, 8)
	dPad.PaddingBottom = UDim.new(0, 12)
	dPad.PaddingLeft = UDim.new(0, 8)
	dPad.PaddingRight = UDim.new(0, 8)
	dPad.Parent = dailyPage

	local dList = Instance.new("UIListLayout")
	dList.Padding = UDim.new(0, 10)
	dList.SortOrder = Enum.SortOrder.LayoutOrder
	dList.Parent = dailyPage

	local dailyHdrCard = Instance.new("Frame")
	dailyHdrCard.LayoutOrder = 1
	dailyHdrCard.Size = UDim2.new(1, -6, 0, 68)
	dailyHdrCard.Parent = dailyPage
	UITheme.StyleSlatePanel(dailyHdrCard, 12)

	local dailyStreakLbl = Instance.new("TextLabel")
	dailyStreakLbl.Size = UDim2.new(1, -240, 0, 26)
	dailyStreakLbl.Position = UDim2.new(0, 14, 0, 8)
	dailyStreakLbl.BackgroundTransparency = 1
	dailyStreakLbl.Text = "🔥 LOGIN STREAK: 0 DAYS • DAY 7 JACKPOT: +500 💎 & 3 SPINS!"
	dailyStreakLbl.TextColor3 = Color3.fromRGB(255, 224, 92)
	dailyStreakLbl.Font = Enum.Font.GothamBlack
	dailyStreakLbl.TextSize = 13
	dailyStreakLbl.TextXAlignment = Enum.TextXAlignment.Left
	dailyStreakLbl.Parent = dailyHdrCard

	local dailyResetLbl = Instance.new("TextLabel")
	dailyResetLbl.Size = UDim2.new(1, -240, 0, 20)
	dailyResetLbl.Position = UDim2.new(0, 14, 0, 36)
	dailyResetLbl.BackgroundTransparency = 1
	dailyResetLbl.Text = "⏰ Resets daily at 00:00 UTC • Keep logging in to grow your streak!"
	dailyResetLbl.TextColor3 = Color3.fromRGB(165, 210, 245)
	dailyResetLbl.Font = Enum.Font.GothamBold
	dailyResetLbl.TextSize = 11
	dailyResetLbl.TextXAlignment = Enum.TextXAlignment.Left
	dailyResetLbl.Parent = dailyHdrCard

	local dailyClaimBtn = Instance.new("TextButton")
	dailyClaimBtn.Size = UDim2.new(0, 210, 0, 44)
	dailyClaimBtn.Position = UDim2.new(1, -222, 0.5, -22)
	dailyClaimBtn.Text = "✨ CLAIM TODAY!"
	dailyClaimBtn.Font = Enum.Font.GothamBlack
	dailyClaimBtn.TextSize = 13
	dailyClaimBtn.Parent = dailyHdrCard
	UITheme.StyleBevelButton(dailyClaimBtn, "Gold", 10)
	dailyClaimBtn.MouseButton1Click:Connect(function()
		diepHUD.PlayAudio("UIClick")
		diepHUD.ClaimDailyReward:FireServer()
	end)

	local dailyGridHolder = Instance.new("Frame")
	dailyGridHolder.LayoutOrder = 2
	dailyGridHolder.Size = UDim2.new(1, -6, 0, 290)
	dailyGridHolder.BackgroundTransparency = 1
	dailyGridHolder.Parent = dailyPage

	local dGrid = Instance.new("UIGridLayout")
	dGrid.CellSize = UDim2.new(0, 192, 0, 136)
	dGrid.CellPadding = UDim2.new(0, 10, 0, 10)
	dGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	dGrid.SortOrder = Enum.SortOrder.LayoutOrder
	dGrid.Parent = dailyGridHolder

	local dailyCardsUI: { [number]: { Stroke: UIStroke, StatusLbl: TextLabel, Card: Frame } } = {}
	for _, rSpec in ipairs(PlanetConfig.DailyLoginRewards or {}) do
		local cArr = rSpec.Color or { 95, 205, 255 }
		local col = Color3.fromRGB(cArr[1], cArr[2], cArr[3])
		local card = Instance.new("Frame")
		card.LayoutOrder = rSpec.Day
		card.BackgroundColor3 = Color3.fromRGB(18, 28, 48)
		card.Parent = dailyGridHolder
		addCorner(card, 11)
		local cStroke = addBorderStroke(card, col, 2.2)

		local dayTag = Instance.new("TextLabel")
		dayTag.Size = UDim2.new(1, -16, 0, 20)
		dayTag.Position = UDim2.new(0, 8, 0, 8)
		dayTag.BackgroundTransparency = 1
		dayTag.Text = (rSpec.Day == 7) and "👑 DAY 7 JACKPOT" or ("DAY " .. tostring(rSpec.Day))
		dayTag.TextColor3 = col
		dayTag.Font = Enum.Font.GothamBlack
		dayTag.TextSize = 12
		dayTag.Parent = card

		local titleTag = Instance.new("TextLabel")
		titleTag.Size = UDim2.new(1, -16, 0, 18)
		titleTag.Position = UDim2.new(0, 8, 0, 29)
		titleTag.BackgroundTransparency = 1
		titleTag.Text = rSpec.Title
		titleTag.TextColor3 = Color3.fromRGB(240, 246, 255)
		titleTag.Font = Enum.Font.GothamBold
		titleTag.TextSize = 11
		titleTag.Parent = card

		local parts = {
			string.format("+%d 💎", rSpec.Gems or 0),
			string.format("+%s Ore", PlanetConfig.FormatNumber(rSpec.Minerals or 0)),
		}
		if (rSpec.Spins or 0) > 0 then
			table.insert(parts, string.format("+%d Spins", rSpec.Spins))
		end
		if type(rSpec.BoosterId) == "string" then
			table.insert(parts, "+15m Booster")
		end
		local rewLbl = Instance.new("TextLabel")
		rewLbl.Size = UDim2.new(1, -14, 0, 40)
		rewLbl.Position = UDim2.new(0, 7, 0, 50)
		rewLbl.BackgroundTransparency = 1
		rewLbl.Text = table.concat(parts, " • ")
		rewLbl.TextColor3 = Color3.fromRGB(168, 245, 198)
		rewLbl.Font = Enum.Font.GothamBlack
		rewLbl.TextSize = 11
		rewLbl.TextWrapped = true
		rewLbl.Parent = card

		local statusLbl = Instance.new("TextLabel")
		statusLbl.Size = UDim2.new(1, -20, 0, 24)
		statusLbl.Position = UDim2.new(0, 10, 1, -32)
		statusLbl.BackgroundColor3 = Color3.fromRGB(30, 44, 72)
		statusLbl.Text = "LOCKED"
		statusLbl.TextColor3 = Color3.fromRGB(190, 210, 235)
		statusLbl.Font = Enum.Font.GothamBlack
		statusLbl.TextSize = 10
		statusLbl.Parent = card
		addCorner(statusLbl, 7)

		dailyCardsUI[rSpec.Day] = { Stroke = cStroke, StatusLbl = statusLbl, Card = card }
	end

	-- COSMIC STORE PAGE (GAMEPASSES + DEVELOPER PRODUCTS)
	local storePage = createTabPage("Store")
	local sPad = Instance.new("UIPadding")
	sPad.PaddingTop = UDim.new(0, 8)
	sPad.PaddingBottom = UDim.new(0, 14)
	sPad.PaddingLeft = UDim.new(0, 8)
	sPad.PaddingRight = UDim.new(0, 8)
	sPad.Parent = storePage

	local sList = Instance.new("UIListLayout")
	sList.Padding = UDim.new(0, 10)
	sList.SortOrder = Enum.SortOrder.LayoutOrder
	sList.Parent = storePage

	local gpHdr = Instance.new("TextLabel")
	gpHdr.LayoutOrder = 1
	gpHdr.Size = UDim2.new(1, -8, 0, 24)
	gpHdr.BackgroundTransparency = 1
	gpHdr.Text = "👑 PERMANENT GAMEPASSES (ACCOUNT-WIDE MULTIPLIERS)"
	gpHdr.TextColor3 = Color3.fromRGB(255, 224, 92)
	gpHdr.Font = Enum.Font.GothamBlack
	gpHdr.TextSize = 12
	gpHdr.TextXAlignment = Enum.TextXAlignment.Left
	gpHdr.Parent = storePage

	local gpGridHolder = Instance.new("Frame")
	gpGridHolder.LayoutOrder = 2
	gpGridHolder.Size = UDim2.new(1, -6, 0, 0)
	gpGridHolder.AutomaticSize = Enum.AutomaticSize.Y
	gpGridHolder.BackgroundTransparency = 1
	gpGridHolder.Parent = storePage

	local gpGrid = Instance.new("UIGridLayout")
	gpGrid.CellSize = UDim2.new(0, 392, 0, 106)
	gpGrid.CellPadding = UDim2.new(0, 10, 0, 10)
	gpGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gpGrid.Parent = gpGridHolder

	local gamepassBtns: { [string]: { Btn: TextButton, Price: number } } = {}
	for _, gpId in ipairs(PlanetConfig.GamepassOrder or {}) do
		local spec = PlanetConfig.Gamepasses[gpId]
		if spec then
			local cArr = spec.Color or { 85, 225, 255 }
			local col = Color3.fromRGB(cArr[1], cArr[2], cArr[3])
			local card = Instance.new("Frame")
			card.BackgroundColor3 = Color3.fromRGB(16, 26, 46)
			card.Parent = gpGridHolder
			addCorner(card, 11)
			addBorderStroke(card, col, 2.0)

			local badge = Instance.new("TextLabel")
			badge.Size = UDim2.new(0, 74, 0, 20)
			badge.Position = UDim2.new(0, 10, 0, 8)
			badge.BackgroundColor3 = col
			badge.Text = spec.Badge
			badge.TextColor3 = Color3.fromRGB(15, 22, 34)
			badge.Font = Enum.Font.GothamBlack
			badge.TextSize = 10
			badge.Parent = card
			addCorner(badge, 6)

			local titleLbl = Instance.new("TextLabel")
			titleLbl.Size = UDim2.new(1, -98, 0, 22)
			titleLbl.Position = UDim2.new(0, 92, 0, 7)
			titleLbl.BackgroundTransparency = 1
			titleLbl.Text = spec.Name
			titleLbl.TextColor3 = Color3.fromRGB(248, 252, 255)
			titleLbl.Font = Enum.Font.GothamBlack
			titleLbl.TextSize = 13
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.Parent = card

			local descLbl = Instance.new("TextLabel")
			descLbl.Size = UDim2.new(1, -148, 0, 56)
			descLbl.Position = UDim2.new(0, 10, 0, 36)
			descLbl.BackgroundTransparency = 1
			descLbl.Text = spec.Desc
			descLbl.TextColor3 = Color3.fromRGB(186, 212, 240)
			descLbl.Font = Enum.Font.GothamMedium
			descLbl.TextSize = 10
			descLbl.TextWrapped = true
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.Parent = card

			local buyBtn = Instance.new("TextButton")
			buyBtn.Size = UDim2.new(0, 122, 0, 44)
			buyBtn.Position = UDim2.new(1, -132, 0.5, -14)
			buyBtn.Text = string.format("R$ %d", spec.PriceRobux or 0)
			buyBtn.Font = Enum.Font.GothamBlack
			buyBtn.TextSize = 12
			buyBtn.Parent = card
			UITheme.StyleBevelButton(buyBtn, "Gold", 9)
			local idCopy = gpId
			buyBtn.MouseButton1Click:Connect(function()
				diepHUD.PlayAudio("UIClick")
				diepHUD.StorePurchase:FireServer("Gamepass", idCopy)
			end)
			gamepassBtns[gpId] = { Btn = buyBtn, Price = spec.PriceRobux or 0 }
		end
	end

	local prodHdr = Instance.new("TextLabel")
	prodHdr.LayoutOrder = 3
	prodHdr.Size = UDim2.new(1, -8, 0, 24)
	prodHdr.BackgroundTransparency = 1
	prodHdr.Text = "💎 STAR GEM VAULTS & SERVER WORLD BOSS SUMMONS"
	prodHdr.TextColor3 = Color3.fromRGB(95, 235, 255)
	prodHdr.Font = Enum.Font.GothamBlack
	prodHdr.TextSize = 12
	prodHdr.TextXAlignment = Enum.TextXAlignment.Left
	prodHdr.Parent = storePage

	local prodGridHolder = Instance.new("Frame")
	prodGridHolder.LayoutOrder = 4
	prodGridHolder.Size = UDim2.new(1, -6, 0, 0)
	prodGridHolder.AutomaticSize = Enum.AutomaticSize.Y
	prodGridHolder.BackgroundTransparency = 1
	prodGridHolder.Parent = storePage

	local prodGrid = Instance.new("UIGridLayout")
	prodGrid.CellSize = UDim2.new(0, 392, 0, 100)
	prodGrid.CellPadding = UDim2.new(0, 10, 0, 10)
	prodGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	prodGrid.Parent = prodGridHolder

	for _, pId in ipairs(PlanetConfig.DevProductOrder or {}) do
		local spec = PlanetConfig.DevProducts[pId]
		if spec then
			local cArr = spec.Color or { 85, 215, 255 }
			local col = Color3.fromRGB(cArr[1], cArr[2], cArr[3])
			local card = Instance.new("Frame")
			card.BackgroundColor3 = Color3.fromRGB(16, 26, 46)
			card.Parent = prodGridHolder
			addCorner(card, 11)
			addBorderStroke(card, col, 2.0)

			local titleLbl = Instance.new("TextLabel")
			titleLbl.Size = UDim2.new(1, -146, 0, 22)
			titleLbl.Position = UDim2.new(0, 12, 0, 10)
			titleLbl.BackgroundTransparency = 1
			titleLbl.Text = spec.Name
			titleLbl.TextColor3 = col
			titleLbl.Font = Enum.Font.GothamBlack
			titleLbl.TextSize = 13
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.Parent = card

			local descLbl = Instance.new("TextLabel")
			descLbl.Size = UDim2.new(1, -148, 0, 52)
			descLbl.Position = UDim2.new(0, 12, 0, 36)
			descLbl.BackgroundTransparency = 1
			descLbl.Text = spec.Desc
			descLbl.TextColor3 = Color3.fromRGB(186, 212, 240)
			descLbl.Font = Enum.Font.GothamMedium
			descLbl.TextSize = 10
			descLbl.TextWrapped = true
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.Parent = card

			local buyBtn = Instance.new("TextButton")
			buyBtn.Size = UDim2.new(0, 122, 0, 42)
			buyBtn.Position = UDim2.new(1, -132, 0.5, -21)
			buyBtn.Text = string.format("R$ %d", spec.PriceRobux or 0)
			buyBtn.Font = Enum.Font.GothamBlack
			buyBtn.TextSize = 12
			buyBtn.Parent = card
			UITheme.StyleBevelButton(buyBtn, "Pink", 9)
			local idCopy = pId
			buyBtn.MouseButton1Click:Connect(function()
				diepHUD.PlayAudio("UIClick")
				diepHUD.StorePurchase:FireServer("Product", idCopy)
			end)
		end
	end

	diepHUD.RefreshDailyAndStore = function()
		local ds = currentState.DailyStatus
		if type(ds) == "table" then
			local streak = tonumber(ds.Streak) or 0
			local nextDay = tonumber(ds.NextDayIndex) or 1
			local canClaim = (ds.CanClaimToday == true)
			local remSecs = math.max(0, tonumber(ds.SecondsUntilReset) or 0)
			local hh = math.floor(remSecs / 3600)
			local mm = math.floor((remSecs % 3600) / 60)

			dailyStreakLbl.Text = string.format("🔥 DAILY STREAK: %d DAYS • NEXT REWARD: DAY %d", streak, nextDay)
			dailyResetLbl.Text = canClaim
				and "✨ TODAY'S LOGIN GIFT IS READY TO CLAIM!"
				or string.format("⏰ Next Daily Gift resets in %02dh %02dm (UTC)", hh, mm)

			if canClaim then
				dailyClaimBtn.Text = string.format("✨ CLAIM DAY %d!", nextDay)
				UITheme.StyleBevelButton(dailyClaimBtn, "Gold", 10)
			else
				dailyClaimBtn.Text = "✓ CLAIMED TODAY"
				UITheme.StyleBevelButton(dailyClaimBtn, "Slate", 10)
			end

			for dayIdx, ui in pairs(dailyCardsUI) do
				local rSpec = PlanetConfig.DailyLoginRewards[dayIdx]
				local baseArr = (rSpec and rSpec.Color) or { 95, 205, 255 }
				local baseCol = Color3.fromRGB(baseArr[1], baseArr[2], baseArr[3])
				if canClaim and dayIdx == nextDay then
					ui.Stroke.Color = Color3.fromRGB(255, 224, 72)
					ui.Stroke.Thickness = 3.2
					ui.StatusLbl.BackgroundColor3 = Color3.fromRGB(210, 152, 28)
					ui.StatusLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
					ui.StatusLbl.Text = "✨ CLAIM READY!"
				elseif (not canClaim and dayIdx <= nextDay) or (canClaim and dayIdx < nextDay) then
					ui.Stroke.Color = Color3.fromRGB(72, 228, 138)
					ui.Stroke.Thickness = 2.0
					ui.StatusLbl.BackgroundColor3 = Color3.fromRGB(32, 118, 72)
					ui.StatusLbl.TextColor3 = Color3.fromRGB(220, 255, 232)
					ui.StatusLbl.Text = "✓ CLAIMED"
				else
					ui.Stroke.Color = baseCol
					ui.Stroke.Thickness = 1.8
					ui.StatusLbl.BackgroundColor3 = Color3.fromRGB(30, 44, 72)
					ui.StatusLbl.TextColor3 = Color3.fromRGB(190, 210, 235)
					ui.StatusLbl.Text = "DAY " .. tostring(dayIdx)
				end
			end
		end

		local owned = currentState.OwnedGamepasses or {}
		for gpId, info in pairs(gamepassBtns) do
			if owned[gpId] == true then
				info.Btn.Text = "✓ OWNED"
				UITheme.StyleBevelButton(info.Btn, "Teal", 9)
			else
				info.Btn.Text = string.format("R$ %d", info.Price)
				UITheme.StyleBevelButton(info.Btn, "Gold", 9)
			end
		end
	end
end

-- BUILD DEEP-SPACE STATIONS WARP GATE, PLANETARY ASCENSION & COSMIC SHARDS SHOP (`warpAscendPage`)
local ascensionInfoLabel: TextLabel
local ascendActionBtn: TextButton
local warpStationBtns: { [string]: { Btn: TextButton, ReqLabel: TextLabel, StatusBadge: TextLabel } } = {}
local shardUpgBtns: { [string]: { Btn: TextButton, LvlLabel: TextLabel } } = {}
do
	local wList = Instance.new("UIListLayout")
	wList.Padding = UDim.new(0, 12)
	wList.Parent = warpAscendPage

	-- 1. Deep-Space Stations & Warp Gate Network Header
	local stHdr = Instance.new("TextLabel")
	stHdr.Size = UDim2.new(1, -16, 0, 26)
	stHdr.BackgroundTransparency = 1
	stHdr.Text = "🛰️ DEEP-SPACE OUTPOST STATIONS (UNLOCK WARP GATES WITH 💎 STAR GEMS)"
	stHdr.TextColor3 = Color3.fromRGB(115, 225, 255)
	stHdr.Font = Enum.Font.GothamBlack
	stHdr.TextSize = 16
	stHdr.TextXAlignment = Enum.TextXAlignment.Left
	stHdr.Parent = warpAscendPage
	addTextStroke(stHdr, 1.6)

	for _, st in ipairs(PlanetConfig.SpaceStations) do
		local sCard = Instance.new("Frame")
		sCard.Size = UDim2.new(1, -16, 0, 96)
		sCard.BackgroundColor3 = Color3.fromRGB(24, 34, 64)
		sCard.Parent = warpAscendPage
		addCorner(sCard, 14)
		addBorderStroke(sCard, st.Color, 2.0)

		local distStuds = math.floor(st.Position.Magnitude)
		local sTitle = Instance.new("TextLabel")
		sTitle.Size = UDim2.new(1, -225, 0, 24)
		sTitle.Position = UDim2.new(0, 14, 0, 6)
		sTitle.BackgroundTransparency = 1
		sTitle.Text = string.format("%s  •  %s studs (%sx Zone Yield)", st.Name, PlanetConfig.FormatNumber(distStuds), PlanetConfig.FormatNumber(st.RewardMultiplier))
		sTitle.TextColor3 = st.Color
		sTitle.Font = Enum.Font.GothamBlack
		sTitle.TextSize = 15
		sTitle.TextXAlignment = Enum.TextXAlignment.Left
		sTitle.Parent = sCard
		addTextStroke(sTitle, 1.6)

		local sDesc = Instance.new("TextLabel")
		sDesc.Size = UDim2.new(1, -225, 0, 22)
		sDesc.Position = UDim2.new(0, 14, 0, 30)
		sDesc.BackgroundTransparency = 1
		sDesc.Text = st.PassiveBuffDesc or st.Description or ""
		sDesc.TextColor3 = Color3.fromRGB(215, 226, 245)
		sDesc.Font = Enum.Font.GothamMedium
		sDesc.TextSize = 11
		sDesc.TextWrapped = true
		sDesc.TextXAlignment = Enum.TextXAlignment.Left
		sDesc.Parent = sCard

		local perkLbl = Instance.new("TextLabel")
		perkLbl.Size = UDim2.new(1, -225, 0, 18)
		perkLbl.Position = UDim2.new(0, 14, 0, 52)
		perkLbl.BackgroundTransparency = 1
		perkLbl.Text = "✨ Gate Perk: " .. (st.StationUnlockPerk or "Permanent Network Bonus")
		perkLbl.TextColor3 = Color3.fromRGB(110, 245, 175)
		perkLbl.Font = Enum.Font.GothamBlack
		perkLbl.TextSize = 11
		perkLbl.TextXAlignment = Enum.TextXAlignment.Left
		perkLbl.Parent = sCard
		addTextStroke(perkLbl, 1.2)

		local reqLbl = Instance.new("TextLabel")
		reqLbl.Size = UDim2.new(1, -225, 0, 18)
		reqLbl.Position = UDim2.new(0, 14, 0, 71)
		reqLbl.BackgroundTransparency = 1
		reqLbl.Text = (st.GemCost > 0)
			and string.format("Requires 🔨 Drill Lv.%d  •  Unlock Cost: %s 💎 Gems", st.ReqDrill, PlanetConfig.FormatNumber(st.GemCost))
			or "Unlocked from Start!"
		reqLbl.TextColor3 = Color3.fromRGB(255, 230, 105)
		reqLbl.Font = Enum.Font.GothamBlack
		reqLbl.TextSize = 11
		reqLbl.TextXAlignment = Enum.TextXAlignment.Left
		reqLbl.Parent = sCard
		addTextStroke(reqLbl, 1.3)

		local wBtn = Instance.new("TextButton")
		wBtn.Size = UDim2.new(0, 195, 0, 52)
		wBtn.Position = UDim2.new(1, -208, 0.5, -26)
		wBtn.BackgroundColor3 = st.Color
		wBtn.Text = "🌀 WARP HERE"
		wBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		wBtn.Font = Enum.Font.GothamBlack
		wBtn.TextSize = 14
		wBtn.Parent = sCard
		addCorner(wBtn, 12)
		addBorderStroke(wBtn, Color3.fromRGB(255, 255, 255), 1.8)
		addTextStroke(wBtn, 1.8)

		wBtn.MouseButton1Click:Connect(function()
			local isUnlocked = (st.GemCost == 0) or (currentState.UnlockedStations and currentState.UnlockedStations[st.Id] == true)
			if isUnlocked then
				playSFX(sfxLaunch, 0.35)
				localPlanetPos = (st.Id == "Hub") and HUB_SPAWN_POS or (st.Position + Vector3.new(0, 18, 85))
				localVelocity = Vector3.zero
				WarpToSectorEvent:FireServer(st.Id)
				modalFrame.Visible = false
			else
				playSFX(sfxUpgrade, 0.38)
				UnlockSpaceStationEvent:FireServer(st.Id)
			end
		end)

		warpStationBtns[st.Id] = { Btn = wBtn, ReqLabel = reqLbl, StatusBadge = perkLbl }
	end

	-- 2. Planetary Ascension Card (Awards Cosmic Shards + 2.5x Permanent Multiplier)
	local ascCard = Instance.new("Frame")
	ascCard.Size = UDim2.new(1, -16, 0, 140)
	ascCard.BackgroundColor3 = Color3.fromRGB(36, 26, 68)
	ascCard.Parent = warpAscendPage
	addCorner(ascCard, 16)
	addBorderStroke(ascCard, Color3.fromRGB(255, 205, 65), 2.5)

	local ascHdr = Instance.new("TextLabel")
	ascHdr.Size = UDim2.new(1, -24, 0, 26)
	ascHdr.Position = UDim2.new(0, 14, 0, 8)
	ascHdr.BackgroundTransparency = 1
	ascHdr.Text = "🌟 PLANETARY ASCENSION & 🪐 COSMIC SHARD REBIRTH"
	ascHdr.TextColor3 = Color3.fromRGB(255, 225, 85)
	ascHdr.Font = Enum.Font.GothamBlack
	ascHdr.TextSize = 16
	ascHdr.TextXAlignment = Enum.TextXAlignment.Left
	ascHdr.Parent = ascCard
	addTextStroke(ascHdr, 1.8)

	ascensionInfoLabel = Instance.new("TextLabel")
	ascensionInfoLabel.Size = UDim2.new(1, -28, 0, 44)
	ascensionInfoLabel.Position = UDim2.new(0, 14, 0, 36)
	ascensionInfoLabel.BackgroundTransparency = 1
	ascensionInfoLabel.Text = "Current Ascensions: 0 (1x Permanent Bonus)  •  Requires 32K Planet Value"
	ascensionInfoLabel.TextColor3 = Color3.fromRGB(225, 235, 255)
	ascensionInfoLabel.Font = Enum.Font.GothamBold
	ascensionInfoLabel.TextSize = 12
	ascensionInfoLabel.TextWrapped = true
	ascensionInfoLabel.TextXAlignment = Enum.TextXAlignment.Left
	ascensionInfoLabel.Parent = ascCard

	ascendActionBtn = Instance.new("TextButton")
	ascendActionBtn.Size = UDim2.new(1, -28, 0, 42)
	ascendActionBtn.Position = UDim2.new(0, 14, 1, -50)
	ascendActionBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	ascendActionBtn.Text = "🌟 ASCEND PLANET (+2.5x ALL YIELDS & 🪐 COSMIC SHARDS)"
	ascendActionBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	ascendActionBtn.Font = Enum.Font.GothamBlack
	ascendActionBtn.TextSize = 14
	ascendActionBtn.Parent = ascCard
	addCorner(ascendActionBtn, 10)
	addBorderStroke(ascendActionBtn, Color3.fromRGB(255, 255, 255), 2)
	addGradient(ascendActionBtn, Color3.fromRGB(245, 115, 195), Color3.fromRGB(185, 35, 130), 90)
	addTextStroke(ascendActionBtn, 1.8)

	ascendActionBtn.MouseButton1Click:Connect(function()
		playSFX(sfxEvolve, 0.45)
		AscendPlanetEvent:FireServer()
	end)

	-- 3. Cosmic Shard Permanent Upgrades Grid
	local shardGridFrame = Instance.new("Frame")
	shardGridFrame.Size = UDim2.new(1, -16, 0, 195)
	shardGridFrame.BackgroundTransparency = 1
	shardGridFrame.Parent = warpAscendPage

	local sGrid = Instance.new("UIGridLayout")
	sGrid.CellSize = UDim2.new(0, 405, 0, 88)
	sGrid.CellPadding = UDim2.new(0, 12, 0, 12)
	sGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	sGrid.Parent = shardGridFrame

	for _, sUpg in ipairs(PlanetConfig.ShardUpgrades) do
		local sc = Instance.new("Frame")
		sc.BackgroundColor3 = Color3.fromRGB(32, 24, 58)
		sc.Parent = shardGridFrame
		addCorner(sc, 12)
		addBorderStroke(sc, Color3.fromRGB(195, 115, 255), 2.0)

		local st = Instance.new("TextLabel")
		st.Size = UDim2.new(1, -145, 0, 22)
		st.Position = UDim2.new(0, 12, 0, 6)
		st.BackgroundTransparency = 1
		st.Text = sUpg.Name
		st.TextColor3 = Color3.fromRGB(225, 165, 255)
		st.Font = Enum.Font.GothamBlack
		st.TextSize = 14
		st.TextXAlignment = Enum.TextXAlignment.Left
		st.Parent = sc
		addTextStroke(st, 1.4)

		local sl = Instance.new("TextLabel")
		sl.Size = UDim2.new(0, 120, 0, 20)
		sl.Position = UDim2.new(1, -132, 0, 7)
		sl.BackgroundTransparency = 1
		sl.Text = "Lv. 0 / " .. tostring(sUpg.MaxLevel)
		sl.TextColor3 = Color3.fromRGB(255, 225, 95)
		sl.Font = Enum.Font.GothamBlack
		sl.TextSize = 12
		sl.TextXAlignment = Enum.TextXAlignment.Right
		sl.Parent = sc
		addTextStroke(sl, 1.3)

		local sd = Instance.new("TextLabel")
		sd.Size = UDim2.new(1, -150, 0, 34)
		sd.Position = UDim2.new(0, 12, 0, 30)
		sd.BackgroundTransparency = 1
		sd.Text = sUpg.Description
		sd.TextColor3 = Color3.fromRGB(215, 225, 245)
		sd.Font = Enum.Font.GothamBold
		sd.TextSize = 11
		sd.TextWrapped = true
		sd.TextXAlignment = Enum.TextXAlignment.Left
		sd.Parent = sc

		local sb = Instance.new("TextButton")
		sb.Size = UDim2.new(0, 128, 0, 42)
		sb.Position = UDim2.new(1, -138, 0.5, -14)
		sb.BackgroundColor3 = Color3.fromRGB(165, 65, 235)
		sb.Text = "🪐 1 SHARD"
		sb.TextColor3 = Color3.fromRGB(255, 255, 255)
		sb.Font = Enum.Font.GothamBlack
		sb.TextSize = 12
		sb.Parent = sc
		addCorner(sb, 10)
		addBorderStroke(sb, Color3.fromRGB(255, 255, 255), 1.6)
		addTextStroke(sb, 1.5)

		sb.MouseButton1Click:Connect(function()
			playSFX(sfxUpgrade, 0.4)
			BuyShardUpgradeEvent:FireServer(sUpg.Id)
		end)

		shardUpgBtns[sUpg.Id] = { Btn = sb, LvlLabel = sl }
	end
end

-- ============================================================================
-- 7B. SCREENSHOT-MATCHED DRONE SHOP & INVENTORY SHOWCASE (`dronesPage`)
--     Left 62%: Rarity-Colored Vertical Cards with 3D ViewportFrames & Top-Left Ribbons
--     Right 38%: Circular 3D Spotlight Inspector + Big Lime-Green Beveled Action Button
-- ============================================================================
local droneSummaryLabel: TextLabel
local buyDroneSlotBtn: TextButton
local robuxDroneSlotBtn: TextButton
local droneInventoryGridFrame: Frame
local lastDroneInvUISignature = ""
local selectedShowcaseItem: { Kind: string, Id: string, Uid: string? } = { Kind = "Pod", Id = "LunarPod", Uid = nil }
local updateDroneSpotlightPanel: () -> ()
local spotlightViewportModel: Model? = nil
local spotlightViewportCam: Camera? = nil

local function populateDroneViewport(vp: ViewportFrame, droneId: string, isGolden: boolean, lvl: number)
	for _, ch in ipairs(vp:GetChildren()) do
		ch:Destroy()
	end
	local cam = Instance.new("Camera")
	cam.FieldOfView = 42
	cam.Parent = vp
	vp.CurrentCamera = cam

	local ok, dm = pcall(function()
		return PlanetGenerator.BuildCompanionDroneModel(droneId, isGolden, lvl)
	end)
	if ok and dm then
		dm:PivotTo(CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(10), math.rad(-28), 0))
		dm.Parent = vp
	end
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 1.8, 7.6), Vector3.new(0, 0, 0))
	return dm, cam
end

do
	-- LEFT 62%: Showcase Grid Container (Dark Gunmetal Inset Panel)
	local leftGridPanel = Instance.new("Frame")
	leftGridPanel.Name = "LeftShowcaseGridContainer"
	leftGridPanel.Size = UDim2.new(0.62, -8, 1, 0)
	leftGridPanel.Position = UDim2.new(0, 0, 0, 0)
	leftGridPanel.BackgroundColor3 = UITheme.InsetBg
	leftGridPanel.Parent = dronesPage
	addCorner(leftGridPanel, 12)
	addBorderStroke(leftGridPanel, UITheme.Outline, 2.8)

	-- Top Quick-Action Strip inside Left Panel (Slots, Equip Best, Fuse 3->1)
	local actRow = Instance.new("Frame")
	actRow.Size = UDim2.new(1, -12, 0, 38)
	actRow.Position = UDim2.new(0, 6, 0, 6)
	actRow.BackgroundColor3 = Color3.fromRGB(18, 28, 54)
	actRow.Parent = leftGridPanel
	addCorner(actRow, 8)
	addBorderStroke(actRow, Color3.fromRGB(8, 12, 22), 2.0)

	droneSummaryLabel = Instance.new("TextLabel")
	droneSummaryLabel.Size = UDim2.new(1, -335, 1, 0)
	droneSummaryLabel.Position = UDim2.new(0, 10, 0, 0)
	droneSummaryLabel.BackgroundTransparency = 1
	droneSummaryLabel.Text = "SLOTS: 0/2  •  🔨 1"
	droneSummaryLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	droneSummaryLabel.Font = Enum.Font.GothamBlack
	droneSummaryLabel.TextSize = 11
	droneSummaryLabel.TextXAlignment = Enum.TextXAlignment.Left
	droneSummaryLabel.Parent = actRow
	addTextStroke(droneSummaryLabel, 1.5)

	buyDroneSlotBtn = Instance.new("TextButton")
	buyDroneSlotBtn.Size = UDim2.new(0, 126, 0, 28)
	buyDroneSlotBtn.Position = UDim2.new(1, -324, 0.5, -14)
	buyDroneSlotBtn.BackgroundColor3 = Color3.fromRGB(215, 62, 242)
	buyDroneSlotBtn.Text = "+1 SLOT (500 💎)"
	buyDroneSlotBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	buyDroneSlotBtn.Font = Enum.Font.GothamBlack
	buyDroneSlotBtn.TextSize = 10
	buyDroneSlotBtn.Parent = actRow
	addCorner(buyDroneSlotBtn, 6)
	addBorderStroke(buyDroneSlotBtn, Color3.fromRGB(10, 14, 24), 1.8)
	addTextStroke(buyDroneSlotBtn, 1.4)

	robuxDroneSlotBtn = Instance.new("TextButton")
	robuxDroneSlotBtn.Size = UDim2.new(0, 52, 0, 28)
	robuxDroneSlotBtn.Position = UDim2.new(1, -194, 0.5, -14)
	robuxDroneSlotBtn.BackgroundColor3 = Color3.fromRGB(38, 56, 98)
	robuxDroneSlotBtn.Text = "R$ 99"
	robuxDroneSlotBtn.TextColor3 = Color3.fromRGB(130, 225, 255)
	robuxDroneSlotBtn.Font = Enum.Font.GothamBlack
	robuxDroneSlotBtn.TextSize = 9
	robuxDroneSlotBtn.Parent = actRow
	addCorner(robuxDroneSlotBtn, 6)
	addBorderStroke(robuxDroneSlotBtn, Color3.fromRGB(10, 14, 24), 1.6)

	local equipBestBtn = Instance.new("TextButton")
	equipBestBtn.Size = UDim2.new(0, 68, 0, 28)
	equipBestBtn.Position = UDim2.new(1, -138, 0.5, -14)
	equipBestBtn.BackgroundColor3 = Color3.fromRGB(72, 225, 48)
	equipBestBtn.Text = "BEST"
	equipBestBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	equipBestBtn.Font = Enum.Font.GothamBlack
	equipBestBtn.TextSize = 10
	equipBestBtn.Parent = actRow
	addCorner(equipBestBtn, 6)
	addBorderStroke(equipBestBtn, Color3.fromRGB(10, 14, 24), 1.8)
	addTextStroke(equipBestBtn, 1.4)

	local craftGoldBtn = Instance.new("TextButton")
	craftGoldBtn.Size = UDim2.new(0, 62, 0, 28)
	craftGoldBtn.Position = UDim2.new(1, -66, 0.5, -14)
	craftGoldBtn.BackgroundColor3 = Color3.fromRGB(255, 192, 38)
	craftGoldBtn.Text = "FUSE"
	craftGoldBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	craftGoldBtn.Font = Enum.Font.GothamBlack
	craftGoldBtn.TextSize = 10
	craftGoldBtn.Parent = actRow
	addCorner(craftGoldBtn, 6)
	addBorderStroke(craftGoldBtn, Color3.fromRGB(10, 14, 24), 1.8)
	addTextStroke(craftGoldBtn, 1.4)

	buyDroneSlotBtn.MouseButton1Click:Connect(function()
		playSFX(sfxUpgrade, 0.40)
		BuyDroneSlotEvent:FireServer("Gems")
	end)
	robuxDroneSlotBtn.MouseButton1Click:Connect(function()
		playSFX(sfxClick, 0.35)
		BuyDroneSlotEvent:FireServer("Robux")
	end)
	equipBestBtn.MouseButton1Click:Connect(function()
		playSFX(sfxUpgrade, 0.38)
		CompanionActionEvent:FireServer("EquipBest")
	end)
	craftGoldBtn.MouseButton1Click:Connect(function()
		playSFX(sfxEvolve, 0.42)
		CompanionActionEvent:FireServer("CraftGolden")
	end)

	-- Scrolling Showcase Area inside Left Panel (Roll Pods + Owned Drone Fleet Cards)
	local leftScroll = Instance.new("ScrollingFrame")
	leftScroll.Name = "LeftShowcaseScroll"
	leftScroll.Size = UDim2.new(1, -12, 1, -50)
	leftScroll.Position = UDim2.new(0, 6, 0, 46)
	leftScroll.BackgroundTransparency = 1
	leftScroll.BorderSizePixel = 0
	leftScroll.ScrollBarThickness = 5
	leftScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	leftScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	leftScroll.Parent = leftGridPanel

	local leftScrollList = Instance.new("UIListLayout")
	leftScrollList.Padding = UDim.new(0, 8)
	leftScrollList.SortOrder = Enum.SortOrder.LayoutOrder
	leftScrollList.Parent = leftScroll

	-- Section 1: 4 Vertical Roll Pod Cards (Auto-sized so Tier 1..4 never overlap Owned Drones!)
	local podSectionRow = Instance.new("Frame")
	podSectionRow.LayoutOrder = 1
	podSectionRow.Size = UDim2.new(1, -4, 0, 148)
	podSectionRow.AutomaticSize = Enum.AutomaticSize.Y
	podSectionRow.BackgroundTransparency = 1
	podSectionRow.Parent = leftScroll

	local podGrid = Instance.new("UIGridLayout")
	podGrid.CellSize = UDim2.new(0, 108, 0, 148)
	podGrid.CellPadding = UDim2.new(0, 6, 0, 8)
	podGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	podGrid.SortOrder = Enum.SortOrder.LayoutOrder
	podGrid.Parent = podSectionRow

	local podCardPreviewDrones = { "BasicDrone", "BasicDrone", "BasicDrone", "BasicDrone" }
	local podCardBgColors = {
		{ Top = Color3.fromRGB(122, 142, 168), Bot = Color3.fromRGB(76, 92, 116) }, -- Slate Grey (like TV Remote)
		{ Top = Color3.fromRGB(58, 168, 245), Bot = Color3.fromRGB(28, 108, 198) }, -- Sky Blue (like Foam Finger)
		{ Top = Color3.fromRGB(168, 72, 245), Bot = Color3.fromRGB(108, 32, 188) }, -- Royal Purple (like Toy Brick Burst)
		{ Top = Color3.fromRGB(255, 205, 52), Bot = Color3.fromRGB(218, 138, 18) }, -- Golden Amber (like Toy UFO)
	}

	for podIdx, pod in ipairs(PlanetConfig.CompanionPods) do
		local cTheme = podCardBgColors[podIdx] or podCardBgColors[1]
		local pBtn = Instance.new("TextButton")
		pBtn.LayoutOrder = podIdx
		pBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		pBtn.Text = ""
		pBtn.AutoButtonColor = false
		pBtn.Parent = podSectionRow
		addCorner(pBtn, 12)
		addBorderStroke(pBtn, Color3.fromRGB(10, 14, 24), 2.5)
		addGradient(pBtn, cTheme.Top, cTheme.Bot, 90)

		-- Top-Left Red Corner Ribbon Tag (Matches "SALE" tag in screenshot!)
		local ribbon = Instance.new("TextLabel")
		ribbon.Size = UDim2.new(0, 56, 0, 20)
		ribbon.Position = UDim2.new(0, -2, 0, -2)
		ribbon.BackgroundColor3 = Color3.fromRGB(238, 52, 48)
		ribbon.Text = "TIER " .. tostring(podIdx)
		ribbon.TextColor3 = Color3.fromRGB(255, 255, 255)
		ribbon.Font = Enum.Font.GothamBlack
		ribbon.TextSize = 11
		ribbon.ZIndex = 4
		ribbon.Parent = pBtn
		addCorner(ribbon, 6)
		addBorderStroke(ribbon, Color3.fromRGB(12, 14, 22), 2.0)
		addTextStroke(ribbon, 1.5)

		-- Live 3D ViewportFrame inside the Card
		local vp = Instance.new("ViewportFrame")
		vp.Size = UDim2.new(1, -12, 0, 78)
		vp.Position = UDim2.new(0, 6, 0, 16)
		vp.BackgroundTransparency = 1
		vp.Parent = pBtn
		populateDroneViewport(vp, podCardPreviewDrones[podIdx] or "BasicDrone", podIdx == 4, 1)

		local pName = Instance.new("TextLabel")
		pName.Size = UDim2.new(1, -8, 0, 18)
		pName.Position = UDim2.new(0, 4, 1, -50)
		pName.BackgroundTransparency = 1
		pName.Text = pod.Name:gsub("^[^%w]+", "")
		pName.TextColor3 = Color3.fromRGB(255, 255, 255)
		pName.Font = Enum.Font.GothamBlack
		pName.TextSize = 11
		pName.TextTruncate = Enum.TextTruncate.AtEnd
		pName.Parent = pBtn
		addTextStroke(pName, 1.6)

		-- Dark Navy Bottom Cost Pill (Exact match to screenshot's [400], [1,200], [96], [240] pills!)
		local pricePill = Instance.new("Frame")
		pricePill.Size = UDim2.new(1, -12, 0, 24)
		pricePill.Position = UDim2.new(0, 6, 1, -29)
		pricePill.BackgroundColor3 = Color3.fromRGB(20, 28, 48)
		pricePill.Parent = pBtn
		addCorner(pricePill, 7)
		addBorderStroke(pricePill, Color3.fromRGB(8, 12, 22), 2.0)

		local priceTxt = Instance.new("TextLabel")
		priceTxt.Size = UDim2.new(1, -6, 1, 0)
		priceTxt.Position = UDim2.new(0, 3, 0, 0)
		priceTxt.BackgroundTransparency = 1
		priceTxt.Text = formatCost(pod.Cost or {})
		priceTxt.TextColor3 = Color3.fromRGB(255, 232, 95)
		priceTxt.Font = Enum.Font.GothamBlack
		priceTxt.TextSize = 10
		priceTxt.TextTruncate = Enum.TextTruncate.AtEnd
		priceTxt.Parent = pricePill
		addTextStroke(priceTxt, 1.4)

		pBtn.MouseButton1Click:Connect(function()
			playSFX(sfxClick, 0.30)
			selectedShowcaseItem = { Kind = "Pod", Id = pod.Id, Uid = nil }
			if updateDroneSpotlightPanel then
				updateDroneSpotlightPanel()
			end
		end)
	end

	-- Section 2 Header: Owned Drone Hangar
	local hangarHdr = Instance.new("TextLabel")
	hangarHdr.LayoutOrder = 2
	hangarHdr.Size = UDim2.new(1, -12, 0, 20)
	hangarHdr.BackgroundTransparency = 1
	hangarHdr.Text = "🛸 YOUR OWNED DRONES (CLICK A CARD TO INSPECT, EQUIP OR LEVEL UP)"
	hangarHdr.TextColor3 = Color3.fromRGB(255, 240, 125)
	hangarHdr.Font = Enum.Font.GothamBlack
	hangarHdr.TextSize = 11
	hangarHdr.TextXAlignment = Enum.TextXAlignment.Left
	hangarHdr.Parent = leftScroll
	addTextStroke(hangarHdr, 1.5)

	-- Section 3: Owned Drone Cards Grid (Vertical Rarity Cards with 3D ViewportFrames!)
	droneInventoryGridFrame = Instance.new("Frame")
	droneInventoryGridFrame.LayoutOrder = 3
	droneInventoryGridFrame.Size = UDim2.new(1, -4, 0, 160)
	droneInventoryGridFrame.AutomaticSize = Enum.AutomaticSize.Y
	droneInventoryGridFrame.BackgroundTransparency = 1
	droneInventoryGridFrame.Parent = leftScroll

	local invGrid = Instance.new("UIGridLayout")
	invGrid.CellSize = UDim2.new(0, 118, 0, 148)
	invGrid.CellPadding = UDim2.new(0, 8, 0, 8)
	invGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	invGrid.Parent = droneInventoryGridFrame

	-- RIGHT 38%: Spotlight Inspector Panel (Reference Dark Slate Panel!)
	local rightSpotlightPanel = Instance.new("Frame")
	rightSpotlightPanel.Name = "RightSpotlightInspector"
	rightSpotlightPanel.Size = UDim2.new(0.38, -4, 1, 0)
	rightSpotlightPanel.Position = UDim2.new(0.62, 4, 0, 0)
	rightSpotlightPanel.BackgroundColor3 = UITheme.InsetBg
	rightSpotlightPanel.Parent = dronesPage
	addCorner(rightSpotlightPanel, 14)
	addBorderStroke(rightSpotlightPanel, UITheme.Outline, 2.8)

	-- Big Circular Spotlight Backdrop (`148x148` Circle)
	local spotlightCircle = Instance.new("Frame")
	spotlightCircle.Name = "SpotlightCircle"
	spotlightCircle.Size = UDim2.new(0, 148, 0, 148)
	spotlightCircle.AnchorPoint = Vector2.new(0.5, 0)
	spotlightCircle.Position = UDim2.new(0.5, 0, 0, 12)
	spotlightCircle.BackgroundColor3 = Color3.fromRGB(38, 56, 74)
	spotlightCircle.Parent = rightSpotlightPanel
	addCorner(spotlightCircle, 74)
	addBorderStroke(spotlightCircle, UITheme.Outline, 2.8)

	local spotlightViewport = Instance.new("ViewportFrame")
	spotlightViewport.Size = UDim2.new(1, 16, 1, 16)
	spotlightViewport.Position = UDim2.new(0, -8, 0, -8)
	spotlightViewport.BackgroundTransparency = 1
	spotlightViewport.Parent = spotlightCircle

	-- Selected Item Title ("Foam Finger" -> Selected Pod or Drone Name)
	local spotTitleLbl = Instance.new("TextLabel")
	spotTitleLbl.Size = UDim2.new(1, -16, 0, 26)
	spotTitleLbl.Position = UDim2.new(0, 8, 0, 166)
	spotTitleLbl.BackgroundTransparency = 1
	spotTitleLbl.Text = "Rust-Bit Pod"
	spotTitleLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	spotTitleLbl.Font = Enum.Font.GothamBlack
	spotTitleLbl.TextSize = 20
	spotTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	spotTitleLbl.Parent = rightSpotlightPanel
	addTextStroke(spotTitleLbl, 2.2)

	-- Selected Item Rarity / Subtitle ("RARE HITTER" -> "TIER 1 RESOURCE POD" or "MYTHIC DRONE • LV. 5")
	local spotRarityLbl = Instance.new("TextLabel")
	spotRarityLbl.Size = UDim2.new(1, -16, 0, 18)
	spotRarityLbl.Position = UDim2.new(0, 8, 0, 192)
	spotRarityLbl.BackgroundTransparency = 1
	spotRarityLbl.Text = "RESOURCE ROLL POD"
	spotRarityLbl.TextColor3 = Color3.fromRGB(125, 232, 255)
	spotRarityLbl.Font = Enum.Font.GothamBlack
	spotRarityLbl.TextSize = 12
	spotRarityLbl.Parent = rightSpotlightPanel
	addTextStroke(spotRarityLbl, 1.6)

	-- Selected Item Description / Stats Box
	local spotDescLbl = Instance.new("TextLabel")
	spotDescLbl.Size = UDim2.new(1, -24, 0, 62)
	spotDescLbl.Position = UDim2.new(0, 12, 0, 214)
	spotDescLbl.BackgroundTransparency = 1
	spotDescLbl.Text = "Rolls 1 random mining drone using Titanium Ore & Plasma Flux."
	spotDescLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	spotDescLbl.Font = Enum.Font.GothamBold
	spotDescLbl.TextSize = 12
	spotDescLbl.TextWrapped = true
	spotDescLbl.Parent = rightSpotlightPanel
	addTextStroke(spotDescLbl, 1.6)

	-- Secondary Action Button (Glossy Amber Gold Bevel)
	local spotSecondaryBtn = Instance.new("TextButton")
	spotSecondaryBtn.Size = UDim2.new(1, -28, 0, 38)
	spotSecondaryBtn.Position = UDim2.new(0, 14, 1, -104)
	spotSecondaryBtn.Text = "⚡ ROLL 3x DRONES"
	spotSecondaryBtn.Font = Enum.Font.GothamBlack
	spotSecondaryBtn.TextSize = 13
	spotSecondaryBtn.Parent = rightSpotlightPanel
	UITheme.StyleBevelButton(spotSecondaryBtn, "Gold", 10)

	-- Primary Big Emerald Teal Beveled Action Button at Bottom
	local spotPrimaryBtn = Instance.new("TextButton")
	spotPrimaryBtn.Size = UDim2.new(1, -28, 0, 50)
	spotPrimaryBtn.Position = UDim2.new(0, 14, 1, -58)
	spotPrimaryBtn.Text = "ROLL 1x (25 ⛏)"
	spotPrimaryBtn.Font = Enum.Font.GothamBlack
	spotPrimaryBtn.TextSize = 17
	spotPrimaryBtn.Parent = rightSpotlightPanel
	UITheme.StyleBevelButton(spotPrimaryBtn, "Teal", 12)

	updateDroneSpotlightPanel = function()
		local ownedDrones = currentState.Companions or {}
		local res = currentState.Resources or {}

		if selectedShowcaseItem.Kind == "Drone" and selectedShowcaseItem.Uid then
			local foundEntry: any = nil
			for _, entry in ipairs(ownedDrones) do
				if entry.Uid == selectedShowcaseItem.Uid then
					foundEntry = entry
					break
				end
			end
			if foundEntry then
				local cDef = PlanetConfig.Companions[foundEntry.Id]
				if cDef then
					local isGold = (foundEntry.IsGolden == true) or (foundEntry.Golden == true)
					local lvl = foundEntry.Level or 1
					local stats = PlanetConfig.GetDroneStats(foundEntry.Id, lvl, isGold)
					local rInfo = PlanetConfig.DroneRarities[cDef.Rarity]
					local rCol = isGold and Color3.fromRGB(255, 215, 65) or ((rInfo and rInfo.Color) or cDef.Color)

					spotlightViewportModel, spotlightViewportCam = populateDroneViewport(spotlightViewport, foundEntry.Id, isGold, lvl)
					spotTitleLbl.Text = (isGold and "★ " or "") .. cDef.Name
					spotRarityLbl.Text = string.format("%s  •  LV.%d/%d", string.upper(stats.RoleTag or cDef.Rarity), lvl, PlanetConfig.MaxDroneLevel or 25)
					spotRarityLbl.TextColor3 = rCol
					local styleLine = (stats.ProjectileStyle == "StickyBomb")
						and string.format("💣 %s Blast • Radius %d (Max %d)", PlanetConfig.FormatNumber(stats.BombBaseDamage), stats.BlastRadius, stats.MaxStickyBombs)
						or string.format("🔨 %s Drill • ⚔️ %s DMG (%.2fs)", PlanetConfig.FormatNumber(stats.DrillPower), PlanetConfig.FormatNumber(stats.Damage), stats.FireCooldown)
					spotDescLbl.Text = string.format(
						"%s\n🎯 %d Studs • x%d Shots • 📈 %.2fx Yield",
						styleLine,
						stats.Range,
						stats.ProjectilesPerShot,
						stats.YieldMult
					)

					spotPrimaryBtn.Text = foundEntry.Equipped and "✓ EQUIPPED (UNEQUIP)" or "EQUIP DRONE"
					local maxLvl = PlanetConfig.MaxDroneLevel or 25
					if lvl >= maxLvl then
						spotSecondaryBtn.Text = "✓ MAX LEVEL (" .. tostring(maxLvl) .. ")"
					else
						local upCost = PlanetConfig.GetDroneLevelUpCost(foundEntry.Id, lvl)
						spotSecondaryBtn.Text = "⬆️ LV." .. tostring(lvl + 1) .. " (" .. formatCost(upCost) .. ")"
					end
					return
				end
			end
		end

		-- Default / Pod Selection
		local podIdx = 1
		local chosenPod = PlanetConfig.CompanionPods[1]
		for i, p in ipairs(PlanetConfig.CompanionPods) do
			if p.Id == selectedShowcaseItem.Id then
				chosenPod = p
				podIdx = i
				break
			end
		end
		if chosenPod then
			local previewId = podCardPreviewDrones[podIdx] or "BasicDrone"
			spotlightViewportModel, spotlightViewportCam = populateDroneViewport(spotlightViewport, previewId, podIdx == 4, 1)
			spotTitleLbl.Text = chosenPod.Name:gsub("^[^%w]+", "")
			spotRarityLbl.Text = string.format("TIER %d BASIC DRONE POD (NO GEMS)", podIdx)
			spotRarityLbl.TextColor3 = chosenPod.Color
			spotDescLbl.Text = chosenPod.Description .. "\nCost: " .. formatCost(chosenPod.Cost or {})
			spotPrimaryBtn.Text = "ROLL 1x (" .. formatCost(chosenPod.Cost or {}) .. ")"
			spotSecondaryBtn.Text = "⚡ ROLL 3x DRONES"
		end
	end

	spotPrimaryBtn.MouseButton1Click:Connect(function()
		if selectedShowcaseItem.Kind == "Drone" and selectedShowcaseItem.Uid then
			playSFX(sfxClick, 0.35)
			CompanionActionEvent:FireServer("ToggleEquip", selectedShowcaseItem.Uid)
		else
			playSFX(sfxEvolve, 0.44)
			HatchCompanionPodEvent:FireServer(selectedShowcaseItem.Id, false)
		end
	end)

	spotSecondaryBtn.MouseButton1Click:Connect(function()
		if selectedShowcaseItem.Kind == "Drone" and selectedShowcaseItem.Uid then
			playSFX(sfxUpgrade, 0.38)
			CompanionActionEvent:FireServer("LevelUp", selectedShowcaseItem.Uid)
		else
			playSFX(sfxEvolve, 0.48)
			HatchCompanionPodEvent:FireServer(selectedShowcaseItem.Id, true)
		end
	end)

	updateDroneSpotlightPanel()
end

-- ============================================================================
-- 7C. BOOSTERS, PLAYTIME GIFTS & PROMO CODES PAGE (`boostsRewardsPage`)
-- ============================================================================
local giftButtonsUI: { [number]: { Btn: TextButton, StatusLbl: TextLabel } } = {}
local boosterButtonsUI: { [string]: { Btn: TextButton, TimerLbl: TextLabel } } = {}
do
	local bList = Instance.new("UIListLayout")
	bList.Padding = UDim.new(0, 12)
	bList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	bList.SortOrder = Enum.SortOrder.LayoutOrder
	bList.Parent = boostsRewardsPage

	local groupCard = Instance.new("Frame")
	groupCard.LayoutOrder = -5
	groupCard.Size = UDim2.new(1, -16, 0, 70)
	groupCard.BackgroundColor3 = Color3.fromRGB(24, 42, 76)
	groupCard.Parent = boostsRewardsPage
	addCorner(groupCard, 12)
	addBorderStroke(groupCard, Color3.fromRGB(88, 245, 165), 2.4)

	local grpTitle = Instance.new("TextLabel")
	grpTitle.Size = UDim2.new(1, -210, 0, 26)
	grpTitle.Position = UDim2.new(0, 14, 0, 8)
	grpTitle.BackgroundTransparency = 1
	grpTitle.Text = "⭐ JOIN GROUP COMMUNITY CHEST"
	grpTitle.TextColor3 = Color3.fromRGB(110, 255, 175)
	grpTitle.Font = Enum.Font.GothamBlack
	grpTitle.TextSize = 15
	grpTitle.TextXAlignment = Enum.TextXAlignment.Left
	grpTitle.Parent = groupCard
	addTextStroke(grpTitle, 1.5, UITheme.Outline)

	local grpDesc = Instance.new("TextLabel")
	grpDesc.Size = UDim2.new(1, -210, 0, 26)
	grpDesc.Position = UDim2.new(0, 14, 0, 34)
	grpDesc.BackgroundTransparency = 1
	grpDesc.Text = "Reward: +250 Star Gems, +150 Minerals & +1 Free Lucky Spin!"
	grpDesc.TextColor3 = Color3.fromRGB(220, 236, 255)
	grpDesc.Font = Enum.Font.GothamBold
	grpDesc.TextSize = 11
	grpDesc.TextXAlignment = Enum.TextXAlignment.Left
	grpDesc.Parent = groupCard

	local grpBtn = Instance.new("TextButton")
	grpBtn.Size = UDim2.new(0, 178, 0, 42)
	grpBtn.Position = UDim2.new(1, -190, 0.5, -21)
	grpBtn.Text = "CLAIM CHEST"
	grpBtn.Font = Enum.Font.GothamBlack
	grpBtn.TextSize = 13
	grpBtn.Parent = groupCard
	UITheme.StyleBevelButton(grpBtn, "Gold", 10)
	grpBtn.MouseButton1Click:Connect(function()
		playSFX(sfxUpgrade, 0.4)
		diepHUD.ClaimGroupReward:FireServer()
	end)
	diepHUD.GroupChestBtn = grpBtn

	local giftHdr = Instance.new("TextLabel")
	giftHdr.Size = UDim2.new(1, -16, 0, 22)
	giftHdr.BackgroundTransparency = 1
	giftHdr.Text = "SESSION PLAYTIME REWARDS (RESET EACH SESSION)"
	giftHdr.TextColor3 = Color3.fromRGB(255, 235, 95)
	giftHdr.Font = Enum.Font.GothamBlack
	giftHdr.TextSize = 13
	giftHdr.TextXAlignment = Enum.TextXAlignment.Left
	giftHdr.Parent = boostsRewardsPage
	addTextStroke(giftHdr, 1.5)

	local giftGridFrame = Instance.new("Frame")
	giftGridFrame.Size = UDim2.new(1, -16, 0, 168)
	giftGridFrame.BackgroundTransparency = 1
	giftGridFrame.Parent = boostsRewardsPage

	local gGrid = Instance.new("UIGridLayout")
	gGrid.CellSize = UDim2.new(0, 258, 0, 78)
	gGrid.CellPadding = UDim2.new(0, 10, 0, 10)
	gGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gGrid.Parent = giftGridFrame

	for _, gDef in ipairs(PlanetConfig.PlaytimeRewards) do
		local gCard = Instance.new("Frame")
		gCard.BackgroundColor3 = Color3.fromRGB(20, 32, 64)
		gCard.Parent = giftGridFrame
		addCorner(gCard, 10)
		addBorderStroke(gCard, Color3.fromRGB(10, 14, 24), 2.2)

		local gt = Instance.new("TextLabel")
		gt.Size = UDim2.new(1, -110, 0, 20)
		gt.Position = UDim2.new(0, 10, 0, 6)
		gt.BackgroundTransparency = 1
		gt.Text = "🎁 " .. (gDef.Label or gDef.Title or "Gift")
		gt.TextColor3 = Color3.fromRGB(255, 230, 105)
		gt.Font = Enum.Font.GothamBlack
		gt.TextSize = 12
		gt.TextXAlignment = Enum.TextXAlignment.Left
		gt.Parent = gCard
		addTextStroke(gt, 1.4)

		local gr = Instance.new("TextLabel")
		gr.Size = UDim2.new(1, -110, 0, 36)
		gr.Position = UDim2.new(0, 10, 0, 28)
		gr.BackgroundTransparency = 1
		gr.Text = gDef.RewardText or "Free Session Gift"
		gr.TextColor3 = Color3.fromRGB(125, 240, 185)
		gr.Font = Enum.Font.GothamBold
		gr.TextSize = 10
		gr.TextWrapped = true
		gr.TextXAlignment = Enum.TextXAlignment.Left
		gr.Parent = gCard

		local gBtn = Instance.new("TextButton")
		gBtn.Size = UDim2.new(0, 92, 0, 40)
		gBtn.Position = UDim2.new(1, -100, 0.5, -20)
		gBtn.BackgroundColor3 = Color3.fromRGB(45, 140, 220)
		gBtn.Text = "00:00"
		gBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		gBtn.Font = Enum.Font.GothamBlack
		gBtn.TextSize = 12
		gBtn.Parent = gCard
		addCorner(gBtn, 8)
		addBorderStroke(gBtn, Color3.fromRGB(10, 14, 24), 2.0)
		addTextStroke(gBtn, 1.5)

		gBtn.MouseButton1Click:Connect(function()
			playSFX(sfxUpgrade, 0.4)
			ClaimPlaytimeGiftEvent:FireServer(gDef.Id)
		end)

		giftButtonsUI[gDef.Id] = { Btn = gBtn, StatusLbl = gr }
	end

	local boostHdr = Instance.new("TextLabel")
	boostHdr.Size = UDim2.new(1, -16, 0, 22)
	boostHdr.BackgroundTransparency = 1
	boostHdr.Text = "TIMED OVERDRIVE BOOSTERS (STACK DURATION WITH STAR GEMS)"
	boostHdr.TextColor3 = Color3.fromRGB(255, 255, 255)
	boostHdr.Font = Enum.Font.GothamBlack
	boostHdr.TextSize = 13
	boostHdr.TextXAlignment = Enum.TextXAlignment.Left
	boostHdr.Parent = boostsRewardsPage
	addTextStroke(boostHdr, 1.5)

	local boostGridFrame = Instance.new("Frame")
	boostGridFrame.Size = UDim2.new(1, -16, 0, 178)
	boostGridFrame.BackgroundTransparency = 1
	boostGridFrame.Parent = boostsRewardsPage

	local bGrid = Instance.new("UIGridLayout")
	bGrid.CellSize = UDim2.new(0, 390, 0, 82)
	bGrid.CellPadding = UDim2.new(0, 12, 0, 10)
	bGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	bGrid.Parent = boostGridFrame

	for _, bDef in ipairs(PlanetConfig.Boosters) do
		local bCard = Instance.new("Frame")
		bCard.BackgroundColor3 = Color3.fromRGB(20, 32, 64)
		bCard.Parent = boostGridFrame
		addCorner(bCard, 10)
		addBorderStroke(bCard, Color3.fromRGB(10, 14, 24), 2.2)

		local bt = Instance.new("TextLabel")
		bt.Size = UDim2.new(1, -150, 0, 20)
		bt.Position = UDim2.new(0, 12, 0, 6)
		bt.BackgroundTransparency = 1
		bt.Text = bDef.Icon .. " " .. bDef.Name
		bt.TextColor3 = bDef.Color
		bt.Font = Enum.Font.GothamBlack
		bt.TextSize = 13
		bt.TextXAlignment = Enum.TextXAlignment.Left
		bt.Parent = bCard
		addTextStroke(bt, 1.4)

		local bd = Instance.new("TextLabel")
		bd.Size = UDim2.new(1, -150, 0, 24)
		bd.Position = UDim2.new(0, 12, 0, 28)
		bd.BackgroundTransparency = 1
		bd.Text = bDef.Description
		bd.TextColor3 = Color3.fromRGB(220, 232, 255)
		bd.Font = Enum.Font.GothamBold
		bd.TextSize = 10
		bd.TextWrapped = true
		bd.TextXAlignment = Enum.TextXAlignment.Left
		bd.Parent = bCard

		local bTimer = Instance.new("TextLabel")
		bTimer.Size = UDim2.new(1, -150, 0, 18)
		bTimer.Position = UDim2.new(0, 12, 0, 56)
		bTimer.BackgroundTransparency = 1
		bTimer.Text = "Inactive (+15m per purchase)"
		bTimer.TextColor3 = Color3.fromRGB(255, 220, 95)
		bTimer.Font = Enum.Font.GothamBold
		bTimer.TextSize = 10
		bTimer.TextXAlignment = Enum.TextXAlignment.Left
		bTimer.Parent = bCard

		local bBtn = Instance.new("TextButton")
		bBtn.Size = UDim2.new(0, 128, 0, 40)
		bBtn.Position = UDim2.new(1, -138, 0.5, -20)
		bBtn.BackgroundColor3 = Color3.fromRGB(88, 232, 44)
		bBtn.Text = string.format("💎 %d GEMS", bDef.GemCost)
		bBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		bBtn.Font = Enum.Font.GothamBlack
		bBtn.TextSize = 12
		bBtn.Parent = bCard
		addCorner(bBtn, 8)
		addBorderStroke(bBtn, Color3.fromRGB(10, 14, 24), 2.0)
		addTextStroke(bBtn, 1.6)

		bBtn.MouseButton1Click:Connect(function()
			playSFX(sfxUpgrade, 0.4)
			BuyBoosterEvent:FireServer(bDef.Id)
		end)

		boosterButtonsUI[bDef.Id] = { Btn = bBtn, TimerLbl = bTimer }
	end

	local codeCard = Instance.new("Frame")
	codeCard.Size = UDim2.new(1, -16, 0, 52)
	codeCard.BackgroundColor3 = Color3.fromRGB(20, 32, 64)
	codeCard.Parent = boostsRewardsPage
	addCorner(codeCard, 10)
	addBorderStroke(codeCard, Color3.fromRGB(10, 14, 24), 2.2)

	local codeLbl = Instance.new("TextLabel")
	codeLbl.Size = UDim2.new(0, 340, 1, 0)
	codeLbl.Position = UDim2.new(0, 14, 0, 0)
	codeLbl.BackgroundTransparency = 1
	codeLbl.Text = "CODES // DIEPIO, FREESPIN, COSMIC2026, STARFARER"
	codeLbl.TextColor3 = Color3.fromRGB(255, 230, 105)
	codeLbl.Font = Enum.Font.GothamBlack
	codeLbl.TextSize = 11
	codeLbl.TextXAlignment = Enum.TextXAlignment.Left
	codeLbl.Parent = codeCard
	addTextStroke(codeLbl, 1.4)

	local codeBox = Instance.new("TextBox")
	codeBox.Size = UDim2.new(0, 240, 0, 34)
	codeBox.Position = UDim2.new(1, -405, 0.5, -17)
	codeBox.BackgroundColor3 = Color3.fromRGB(12, 18, 34)
	codeBox.PlaceholderText = "Enter Code (e.g. COSMIC2026)"
	codeBox.Text = ""
	codeBox.TextColor3 = Color3.fromRGB(255, 255, 255)
	codeBox.Font = Enum.Font.GothamBold
	codeBox.TextSize = 12
	codeBox.Parent = codeCard
	addCorner(codeBox, 6)
	addBorderStroke(codeBox, Color3.fromRGB(8, 12, 22), 1.8)

	local redeemBtn = Instance.new("TextButton")
	redeemBtn.Size = UDim2.new(0, 145, 0, 34)
	redeemBtn.Position = UDim2.new(1, -154, 0.5, -17)
	redeemBtn.BackgroundColor3 = Color3.fromRGB(88, 232, 44)
	redeemBtn.Text = "REDEEM CODE"
	redeemBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	redeemBtn.Font = Enum.Font.GothamBlack
	redeemBtn.TextSize = 12
	redeemBtn.Parent = codeCard
	addCorner(redeemBtn, 6)
	addBorderStroke(redeemBtn, Color3.fromRGB(10, 14, 24), 2.0)
	addTextStroke(redeemBtn, 1.6)

	redeemBtn.MouseButton1Click:Connect(function()
		if #codeBox.Text > 0 then
			playSFX(sfxUpgrade, 0.4)
			RedeemPromoCodeEvent:FireServer(codeBox.Text)
			codeBox.Text = ""
		end
	end)
end

-- ============================================================================
-- 7D. DIEP.IO FIRST-PATH DRONE EVOLUTION TREE (`BasicDrone` -> 5 Drones at Lv.5)
-- ============================================================================
local dronePathCardsUI: { [string]: { Card: Frame, EvolveBtn: TextButton, Badge: TextLabel } } = {}
local dronePathHeaderLbl: TextLabel
do
	local pList = Instance.new("UIListLayout")
	pList.Padding = UDim.new(0, 10)
	pList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	pList.SortOrder = Enum.SortOrder.LayoutOrder
	pList.Parent = dronePathPage

	dronePathHeaderLbl = Instance.new("TextLabel")
	dronePathHeaderLbl.LayoutOrder = 1
	dronePathHeaderLbl.Size = UDim2.new(1, -16, 0, 26)
	dronePathHeaderLbl.BackgroundTransparency = 1
	dronePathHeaderLbl.Text = "🧬 DIEP.IO FIRST PATH • REACH LEVEL 5 TO EVOLVE YOUR BASIC DRONE!"
	dronePathHeaderLbl.TextColor3 = Color3.fromRGB(128, 255, 115)
	dronePathHeaderLbl.Font = Enum.Font.GothamBlack
	dronePathHeaderLbl.TextSize = 13
	dronePathHeaderLbl.TextXAlignment = Enum.TextXAlignment.Left
	dronePathHeaderLbl.Parent = dronePathPage
	addTextStroke(dronePathHeaderLbl, 1.5)

	-- Starter Root Node: Basic Drone
	local rootHolder = Instance.new("Frame")
	rootHolder.LayoutOrder = 2
	rootHolder.Size = UDim2.new(1, -16, 0, 88)
	rootHolder.BackgroundTransparency = 1
	rootHolder.Parent = dronePathPage

	local basicDef = PlanetConfig.Companions.BasicDrone
	local rootCard = Instance.new("Frame")
	rootCard.Size = UDim2.new(0, 420, 0, 84)
	rootCard.AnchorPoint = Vector2.new(0.5, 0)
	rootCard.Position = UDim2.new(0.5, 0, 0, 2)
	rootCard.BackgroundColor3 = Color3.fromRGB(18, 32, 66)
	rootCard.Parent = rootHolder
	addCorner(rootCard, 12)
	addBorderStroke(rootCard, basicDef.Color, 2.2)

	local rootVP = Instance.new("ViewportFrame")
	rootVP.Size = UDim2.new(0, 68, 0, 68)
	rootVP.Position = UDim2.new(0, 8, 0.5, -34)
	rootVP.BackgroundColor3 = Color3.fromRGB(10, 16, 34)
	rootVP.Parent = rootCard
	addCorner(rootVP, 8)
	populateDroneViewport(rootVP, "BasicDrone", false, 1)

	local rootTitle = Instance.new("TextLabel")
	rootTitle.Size = UDim2.new(1, -92, 0, 22)
	rootTitle.Position = UDim2.new(0, 84, 0, 8)
	rootTitle.BackgroundTransparency = 1
	rootTitle.Text = "🛸 STARTER NODE: " .. string.upper(basicDef.Name) .. " (LV.1)"
	rootTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	rootTitle.Font = Enum.Font.GothamBlack
	rootTitle.TextSize = 13
	rootTitle.TextXAlignment = Enum.TextXAlignment.Left
	rootTitle.Parent = rootCard
	addTextStroke(rootTitle, 1.5)

	local rootDesc = Instance.new("TextLabel")
	rootDesc.Size = UDim2.new(1, -92, 0, 46)
	rootDesc.Position = UDim2.new(0, 84, 0, 32)
	rootDesc.BackgroundTransparency = 1
	rootDesc.Text = basicDef.Description
	rootDesc.TextColor3 = Color3.fromRGB(195, 220, 255)
	rootDesc.Font = Enum.Font.GothamBold
	rootDesc.TextSize = 11
	rootDesc.TextWrapped = true
	rootDesc.TextXAlignment = Enum.TextXAlignment.Left
	rootDesc.Parent = rootCard

	local branchHdr = Instance.new("TextLabel")
	branchHdr.LayoutOrder = 3
	branchHdr.Size = UDim2.new(1, -16, 0, 22)
	branchHdr.BackgroundTransparency = 1
	branchHdr.Text = "▼  FULL 3-TIER DIEP.IO DRONE CLASS TREE (LV.5 -> LV.15 -> LV.30)  ▼"
	branchHdr.TextColor3 = Color3.fromRGB(255, 232, 115)
	branchHdr.Font = Enum.Font.GothamBlack
	branchHdr.TextSize = 12
	branchHdr.TextXAlignment = Enum.TextXAlignment.Center
	branchHdr.Parent = dronePathPage
	addTextStroke(branchHdr, 1.4)

	local function buildTierSection(orderBase: number, tierHeaderText: string, tierColor: Color3, idList: { string })
		local secHdr = Instance.new("TextLabel")
		secHdr.LayoutOrder = orderBase
		secHdr.Size = UDim2.new(1, -16, 0, 20)
		secHdr.BackgroundTransparency = 1
		secHdr.Text = tierHeaderText
		secHdr.TextColor3 = tierColor
		secHdr.Font = Enum.Font.GothamBlack
		secHdr.TextSize = 12
		secHdr.TextXAlignment = Enum.TextXAlignment.Left
		secHdr.Parent = dronePathPage
		addTextStroke(secHdr, 1.4)

		local gridHolder = Instance.new("Frame")
		gridHolder.LayoutOrder = orderBase + 1
		gridHolder.Size = UDim2.new(1, -12, 0, 140)
		gridHolder.AutomaticSize = Enum.AutomaticSize.Y
		gridHolder.BackgroundTransparency = 1
		gridHolder.Parent = dronePathPage

		local gl = Instance.new("UIGridLayout")
		gl.CellSize = UDim2.new(0, 258, 0, 136)
		gl.CellPadding = UDim2.new(0, 10, 0, 10)
		gl.HorizontalAlignment = Enum.HorizontalAlignment.Center
		gl.Parent = gridHolder

		for _, cId in ipairs(idList) do
			local cDef = PlanetConfig.Companions[cId]
			if cDef then
				local card = Instance.new("Frame")
				card.BackgroundColor3 = Color3.fromRGB(16, 26, 52)
				card.Parent = gridHolder
				addCorner(card, 12)
				addBorderStroke(card, cDef.Color, 2.0)

				local vp = Instance.new("ViewportFrame")
				vp.Size = UDim2.new(0, 68, 0, 68)
				vp.Position = UDim2.new(0, 8, 0, 8)
				vp.BackgroundColor3 = Color3.fromRGB(10, 16, 34)
				vp.Parent = card
				addCorner(vp, 8)
				populateDroneViewport(vp, cId, false, 1)

				local badge = Instance.new("TextLabel")
				badge.Size = UDim2.new(1, -86, 0, 15)
				badge.Position = UDim2.new(0, 82, 0, 6)
				badge.BackgroundTransparency = 1
				badge.Text = cDef.RoleTag or cDef.Rarity
				badge.TextColor3 = cDef.Color
				badge.Font = Enum.Font.GothamBlack
				badge.TextSize = 10
				badge.TextXAlignment = Enum.TextXAlignment.Left
				badge.Parent = card

				local tLbl = Instance.new("TextLabel")
				tLbl.Size = UDim2.new(1, -86, 0, 20)
				tLbl.Position = UDim2.new(0, 82, 0, 21)
				tLbl.BackgroundTransparency = 1
				tLbl.Text = cDef.Icon .. " " .. cDef.Name
				tLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
				tLbl.Font = Enum.Font.GothamBlack
				tLbl.TextSize = 13
				tLbl.TextXAlignment = Enum.TextXAlignment.Left
				tLbl.TextTruncate = Enum.TextTruncate.AtEnd
				tLbl.Parent = card
				addTextStroke(tLbl, 1.5)

				local descLbl = Instance.new("TextLabel")
				descLbl.Size = UDim2.new(1, -86, 0, 36)
				descLbl.Position = UDim2.new(0, 82, 0, 41)
				descLbl.BackgroundTransparency = 1
				descLbl.Text = cDef.Description
				descLbl.TextColor3 = Color3.fromRGB(195, 214, 240)
				descLbl.Font = Enum.Font.GothamMedium
				descLbl.TextSize = 9
				descLbl.TextWrapped = true
				descLbl.TextXAlignment = Enum.TextXAlignment.Left
				descLbl.Parent = card

				local parentDef = cDef.ParentId and PlanetConfig.Companions[cDef.ParentId]
				local subTreeHint = Instance.new("TextLabel")
				subTreeHint.Size = UDim2.new(1, -16, 0, 14)
				subTreeHint.Position = UDim2.new(0, 8, 1, -50)
				subTreeHint.BackgroundTransparency = 1
				subTreeHint.Text = parentDef and ("From: " .. parentDef.Name) or "Starter Branch"
				subTreeHint.TextColor3 = Color3.fromRGB(165, 195, 235)
				subTreeHint.Font = Enum.Font.GothamBold
				subTreeHint.TextSize = 9
				subTreeHint.TextXAlignment = Enum.TextXAlignment.Left
				subTreeHint.Parent = card

				local evolveBtn = Instance.new("TextButton")
				evolveBtn.Size = UDim2.new(1, -16, 0, 30)
				evolveBtn.Position = UDim2.new(0, 8, 1, -34)
				evolveBtn.BackgroundColor3 = Color3.fromRGB(72, 225, 58)
				evolveBtn.Text = "UNLOCKS @ LV." .. tostring(cDef.UnlockLevel or 5)
				evolveBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
				evolveBtn.Font = Enum.Font.GothamBlack
				evolveBtn.TextSize = 11
				evolveBtn.Parent = card
				addCorner(evolveBtn, 7)
				addBorderStroke(evolveBtn, Color3.fromRGB(10, 14, 24), 1.8)
				addTextStroke(evolveBtn, 1.4)

				local cidCopy = cId
				evolveBtn.MouseButton1Click:Connect(function()
					playSFX(sfxEvolve, 0.45)
					EvolveDronePathEvent:FireServer(cidCopy)
				end)

				dronePathCardsUI[cId] = { Card = card, EvolveBtn = evolveBtn, Badge = badge }
			end
		end
	end

	buildTierSection(4, "TIER 1 (LV.5) — 5 CORE PLAYSTYLES", Color3.fromRGB(95, 235, 255), PlanetConfig.FirstPathDroneOrder or { "RapidPulse", "HeavyCannon", "LongRangeScout", "SpreadShot", "StickyBomber" })
	buildTierSection(6, "TIER 2 (LV.15) — SPECIALIZED BRANCHES", Color3.fromRGB(255, 195, 68), PlanetConfig.Tier2DroneOrder or { "TwinDrone", "DestroyerDrone", "SniperDrone", "FlankDrone", "TrapperDrone" })
	buildTierSection(8, "TIER 3 (LV.30) — APEX ENDGAME DRONES", Color3.fromRGB(247, 117, 214), PlanetConfig.Tier3DroneOrder or { "TripletDrone", "StreamlinerDrone", "AnnihilatorDrone", "HybridDrone", "RangerDrone", "StalkerDrone", "PentaShotDrone", "OctoDrone", "MegaC4Drone", "ClusterSapperDrone" })
end

-- ============================================================================
-- 8. LEFT-SIDE 2x4 ILLUSTRATED BEVELED BUTTON GRID (Matching SHOP / LOCKER / QUESTS / DAILY / AFK / SETTINGS)
-- ============================================================================
local proximityPromptBtn = Instance.new("TextButton")
proximityPromptBtn.Name = "MachineProximityPrompt"
proximityPromptBtn.Size = UDim2.new(0, 440, 0, 42)
proximityPromptBtn.AnchorPoint = Vector2.new(0.5, 1)
proximityPromptBtn.Position = UDim2.new(0.5, 0, 1, -152)
proximityPromptBtn.BackgroundColor3 = Color3.fromRGB(24, 38, 76)
proximityPromptBtn.Text = "[E] ACCESS TERMINAL"
proximityPromptBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
proximityPromptBtn.Font = Enum.Font.GothamBlack
proximityPromptBtn.TextSize = 14
proximityPromptBtn.Visible = false
proximityPromptBtn.Parent = inGameHUD
addCorner(proximityPromptBtn, 10)
local proxStroke = addBorderStroke(proximityPromptBtn, Color3.fromRGB(10, 14, 24), 2.8)
addTextStroke(proximityPromptBtn, 1.8)

-- Sticky Bomb Manual Detonate Button (Shows right above the 5 Drone Slots whenever bombs are planted!)
local detonateBombsBtn = Instance.new("TextButton")
detonateBombsBtn.Name = "DetonateStickyBombsButton"
detonateBombsBtn.Size = UDim2.new(0, 290, 0, 40)
detonateBombsBtn.AnchorPoint = Vector2.new(0.5, 1)
detonateBombsBtn.Position = UDim2.new(0.5, 0, 1, -104)
detonateBombsBtn.Text = "💥 DETONATE ALL [R] (0 BOMBS)"
detonateBombsBtn.Font = Enum.Font.GothamBlack
detonateBombsBtn.TextSize = 14
detonateBombsBtn.Visible = false
detonateBombsBtn.ZIndex = 7
detonateBombsBtn.Parent = inGameHUD
UITheme.StyleBevelButton(detonateBombsBtn, "Red", 11)
addTextStroke(detonateBombsBtn, 1.8, UITheme.Outline)
detonateBombsBtn.Position = UDim2.new(0.5, 0, 1, -138)

detonateBombsBtn.MouseButton1Click:Connect(function()
	diepHUD.PlayKenneySFX("explosionCrunch_000.ogg", 0.45, 1.0)
	DetonateStickyBombsEvent:FireServer()
end)

-- Build Planet HP Bar, Hub Launch Banner & Live Top-10 Diep.io Leaderboard inside isolated `do ... end`
do
	-- 1) Planet HP / Shield Bar (right above bottom drone slots!)
	local hpFrame = Instance.new("Frame")
	hpFrame.Name = "PlanetHPBarFrame"
	hpFrame.Size = UDim2.new(0, 324, 0, 26)
	hpFrame.AnchorPoint = Vector2.new(0.5, 1)
	hpFrame.Position = UDim2.new(0.5, 0, 1, -104)
	hpFrame.Visible = false
	hpFrame.Parent = inGameHUD
	UITheme.StyleSlatePanel(hpFrame, 9)

	local hpBg = Instance.new("Frame")
	hpBg.Size = UDim2.new(1, -10, 1, -10)
	hpBg.Position = UDim2.new(0, 5, 0, 5)
	hpBg.BackgroundColor3 = UITheme.InsetBg
	hpBg.BorderSizePixel = 0
	hpBg.Parent = hpFrame
	addCorner(hpBg, 6)

	local hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = Color3.fromRGB(68, 232, 138)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBg
	addCorner(hpFill, 6)

	local hpLbl = Instance.new("TextLabel")
	hpLbl.Size = UDim2.fromScale(1, 1)
	hpLbl.BackgroundTransparency = 1
	hpLbl.Text = "HP: 120 / 120"
	hpLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	hpLbl.Font = Enum.Font.GothamBlack
	hpLbl.TextSize = 12
	hpLbl.ZIndex = 4
	hpLbl.Parent = hpFrame
	addTextStroke(hpLbl, 1.6, UITheme.Outline)

	diepHUD.HPBarFrame = hpFrame
	diepHUD.HPBarFill = hpFill
	diepHUD.HPBarText = hpLbl

	-- 1B) Auto-Fire [E] Toggle Pill beside HP Bar (sleek dark-glass style)
	local autoFireBtn = Instance.new("TextButton")
	autoFireBtn.Name = "AutoFireToggleBtn"
	autoFireBtn.Size = UDim2.new(0, 142, 0, 28)
	autoFireBtn.AnchorPoint = Vector2.new(1, 1)
	autoFireBtn.Position = UDim2.new(0.5, -172, 1, -104)
	autoFireBtn.Text = "🎯 AUTO: OFF [E]"
	autoFireBtn.Font = Enum.Font.GothamBlack
	autoFireBtn.TextSize = 10
	autoFireBtn.Visible = false
	autoFireBtn.Parent = inGameHUD
	local autoFireStroke = UITheme.StyleBevelButton(autoFireBtn, "Slate", 9)
	autoFireBtn.TextColor3 = Color3.fromRGB(205, 224, 248)

	diepHUD.AutoFireBtn = autoFireBtn
	diepHUD.UpdateAutoFireVisual = function()
		local isOn = diepHUD.AutoFireEnabled == true
		autoFireBtn.Text = isOn and "🎯 AUTO: ON [E]" or "🎯 AUTO: OFF [E]"
		autoFireStroke.Color = isOn and Color3.fromRGB(242, 200, 88) or UITheme.Outline
		autoFireBtn.TextColor3 = isOn and Color3.fromRGB(255, 230, 138) or Color3.fromRGB(205, 224, 248)
	end
	autoFireBtn.MouseButton1Click:Connect(function()
		playSFX(sfxClick, 0.25)
		diepHUD.AutoFireEnabled = not (diepHUD.AutoFireEnabled == true)
		diepHUD.UpdateAutoFireVisual()
	end)

	-- 1C) Cosmic Overdrive [V] Charge Pill (symmetrical right side above hotbar)
	local odFrame = Instance.new("TextButton")
	odFrame.Name = "OverdriveBarBtn"
	odFrame.Size = UDim2.new(0, 174, 0, 28)
	odFrame.AnchorPoint = Vector2.new(0, 1)
	odFrame.Position = UDim2.new(0.5, 172, 1, -104)
	odFrame.Text = ""
	odFrame.AutoButtonColor = false
	odFrame.Visible = false
	odFrame.Parent = inGameHUD
	UITheme.StyleSlatePanel(odFrame, 9)

	local odBg = Instance.new("Frame")
	odBg.Size = UDim2.new(1, -6, 1, -6)
	odBg.Position = UDim2.new(0, 3, 0, 3)
	odBg.BackgroundColor3 = UITheme.InsetBg
	odBg.BorderSizePixel = 0
	odBg.Parent = odFrame
	addCorner(odBg, 6)

	local odFill = Instance.new("Frame")
	odFill.Size = UDim2.fromScale(0, 1)
	odFill.BackgroundColor3 = Color3.fromRGB(255, 195, 55)
	odFill.BorderSizePixel = 0
	odFill.Parent = odBg
	addCorner(odFill, 6)

	local odLbl = Instance.new("TextLabel")
	odLbl.Size = UDim2.fromScale(1, 1)
	odLbl.BackgroundTransparency = 1
	odLbl.Text = "⚡ OVERDRIVE: 0%"
	odLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	odLbl.Font = Enum.Font.GothamBlack
	odLbl.TextSize = 10
	odLbl.ZIndex = 4
	odLbl.Parent = odFrame
	addTextStroke(odLbl, 1.4, UITheme.Outline)

	odFrame.MouseButton1Click:Connect(function()
		if currentState.InSpaceArena and (not is2DMenuActive()) then
			diepHUD.ActivateOverdrive:FireServer()
		end
	end)
	diepHUD.OverdriveBtn = odFrame
	diepHUD.OverdriveFill = odFill
	diepHUD.OverdriveLbl = odLbl

	-- 1D) Server-Wide 2x XP & Gems Event Pill
	local sbBanner = Instance.new("Frame")
	sbBanner.Name = "ServerBoostBanner"
	sbBanner.Size = UDim2.new(0, 356, 0, 24)
	sbBanner.AnchorPoint = Vector2.new(0.5, 0)
	sbBanner.Position = UDim2.new(0.5, 0, 0, 46)
	sbBanner.BackgroundColor3 = Color3.fromRGB(48, 30, 8)
	sbBanner.Visible = false
	sbBanner.ZIndex = 9
	sbBanner.Parent = inGameHUD
	addCorner(sbBanner, 8)
	addBorderStroke(sbBanner, Color3.fromRGB(255, 205, 55), 2.0)

	local sbLbl = Instance.new("TextLabel")
	sbLbl.Size = UDim2.fromScale(1, 1)
	sbLbl.BackgroundTransparency = 1
	sbLbl.Text = "🌐 SERVER 2x XP & GEMS • 15:00"
	sbLbl.TextColor3 = Color3.fromRGB(255, 232, 110)
	sbLbl.Font = Enum.Font.GothamBlack
	sbLbl.TextSize = 11
	sbLbl.ZIndex = 10
	sbLbl.Parent = sbBanner
	addTextStroke(sbLbl, 1.3, UITheme.Outline)

	diepHUD.ServerBoostBanner = sbBanner
	diepHUD.ServerBoostLbl = sbLbl
	diepHUD.ServerBoostSync.OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" then
			local rem = tonumber(payload.Remaining) or 0
			diepHUD.ServerBoostEndsAt = os.clock() + math.max(0, rem)
			diepHUD.ServerBoostActivator = tostring(payload.Activator or "")
		end
	end)

	-- 2) Walkable Hub Launch Banner (sleek dark-glass pill with warm gold border)
	local hubBanner = Instance.new("TextButton")
	hubBanner.Name = "HubLaunchBannerBtn"
	hubBanner.Size = UDim2.new(0, 276, 0, 40)
	hubBanner.AnchorPoint = Vector2.new(0.5, 0)
	hubBanner.Position = UDim2.new(0.5, 0, 0, 48)
	hubBanner.BackgroundColor3 = Color3.fromRGB(16, 25, 42)
	hubBanner.BackgroundTransparency = 0.10
	hubBanner.AutoButtonColor = false
	hubBanner.Text = "🚀 ENTER SPACE ARENA"
	hubBanner.TextColor3 = Color3.fromRGB(255, 232, 148)
	hubBanner.Font = Enum.Font.GothamBlack
	hubBanner.TextSize = 15
	hubBanner.ZIndex = 10
	hubBanner.Visible = true
	hubBanner.Parent = inGameHUD
	addCorner(hubBanner, 14)
	local hbStroke = addBorderStroke(hubBanner, Color3.fromRGB(242, 200, 88), 1.6)
	hbStroke.Transparency = 0.10
	addTextStroke(hubBanner, 1.2, UITheme.Outline)
	hubBanner.MouseEnter:Connect(function()
		hubBanner.BackgroundColor3 = Color3.fromRGB(26, 38, 62)
		hbStroke.Color = Color3.fromRGB(255, 224, 130)
	end)
	hubBanner.MouseLeave:Connect(function()
		hubBanner.BackgroundColor3 = Color3.fromRGB(16, 25, 42)
		hbStroke.Color = Color3.fromRGB(242, 200, 88)
	end)
	hubBanner.MouseButton1Click:Connect(function()
		diepHUD.PlayKenneySFX("doorOpen_000.ogg", 0.45, 1.0)
		diepHUD.EnterSpaceArena:FireServer()
	end)
	diepHUD.HubLaunchBanner = hubBanner

	-- 3) Live Top-10 Diep.io Leaderboard (Top-Right, cleanly below Currency Pills)
	local lbFrame = Instance.new("Frame")
	lbFrame.Name = "Top10Leaderboard"
	lbFrame.Size = UDim2.new(0, 224, 0, 224)
	lbFrame.AnchorPoint = Vector2.new(1, 0)
	lbFrame.Position = UDim2.new(1, -14, 0, 52)
	lbFrame.ZIndex = 5
	lbFrame.Parent = inGameHUD
	UITheme.StyleSlatePanel(lbFrame, 14)

	local _, lbHdrLbl = UITheme.BuildBlueHeaderBar(lbFrame, "TOP 10 PLANETS", 30, nil)
	lbHdrLbl.TextSize = 12

	local lbRowsHolder = Instance.new("Frame")
	lbRowsHolder.Size = UDim2.new(1, -14, 1, -34)
	lbRowsHolder.Position = UDim2.new(0, 7, 0, 28)
	lbRowsHolder.BackgroundTransparency = 1
	lbRowsHolder.ZIndex = 6
	lbRowsHolder.Parent = lbFrame

	local lbList = Instance.new("UIListLayout")
	lbList.Padding = UDim.new(0, 2)
	lbList.SortOrder = Enum.SortOrder.LayoutOrder
	lbList.Parent = lbRowsHolder

	local rows: { { Row: Frame, RankLbl: TextLabel, NameLbl: TextLabel, ScoreLbl: TextLabel } } = {}
	for r = 1, 10 do
		local row = Instance.new("Frame")
		row.LayoutOrder = r
		row.Size = UDim2.new(1, 0, 0, 17)
		row.BackgroundColor3 = UITheme.InsetBg
		row.BackgroundTransparency = 0.25
		row.Visible = false
		row.ZIndex = 7
		row.Parent = lbRowsHolder
		addCorner(row, 4)

		local rankLbl = Instance.new("TextLabel")
		rankLbl.Size = UDim2.new(0, 24, 1, 0)
		rankLbl.Position = UDim2.new(0, 3, 0, 0)
		rankLbl.BackgroundTransparency = 1
		rankLbl.Text = "#" .. r
		rankLbl.TextColor3 = Color3.fromRGB(255, 212, 75)
		rankLbl.Font = Enum.Font.GothamBlack
		rankLbl.TextSize = 10
		rankLbl.TextXAlignment = Enum.TextXAlignment.Left
		rankLbl.ZIndex = 8
		rankLbl.Parent = row

		local nLbl = Instance.new("TextLabel")
		nLbl.Size = UDim2.new(1, -78, 1, 0)
		nLbl.Position = UDim2.new(0, 26, 0, 0)
		nLbl.BackgroundTransparency = 1
		nLbl.Text = ""
		nLbl.TextColor3 = Color3.fromRGB(235, 245, 255)
		nLbl.Font = Enum.Font.GothamBold
		nLbl.TextSize = 10
		nLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nLbl.TextXAlignment = Enum.TextXAlignment.Left
		nLbl.ZIndex = 8
		nLbl.Parent = row

		local sLbl = Instance.new("TextLabel")
		sLbl.Size = UDim2.new(0, 50, 1, 0)
		sLbl.Position = UDim2.new(1, -53, 0, 0)
		sLbl.BackgroundTransparency = 1
		sLbl.Text = ""
		sLbl.TextColor3 = Color3.fromRGB(110, 245, 175)
		sLbl.Font = Enum.Font.GothamBlack
		sLbl.TextSize = 10
		sLbl.TextXAlignment = Enum.TextXAlignment.Right
		sLbl.ZIndex = 8
		sLbl.Parent = row

		rows[r] = { Row = row, RankLbl = rankLbl, NameLbl = nLbl, ScoreLbl = sLbl }
	end

	diepHUD.LeaderboardFrame = lbFrame
	diepHUD.LeaderboardSync.OnClientEvent:Connect(function(topList: any, kingInfo: any)
		diepHUD.KingInfo = kingInfo
		if type(topList) ~= "table" then
			return
		end
		for i = 1, 10 do
			local rec = topList[i]
			local rUI = rows[i]
			if rec and rUI then
				rUI.Row.Visible = true
				local isMe = (rec.UserId == localPlayer.UserId)
				rUI.Row.BackgroundColor3 = isMe and Color3.fromRGB(36, 72, 118) or UITheme.InsetBg
				rUI.NameLbl.Text = string.format("%s (Lv.%d)", tostring(rec.Name or "Player"), tonumber(rec.Level) or 1)
				rUI.NameLbl.TextColor3 = isMe and Color3.fromRGB(255, 232, 120) or Color3.fromRGB(235, 245, 255)
				rUI.ScoreLbl.Text = PlanetConfig.FormatNumber(tonumber(rec.Score) or 0)
			elseif rUI then
				rUI.Row.Visible = false
			end
		end
	end)
end

-- ============================================================================
-- 7B. INTERACTIVE TUTORIAL CARD, CONTRACTS MINI-TRACKER, BOSS BAR, COMPASS & COMBO BADGE
-- ============================================================================
do
	-- 1) Interactive 7-Step Tutorial Spotlight Card (Bottom-Left) + 3D Hub Guide Beam
	local tutFrame = Instance.new("Frame")
	tutFrame.Name = "AcademyTutorialCard"
	tutFrame.Size = UDim2.new(0, 254, 0, 134)
	tutFrame.AnchorPoint = Vector2.new(0, 1)
	tutFrame.Position = UDim2.new(0, 16, 1, -16)
	tutFrame.ZIndex = 7
	tutFrame.Parent = inGameHUD
	UITheme.StyleSlatePanel(tutFrame, 12)

	local tutStepPill = Instance.new("TextLabel")
	tutStepPill.Size = UDim2.new(1, -66, 0, 20)
	tutStepPill.Position = UDim2.new(0, 10, 0, 7)
	tutStepPill.BackgroundTransparency = 1
	tutStepPill.Text = "📘 GUIDE • STEP 1 / 7"
	tutStepPill.TextColor3 = Color3.fromRGB(88, 235, 255)
	tutStepPill.Font = Enum.Font.GothamBlack
	tutStepPill.TextSize = 11
	tutStepPill.TextXAlignment = Enum.TextXAlignment.Left
	tutStepPill.ZIndex = 8
	tutStepPill.Parent = tutFrame

	local tutSkipBtn = Instance.new("TextButton")
	tutSkipBtn.Size = UDim2.new(0, 48, 0, 20)
	tutSkipBtn.Position = UDim2.new(1, -56, 0, 7)
	tutSkipBtn.Text = "SKIP"
	tutSkipBtn.Font = Enum.Font.GothamBlack
	tutSkipBtn.TextSize = 9
	tutSkipBtn.ZIndex = 9
	tutSkipBtn.Parent = tutFrame
	UITheme.StyleBevelButton(tutSkipBtn, "Slate", 6)
	tutSkipBtn.MouseButton1Click:Connect(function()
		diepHUD.PlayAudio("UIClick")
		diepHUD.TutorialAction:FireServer("Skip")
	end)

	local tutTitle = Instance.new("TextLabel")
	tutTitle.Size = UDim2.new(1, -20, 0, 18)
	tutTitle.Position = UDim2.new(0, 10, 0, 27)
	tutTitle.BackgroundTransparency = 1
	tutTitle.Text = "Launch Into the Space Arena"
	tutTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	tutTitle.Font = Enum.Font.GothamBlack
	tutTitle.TextSize = 12
	tutTitle.TextXAlignment = Enum.TextXAlignment.Left
	tutTitle.TextTruncate = Enum.TextTruncate.AtEnd
	tutTitle.ZIndex = 8
	tutTitle.Parent = tutFrame
	addTextStroke(tutTitle, 1.4, UITheme.Outline)

	local tutDesc = Instance.new("TextLabel")
	tutDesc.Size = UDim2.new(1, -20, 0, 40)
	tutDesc.Position = UDim2.new(0, 10, 0, 46)
	tutDesc.BackgroundTransparency = 1
	tutDesc.Text = ""
	tutDesc.TextColor3 = Color3.fromRGB(205, 224, 250)
	tutDesc.Font = Enum.Font.GothamMedium
	tutDesc.TextSize = 10
	tutDesc.TextWrapped = true
	tutDesc.TextXAlignment = Enum.TextXAlignment.Left
	tutDesc.ZIndex = 8
	tutDesc.Parent = tutFrame

	local tutBarTrack = Instance.new("Frame")
	tutBarTrack.Size = UDim2.new(1, -20, 0, 8)
	tutBarTrack.Position = UDim2.new(0, 10, 0, 90)
	tutBarTrack.BackgroundColor3 = UITheme.InsetBg
	tutBarTrack.ZIndex = 8
	tutBarTrack.Parent = tutFrame
	addCorner(tutBarTrack, 4)

	local tutBarFill = Instance.new("Frame")
	tutBarFill.Size = UDim2.fromScale(0.14, 1)
	tutBarFill.BackgroundColor3 = Color3.fromRGB(72, 240, 158)
	tutBarFill.ZIndex = 9
	tutBarFill.Parent = tutBarTrack
	addCorner(tutBarFill, 4)

	local tutFooter = Instance.new("TextLabel")
	tutFooter.Size = UDim2.new(1, -20, 0, 20)
	tutFooter.Position = UDim2.new(0, 10, 1, -26)
	tutFooter.BackgroundTransparency = 1
	tutFooter.Text = "🎁 +100 Ore • +25 💎"
	tutFooter.TextColor3 = Color3.fromRGB(255, 224, 92)
	tutFooter.Font = Enum.Font.GothamBlack
	tutFooter.TextSize = 10
	tutFooter.TextXAlignment = Enum.TextXAlignment.Left
	tutFooter.TextTruncate = Enum.TextTruncate.AtEnd
	tutFooter.ZIndex = 8
	tutFooter.Parent = tutFrame

	-- 2) Collapsible Galactic Contracts HUD Mini-Tracker (Below Top-Right Leaderboard)
	local miniTracker = Instance.new("Frame")
	miniTracker.Name = "ContractsMiniTracker"
	miniTracker.Size = UDim2.new(0, 224, 0, 148)
	miniTracker.AnchorPoint = Vector2.new(1, 0)
	miniTracker.Position = UDim2.new(1, -14, 0, 284)
	miniTracker.ZIndex = 5
	miniTracker.Parent = inGameHUD
	UITheme.StyleSlatePanel(miniTracker, 12)

	local miniHdr = Instance.new("TextButton")
	miniHdr.Size = UDim2.new(1, -12, 0, 24)
	miniHdr.Position = UDim2.new(0, 6, 0, 4)
	miniHdr.BackgroundTransparency = 1
	miniHdr.Text = "🎯 GALACTIC CONTRACTS   [—]"
	miniHdr.TextColor3 = Color3.fromRGB(255, 222, 95)
	miniHdr.Font = Enum.Font.GothamBlack
	miniHdr.TextSize = 10
	miniHdr.TextXAlignment = Enum.TextXAlignment.Left
	miniHdr.ZIndex = 6
	miniHdr.Parent = miniTracker

	local miniCollapsed = false
	local miniRowsBox = Instance.new("Frame")
	miniRowsBox.Size = UDim2.new(1, -12, 1, -32)
	miniRowsBox.Position = UDim2.new(0, 6, 0, 28)
	miniRowsBox.BackgroundTransparency = 1
	miniRowsBox.ZIndex = 6
	miniRowsBox.Parent = miniTracker

	miniHdr.MouseButton1Click:Connect(function()
		diepHUD.PlayAudio("UIClick")
		miniCollapsed = not miniCollapsed
		miniRowsBox.Visible = not miniCollapsed
		miniTracker.Size = miniCollapsed and UDim2.new(0, 224, 0, 32) or UDim2.new(0, 224, 0, 148)
		miniHdr.Text = miniCollapsed and "🎯 GALACTIC CONTRACTS   [+]" or "🎯 GALACTIC CONTRACTS   [—]"
	end)

	local miniRows: { any } = {}
	for slot = 1, 3 do
		local rFrame = Instance.new("Frame")
		rFrame.Size = UDim2.new(1, 0, 0, 36)
		rFrame.Position = UDim2.new(0, 0, 0, (slot - 1) * 38)
		rFrame.BackgroundColor3 = UITheme.InsetBg
		rFrame.BackgroundTransparency = 0.2
		rFrame.ZIndex = 7
		rFrame.Parent = miniRowsBox
		addCorner(rFrame, 7)

		local rTitle = Instance.new("TextLabel")
		rTitle.Size = UDim2.new(1, -68, 0, 16)
		rTitle.Position = UDim2.new(0, 6, 0, 3)
		rTitle.BackgroundTransparency = 1
		rTitle.Text = "Contract"
		rTitle.TextColor3 = Color3.fromRGB(235, 245, 255)
		rTitle.Font = Enum.Font.GothamBold
		rTitle.TextSize = 10
		rTitle.TextXAlignment = Enum.TextXAlignment.Left
		rTitle.TextTruncate = Enum.TextTruncate.AtEnd
		rTitle.ZIndex = 8
		rTitle.Parent = rFrame

		local rProg = Instance.new("TextLabel")
		rProg.Size = UDim2.new(1, -68, 0, 12)
		rProg.Position = UDim2.new(0, 6, 0, 20)
		rProg.BackgroundTransparency = 1
		rProg.Text = "0 / 1"
		rProg.TextColor3 = Color3.fromRGB(130, 225, 255)
		rProg.Font = Enum.Font.GothamBlack
		rProg.TextSize = 9
		rProg.TextXAlignment = Enum.TextXAlignment.Left
		rProg.ZIndex = 8
		rProg.Parent = rFrame

		local rBtn = Instance.new("TextButton")
		rBtn.Size = UDim2.new(0, 56, 0, 24)
		rBtn.Position = UDim2.new(1, -60, 0.5, -12)
		rBtn.Text = "VIEW"
		rBtn.Font = Enum.Font.GothamBlack
		rBtn.TextSize = 9
		rBtn.ZIndex = 9
		rBtn.Parent = rFrame
		UITheme.StyleBevelButton(rBtn, "Slate", 6)

		local slotCopy = slot
		rBtn.MouseButton1Click:Connect(function()
			diepHUD.PlayAudio("UIClick")
			local c = currentState.Contracts and currentState.Contracts[slotCopy]
			if c and c.Completed then
				diepHUD.ClaimContract:FireServer(slotCopy)
			else
				toggleTab("Contracts", "CONTRACTS & STAR MASTERY")
			end
		end)

		miniRows[slot] = { Title = rTitle, Prog = rProg, Btn = rBtn }
	end

	-- 3) Bounty Hunter Edge Compass Pill (Space Arena: #1 King + World Boss Distance & Direction)
	local compassPill = Instance.new("Frame")
	compassPill.Name = "BountyHunterCompassPill"
	compassPill.Size = UDim2.new(0, 390, 0, 24)
	compassPill.AnchorPoint = Vector2.new(0.5, 0)
	compassPill.Position = UDim2.new(0.5, 0, 0, 46)
	compassPill.Visible = false
	compassPill.ZIndex = 6
	compassPill.Parent = inGameHUD
	UITheme.StyleSlatePanel(compassPill, 8)

	local compassLbl = Instance.new("TextLabel")
	compassLbl.Size = UDim2.new(1, -12, 1, 0)
	compassLbl.Position = UDim2.new(0, 6, 0, 0)
	compassLbl.BackgroundTransparency = 1
	compassLbl.Text = "🧭 SCANNING DEEP SPACE..."
	compassLbl.TextColor3 = Color3.fromRGB(235, 245, 255)
	compassLbl.Font = Enum.Font.GothamBlack
	compassLbl.TextSize = 10
	compassLbl.ZIndex = 7
	compassLbl.Parent = compassPill

	-- 4) World Boss Warning / Live HP Bar (Top-Center below Compass — Two-Row Layout, Zero Clipping!)
	local bossBar = Instance.new("Frame")
	bossBar.Name = "WorldBossEventBar"
	bossBar.Size = UDim2.new(0, 420, 0, 46)
	bossBar.AnchorPoint = Vector2.new(0.5, 0)
	bossBar.Position = UDim2.new(0.5, 0, 0, 70)
	bossBar.Visible = false
	bossBar.ZIndex = 6
	bossBar.Parent = inGameHUD
	UITheme.StyleSlatePanel(bossBar, 10)

	local bossNameLbl = Instance.new("TextLabel")
	bossNameLbl.Name = "BossNameLabel"
	bossNameLbl.Size = UDim2.new(0.56, -10, 0, 17)
	bossNameLbl.Position = UDim2.new(0, 10, 0, 3)
	bossNameLbl.BackgroundTransparency = 1
	bossNameLbl.Text = "☠️ COSMIC BOSS"
	bossNameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	bossNameLbl.Font = Enum.Font.GothamBlack
	bossNameLbl.TextSize = 11
	bossNameLbl.TextXAlignment = Enum.TextXAlignment.Left
	bossNameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	bossNameLbl.ZIndex = 9
	bossNameLbl.Parent = bossBar
	addTextStroke(bossNameLbl, 1.4, UITheme.Outline)

	local bossStatusLbl = Instance.new("TextLabel")
	bossStatusLbl.Name = "BossStatusLabel"
	bossStatusLbl.Size = UDim2.new(0.44, -10, 0, 17)
	bossStatusLbl.Position = UDim2.new(0.56, 0, 0, 3)
	bossStatusLbl.BackgroundTransparency = 1
	bossStatusLbl.Text = ""
	bossStatusLbl.TextColor3 = Color3.fromRGB(115, 232, 255)
	bossStatusLbl.Font = Enum.Font.GothamBlack
	bossStatusLbl.TextSize = 10
	bossStatusLbl.TextXAlignment = Enum.TextXAlignment.Right
	bossStatusLbl.TextTruncate = Enum.TextTruncate.AtEnd
	bossStatusLbl.ZIndex = 9
	bossStatusLbl.Parent = bossBar
	addTextStroke(bossStatusLbl, 1.3, UITheme.Outline)

	local bossFillBg = Instance.new("Frame")
	bossFillBg.Size = UDim2.new(1, -20, 0, 17)
	bossFillBg.Position = UDim2.new(0, 10, 0, 23)
	bossFillBg.BackgroundColor3 = UITheme.InsetBg
	bossFillBg.ZIndex = 7
	bossFillBg.Parent = bossBar
	addCorner(bossFillBg, 7)

	local bossFill = Instance.new("Frame")
	bossFill.Size = UDim2.fromScale(1, 1)
	bossFill.BackgroundColor3 = Color3.fromRGB(235, 72, 72)
	bossFill.ZIndex = 8
	bossFill.Parent = bossFillBg
	addCorner(bossFill, 7)

	local bossText = Instance.new("TextLabel")
	bossText.Size = UDim2.new(1, -12, 1, 0)
	bossText.Position = UDim2.new(0, 6, 0, 0)
	bossText.BackgroundTransparency = 1
	bossText.Text = ""
	bossText.TextColor3 = Color3.fromRGB(255, 255, 255)
	bossText.Font = Enum.Font.GothamBlack
	bossText.TextSize = 10
	bossText.TextTruncate = Enum.TextTruncate.AtEnd
	bossText.ZIndex = 9
	bossText.Parent = bossFillBg
	addTextStroke(bossText, 1.4, UITheme.Outline)

	-- 4B) Subtle Auto-Fading Ambient Cosmic Sky Event Whisper Pill (Zero Audio Spam!)
	local whisperPill = Instance.new("Frame")
	whisperPill.Name = "CosmicEventWhisper"
	whisperPill.Size = UDim2.new(0, 290, 0, 24)
	whisperPill.AnchorPoint = Vector2.new(0.5, 0)
	whisperPill.Position = UDim2.new(0.5, 0, 0, 126)
	whisperPill.BackgroundColor3 = Color3.fromRGB(12, 18, 34)
	whisperPill.BackgroundTransparency = 1
	whisperPill.BorderSizePixel = 0
	whisperPill.Visible = false
	whisperPill.ZIndex = 6
	whisperPill.Parent = inGameHUD
	addCorner(whisperPill, 12)
	local whisperStroke = addBorderStroke(whisperPill, Color3.fromRGB(145, 215, 255), 1.1)
	whisperStroke.Transparency = 1

	local whisperLbl = Instance.new("TextLabel")
	whisperLbl.Size = UDim2.new(1, -18, 1, 0)
	whisperLbl.Position = UDim2.new(0, 9, 0, 0)
	whisperLbl.BackgroundTransparency = 1
	whisperLbl.Text = ""
	whisperLbl.TextColor3 = Color3.fromRGB(232, 244, 255)
	whisperLbl.TextTransparency = 1
	whisperLbl.Font = Enum.Font.GothamBold
	whisperLbl.TextSize = 10
	whisperLbl.TextTruncate = Enum.TextTruncate.AtEnd
	whisperLbl.ZIndex = 7
	whisperLbl.Parent = whisperPill

	local whisperSeq = 0
	diepHUD.ShowCosmicWhisper = function(text: string, accent: Color3)
		whisperSeq += 1
		local mySeq = whisperSeq
		whisperLbl.Text = text
		whisperStroke.Color = accent
		whisperLbl.TextColor3 = accent:Lerp(Color3.fromRGB(245, 250, 255), 0.55)
		whisperPill.Visible = true
		whisperPill.BackgroundTransparency = 1
		whisperStroke.Transparency = 1
		whisperLbl.TextTransparency = 1

		TweenService:Create(whisperPill, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.24 }):Play()
		TweenService:Create(whisperStroke, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 0.35 }):Play()
		TweenService:Create(whisperLbl, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextTransparency = 0 }):Play()

		task.delay(4.0, function()
			if mySeq ~= whisperSeq then
				return
			end
			TweenService:Create(whisperPill, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(whisperStroke, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
			TweenService:Create(whisperLbl, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1 }):Play()
			task.delay(1.25, function()
				if mySeq == whisperSeq then
					whisperPill.Visible = false
				end
			end)
		end)
	end

	-- 5) Symmetrical Mining Combo Streak Badge (Right of Bottom HP Bar)
	local comboBadge = Instance.new("Frame")
	comboBadge.Name = "MiningComboBadge"
	comboBadge.Size = UDim2.new(0, 162, 0, 28)
	comboBadge.AnchorPoint = Vector2.new(0, 1)
	comboBadge.Position = UDim2.new(0.5, 172, 1, -104)
	comboBadge.Visible = false
	comboBadge.ZIndex = 7
	comboBadge.Parent = inGameHUD
	UITheme.StyleSlatePanel(comboBadge, 9)

	local comboLbl = Instance.new("TextLabel")
	comboLbl.Size = UDim2.new(1, -10, 0, 20)
	comboLbl.Position = UDim2.new(0, 5, 0, 1)
	comboLbl.BackgroundTransparency = 1
	comboLbl.Text = "🔥 2x COMBO • 1.1x XP"
	comboLbl.TextColor3 = Color3.fromRGB(255, 224, 82)
	comboLbl.Font = Enum.Font.GothamBlack
	comboLbl.TextSize = 10
	comboLbl.ZIndex = 8
	comboLbl.Parent = comboBadge

	local comboStrip = Instance.new("Frame")
	comboStrip.Size = UDim2.new(1, -10, 0, 3)
	comboStrip.Position = UDim2.new(0, 5, 1, -5)
	comboStrip.BackgroundColor3 = Color3.fromRGB(255, 165, 58)
	comboStrip.ZIndex = 8
	comboStrip.Parent = comboBadge
	addCorner(comboStrip, 2)

	-- Hub 3D Cyan Guide Beam (Step 1 -> Space Arena Launch Gate)
	local hubGuideAtt0: Attachment? = nil
	local hubGuideAtt1: Attachment? = nil
	local hubGuideBeam: Beam? = nil
	diepHUD.UpdateHubGuideBeam = function()
		local showBeam = (not currentState.InSpaceArena) and (not currentState.TutorialCompleted) and ((currentState.TutorialStep or 1) == 1)
		local char = localPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local env = Workspace:FindFirstChild("CosmicEnvironment")
		local pad = env and env:FindFirstChild("SpaceArenaLaunchPad", true)
		if showBeam and hrp and hrp:IsA("BasePart") and pad and pad:IsA("BasePart") then
			if (not hubGuideAtt0) or hubGuideAtt0.Parent ~= hrp then
				if hubGuideAtt0 then hubGuideAtt0:Destroy() end
				hubGuideAtt0 = Instance.new("Attachment")
				hubGuideAtt0.Name = "TutorialGuideStart"
				hubGuideAtt0.Parent = hrp
			end
			if (not hubGuideAtt1) or hubGuideAtt1.Parent ~= pad then
				if hubGuideAtt1 then hubGuideAtt1:Destroy() end
				hubGuideAtt1 = Instance.new("Attachment")
				hubGuideAtt1.Name = "TutorialGuideEnd"
				hubGuideAtt1.Position = Vector3.new(0, 3, 0)
				hubGuideAtt1.Parent = pad
			end
			if (not hubGuideBeam) or (not hubGuideBeam.Parent) then
				hubGuideBeam = Instance.new("Beam")
				hubGuideBeam.Name = "TutorialGuideBeam"
				hubGuideBeam.Color = ColorSequence.new(Color3.fromRGB(56, 245, 255), Color3.fromRGB(95, 255, 185))
				hubGuideBeam.Width0 = 0.8
				hubGuideBeam.Width1 = 1.4
				hubGuideBeam.FaceCamera = true
				hubGuideBeam.LightEmission = 1
				hubGuideBeam.TextureSpeed = 2.0
				hubGuideBeam.Parent = hrp
			end
			hubGuideBeam.Attachment0 = hubGuideAtt0
			hubGuideBeam.Attachment1 = hubGuideAtt1
			hubGuideBeam.Enabled = true
		elseif hubGuideBeam then
			hubGuideBeam.Enabled = false
		end
	end

	local function getCompassArrow(fromPos: Vector3, targetPos: Vector3): string
		if not camera then return "•" end
		local flatDelta = Vector3.new(targetPos.X - fromPos.X, 0, targetPos.Z - fromPos.Z)
		if flatDelta.Magnitude < 25 then return "★" end
		local camFwd = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
		local camRight = Vector3.new(camera.CFrame.RightVector.X, 0, camera.CFrame.RightVector.Z)
		if camFwd.Magnitude < 0.01 then return "•" end
		local uDir = flatDelta.Unit
		local fwdDot = uDir:Dot(camFwd.Unit)
		local rgtDot = uDir:Dot(camRight.Unit)
		local ang = math.atan2(rgtDot, fwdDot) -- 0 = straight ahead
		local oct = math.floor(((ang + math.pi / 8) % (math.pi * 2)) / (math.pi / 4)) + 1
		local arrows = { "↑", "↗", "→", "↘", "↓", "↙", "←", "↖" }
		return arrows[oct] or "↑"
	end

	local lastBossPhase = ""
	diepHUD.BossEventSync.OnClientEvent:Connect(function(payload: any)
		diepHUD.BossState = payload
		if type(payload) == "table" and payload.Phase ~= lastBossPhase then
			lastBossPhase = tostring(payload.Phase)
			if lastBossPhase == "Active" then
				diepHUD.AddScreenShake(1.2)
			end
		end
	end)

	-- Arena Kill Feed (Stacked cleanly below Top-10 Leaderboard & Galactic Contracts, max 5 auto-fading pills)
	do
		local kfFrame = Instance.new("Frame")
		kfFrame.Name = "ArenaKillFeed"
		kfFrame.AnchorPoint = Vector2.new(1, 0)
		kfFrame.Position = UDim2.new(1, -14, 0, 446)
		kfFrame.Size = UDim2.new(0, 224, 0, 145)
		kfFrame.BackgroundTransparency = 1
		kfFrame.ZIndex = 7
		kfFrame.Parent = inGameHUD

		local kfList = Instance.new("UIListLayout")
		kfList.Padding = UDim.new(0, 4)
		kfList.HorizontalAlignment = Enum.HorizontalAlignment.Right
		kfList.SortOrder = Enum.SortOrder.LayoutOrder
		kfList.Parent = kfFrame

		local kfOrder = 0
		diepHUD.KillFeed.OnClientEvent:Connect(function(ev: any)
			if type(ev) ~= "table" then
				return
			end
			kfOrder += 1
			local pill = Instance.new("Frame")
			pill.LayoutOrder = kfOrder
			pill.Size = UDim2.new(1, 0, 0, 26)
			pill.BackgroundColor3 = Color3.fromRGB(16, 22, 38)
			pill.BackgroundTransparency = 0.14
			pill.ZIndex = 7
			pill.Parent = kfFrame
			addCorner(pill, 7)

			local kind = tostring(ev.Kind or "Kill")
			local col = (kind == "Boss") and Color3.fromRGB(255, 215, 68)
				or ((kind == "Pylon") and Color3.fromRGB(85, 238, 255) or Color3.fromRGB(255, 110, 92))
			local stroke = addBorderStroke(pill, col, 1.5)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -10, 1, -2)
			lbl.Position = UDim2.new(0, 5, 0, 1)
			lbl.BackgroundTransparency = 1
			local prefix = (kind == "Boss") and "👑 " or ((kind == "Pylon") and "🛡️ " or "⚔️ ")
			local streakTxt = (type(ev.Streak) == "number" and ev.Streak >= 2) and string.format(" [%d🔥]", ev.Streak) or ""
			lbl.Text = string.format("%s%s → %s%s", prefix, tostring(ev.Killer or "?"), tostring(ev.Victim or "?"), streakTxt)
			lbl.TextColor3 = Color3.fromRGB(244, 248, 255)
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 10
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.ZIndex = 8
			lbl.Parent = pill

			-- Cap at 5 visible pills
			local activePills = {}
			for _, child in ipairs(kfFrame:GetChildren()) do
				if child:IsA("Frame") then
					table.insert(activePills, child)
				end
			end
			if #activePills > 5 then
				table.sort(activePills, function(a, b)
					return a.LayoutOrder < b.LayoutOrder
				end)
				for i = 1, (#activePills - 5) do
					activePills[i]:Destroy()
				end
			end

			task.delay(5.5, function()
				if not pill or not pill.Parent then
					return
				end
				TweenService:Create(pill, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
				TweenService:Create(lbl, TweenInfo.new(0.45), { TextTransparency = 1 }):Play()
				TweenService:Create(stroke, TweenInfo.new(0.45), { Transparency = 1 }):Play()
				task.delay(0.5, function()
					if pill and pill.Parent then
						pill:Destroy()
					end
				end)
			end)
		end)
	end

	local lastComboSeen = 0
	local lastComboClock = 0
	diepHUD.RefreshProgressionHUD = function()
		-- 1. Tutorial Card
		local isDone = (currentState.TutorialCompleted == true)
		tutFrame.Visible = (not isDone) and (not modalFrame.Visible)
		if tutFrame.Visible then
			local stepIdx = math.clamp(tonumber(currentState.TutorialStep) or 1, 1, #PlanetConfig.TutorialSteps)
			local spec = PlanetConfig.TutorialSteps[stepIdx]
			if spec then
				tutStepPill.Text = string.format("📘 GUIDE • STEP %d / %d", stepIdx, #PlanetConfig.TutorialSteps)
				tutTitle.Text = spec.Title
				local extraMine = (spec.Key == "MineShapes")
					and string.format(" (%d/3 done)", tonumber(currentState.TutorialMineCount) or 0)
					or ""
				tutDesc.Text = spec.Instruction .. extraMine
				tutBarFill.Size = UDim2.fromScale(stepIdx / #PlanetConfig.TutorialSteps, 1)
				tutFooter.Text = string.format("🎁 +%d XP • +%d Ore • +%d 💎", spec.RewardXP, spec.RewardMinerals, spec.RewardGems)
			end
		end

		-- 2. Contracts Mini-Tracker
		local contracts = currentState.Contracts or {}
		for slot = 1, 3 do
			local c = contracts[slot]
			local rUI = miniRows[slot]
			if c and rUI then
				rUI.Title.Text = c.Title or "Contract"
				local p = tonumber(c.Progress) or 0
				local g = math.max(1, tonumber(c.Goal) or 1)
				rUI.Prog.Text = string.format("%s / %s", PlanetConfig.FormatNumber(p), PlanetConfig.FormatNumber(g))
				if c.Completed then
					rUI.Btn.Text = "CLAIM!"
					UITheme.StyleBevelButton(rUI.Btn, "Teal", 6)
				else
					rUI.Btn.Text = string.format("%d%%", math.floor(math.clamp(p / g, 0, 1) * 100))
					UITheme.StyleBevelButton(rUI.Btn, "Slate", 6)
				end
			end
		end

		-- 3. Combo Streak Badge
		local combo = tonumber(currentState.ComboCount) or 0
		if combo ~= lastComboSeen then
			lastComboSeen = combo
			if combo >= 2 then
				lastComboClock = os.clock()
			end
		end
		if currentState.InSpaceArena and combo >= 2 then
			comboBadge.Visible = true
			comboLbl.Text = string.format("🔥 %dx COMBO • %.1fx XP", combo, tonumber(currentState.ComboMult) or 1.0)
		else
			comboBadge.Visible = false
		end
	end

	diepHUD.UpdateDynamicArenaOverlays = function()
		local inSpace = (currentState.InSpaceArena == true)
		local bState = diepHUD.BossState
		local showBoss = inSpace and type(bState) == "table" and (bState.Phase == "Warning" or bState.Phase == "Active")
		bossBar.Visible = showBoss
		if showBoss then
			if bState.Phase == "Warning" then
				bossFill.Size = UDim2.fromScale(1, 1)
				bossFill.BackgroundColor3 = Color3.fromRGB(245, 165, 45)
				bossNameLbl.Text = "⚠️ " .. string.upper(tostring(bState.BossName or "WORLD BOSS"))
				bossStatusLbl.Text = string.format("ARRIVING IN %ds", tonumber(bState.Countdown) or 0)
				bossStatusLbl.TextColor3 = Color3.fromRGB(255, 214, 92)
				bossText.Text = "CENTER NEST • PREPARE FOR BATTLE"
			else
				local hp = tonumber(bState.HP) or 0
				local maxHP = math.max(1, tonumber(bState.MaxHP) or 1)
				local myDmg = (type(bState.DamageByPlayer) == "table" and tonumber(bState.DamageByPlayer[localPlayer.UserId])) or 0
				local bPos = typeof(bState.Position) == "Vector3" and bState.Position or Vector3.new(0, 48, 0)
				local distM = math.floor((bPos - localPlanetPos).Magnitude)
				bossFill.Size = UDim2.fromScale(math.clamp(hp / maxHP, 0, 1), 1)
				bossFill.BackgroundColor3 = Color3.fromRGB(228, 62, 68)
				local alivePy = tonumber(bState.AlivePylons) or 0
				local totalPy = math.max(1, tonumber(bState.TotalPylons) or 6)
				bossNameLbl.Text = "☠️ " .. string.upper(tostring(bState.BossName or "WORLD BOSS"))
				if alivePy > 0 then
					bossStatusLbl.Text = string.format("🛡️ %d/%d • %dm", alivePy, totalPy, distM)
					bossStatusLbl.TextColor3 = Color3.fromRGB(108, 232, 255)
				else
					bossStatusLbl.Text = string.format("🔥 SHIELD DOWN • %dm", distM)
					bossStatusLbl.TextColor3 = Color3.fromRGB(255, 188, 72)
				end
				bossText.Text = (myDmg > 0)
					and string.format("%s / %s HP  •  YOU: %s", PlanetConfig.FormatNumber(hp), PlanetConfig.FormatNumber(maxHP), PlanetConfig.FormatNumber(myDmg))
					or string.format("%s / %s HP", PlanetConfig.FormatNumber(hp), PlanetConfig.FormatNumber(maxHP))
			end
		end

		-- Bounty Compass Pill
		if inSpace and not modalFrame.Visible then
			local segs: { string } = {}
			local king = diepHUD.KingInfo
			if type(king) == "table" and typeof(king.Position) == "Vector3" and king.UserId ~= localPlayer.UserId then
				local kd = math.floor((king.Position - localPlanetPos).Magnitude)
				local ka = getCompassArrow(localPlanetPos, king.Position)
				table.insert(segs, string.format("👑 KING %s %s %dm", tostring(king.Name or "#1"), ka, kd))
			else
				local nestPos = Vector3.new(0, 48, 0)
				local nd = math.floor((nestPos - localPlanetPos).Magnitude)
				local na = getCompassArrow(localPlanetPos, nestPos)
				table.insert(segs, string.format("🌀 CENTER NEST %s %dm", na, nd))
			end
			if type(bState) == "table" and bState.Phase == "Active" and typeof(bState.Position) == "Vector3" then
				local bd = math.floor((bState.Position - localPlanetPos).Magnitude)
				local ba = getCompassArrow(localPlanetPos, bState.Position)
				table.insert(segs, string.format("☠️ BOSS %s %dm", ba, bd))
			elseif type(bState) == "table" and bState.Countdown then
				local sec = math.max(0, math.floor(tonumber(bState.Countdown) or 0))
				table.insert(segs, string.format("☠️ BOSS IN %02d:%02d", math.floor(sec / 60), sec % 60))
			end
			local soc = diepHUD.SocialState
			local nest = (type(soc) == "table") and soc.Nest or nil
			if type(nest) == "table" then
				local mySq = tostring(soc.SquadId or "")
				if nest.Contested == true then
					table.insert(segs, "⚔️ NEST CONTESTED")
				elseif (tonumber(nest.Progress) or 0) >= 100 and (tonumber(nest.OwnerUserId) or 0) ~= 0 then
					local isMine = (nest.OwnerUserId == localPlayer.UserId) or (mySq ~= "" and nest.OwnerSquadId == mySq)
					if isMine then
						table.insert(segs, "👑 NEST: YOU (+35% XP)")
					else
						table.insert(segs, string.format("👑 NEST: %s", tostring(nest.OwnerName or "RIVAL")))
					end
				elseif (tonumber(nest.Progress) or 0) > 0 and (tonumber(nest.CapturerUserId) or 0) ~= 0 then
					table.insert(segs, string.format("⚡ CAPTURING NEST %d%%", math.floor(tonumber(nest.Progress) or 0)))
				end
			end
			compassLbl.Text = table.concat(segs, "   |   ")
			compassPill.Visible = true
		else
			compassPill.Visible = false
		end

		if diepToggleBtn and diepEvoPanel then
			local topOffset = showBoss and 122 or 76
			diepToggleBtn.Position = UDim2.new(0.5, 0, 0, topOffset)
			diepEvoPanel.Position = UDim2.new(0.5, 0, 0, topOffset + 4)
		end

		if comboBadge.Visible then
			local remFrac = math.clamp(1.0 - (os.clock() - lastComboClock) / 5.5, 0, 1)
			comboStrip.Size = UDim2.new(remFrac, -10, 0, 3)
		end
	end
end

local nearestHubMachineId: string? = nil
local nearestSpaceStationId: string? = nil

local function triggerNearestMachineUI()
	if nearestHubMachineId == "LaunchPortal" then
		diepHUD.PlayKenneySFX("doorOpen_000.ogg", 0.45, 1.0)
		diepHUD.EnterSpaceArena:FireServer()
		return
	elseif nearestHubMachineId == "HubCustomize" then
		toggleTab("PlanetSkins", "PLANET SKINS")
		return
	elseif nearestHubMachineId == "HubDronePath" then
		toggleTab("DronePath", "DIEP.IO DRONE PATH")
		return
	end
	if nearestSpaceStationId then
		for _, st in ipairs(PlanetConfig.SpaceStations) do
			if st.Id == nearestSpaceStationId then
				local isUnlocked = (st.GemCost == 0) or (currentState.UnlockedStations and currentState.UnlockedStations[st.Id] == true)
				if not isUnlocked then
					playSFX(sfxEvolve, 0.45)
					UnlockSpaceStationEvent:FireServer(st.Id)
				else
					toggleTab("WarpAscend", "STATIONS & WARP")
				end
				return
			end
		end
	end
	if not nearestHubMachineId then
		return
	end
	if nearestHubMachineId == "WarpGate" then
		toggleTab("WarpAscend", "STATIONS & WARP")
	elseif nearestHubMachineId == "DroneBay" then
		toggleTab("DronePath", "DIEP.IO DRONE PATH")
	else
		toggleTab("Drones", "DRONE SHOP")
	end
end

proximityPromptBtn.MouseButton1Click:Connect(triggerNearestMachineUI)

-- 8A. BOTTOM-CENTER 4 EQUIPPED DRONE SLOTS DOCK (2 Free + 2 Gamepass Max = 4)
local bottomDroneSlotsBar = Instance.new("Frame")
bottomDroneSlotsBar.Name = "BottomEquippedDroneSlots"
bottomDroneSlotsBar.Size = UDim2.new(0, 336, 0, 84)
bottomDroneSlotsBar.AnchorPoint = Vector2.new(0.5, 1)
bottomDroneSlotsBar.Position = UDim2.new(0.5, 0, 1, -12)
bottomDroneSlotsBar.Parent = inGameHUD
UITheme.StyleSlatePanel(bottomDroneSlotsBar, 14)

-- Dedicated inner holder so StyleSlatePanel's ForgeInnerRim/TopSpecular never shift UIListLayout!
local slotsHolder = Instance.new("Frame")
slotsHolder.Name = "SlotsListHolder"
slotsHolder.Size = UDim2.fromScale(1, 1)
slotsHolder.BackgroundTransparency = 1
slotsHolder.ZIndex = 3
slotsHolder.Parent = bottomDroneSlotsBar

do
	local bottomDroneSlotsLayout = Instance.new("UIListLayout")
	bottomDroneSlotsLayout.FillDirection = Enum.FillDirection.Horizontal
	bottomDroneSlotsLayout.Padding = UDim.new(0, 8)
	bottomDroneSlotsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	bottomDroneSlotsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	bottomDroneSlotsLayout.Parent = slotsHolder
end

local bottomDroneSlotUIs: {
	{
		Frame: TextButton,
		Stroke: UIStroke,
		Viewport: ViewportFrame,
		EmptyLabel: TextLabel,
		StatPill: Frame,
		StatLabel: TextLabel,
	}
} = {}
local lastBottomSlotsSignature = ""

for slotIdx = 1, 4 do
	local slotBtn = Instance.new("TextButton")
	slotBtn.Name = "DroneSlot_" .. tostring(slotIdx)
	slotBtn.Size = UDim2.new(0, 74, 0, 72)
	slotBtn.BackgroundColor3 = UITheme.InsetBg
	slotBtn.Text = ""
	slotBtn.AutoButtonColor = false
	slotBtn.Parent = slotsHolder
	addCorner(slotBtn, 10)
	local slotStroke = addBorderStroke(slotBtn, UITheme.Outline, 1.4)

	local slotNumLbl = Instance.new("TextLabel")
	slotNumLbl.Size = UDim2.new(0, 18, 0, 15)
	slotNumLbl.Position = UDim2.new(0, 4, 0, 3)
	slotNumLbl.BackgroundColor3 = Color3.fromRGB(12, 18, 34)
	slotNumLbl.BackgroundTransparency = 0.25
	slotNumLbl.Text = tostring(slotIdx)
	slotNumLbl.TextColor3 = Color3.fromRGB(165, 185, 225)
	slotNumLbl.Font = Enum.Font.GothamBlack
	slotNumLbl.TextSize = 10
	slotNumLbl.ZIndex = 4
	slotNumLbl.Parent = slotBtn
	addCorner(slotNumLbl, 4)

	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.new(1, -6, 1, -20)
	vp.Position = UDim2.new(0, 3, 0, 2)
	vp.BackgroundTransparency = 1
	vp.Visible = false
	vp.Parent = slotBtn

	local emptyLbl = Instance.new("TextLabel")
	emptyLbl.Size = UDim2.new(1, -8, 1, -8)
	emptyLbl.Position = UDim2.new(0, 4, 0, 4)
	emptyLbl.BackgroundTransparency = 1
	emptyLbl.Text = "EMPTY"
	emptyLbl.TextColor3 = Color3.fromRGB(110, 130, 168)
	emptyLbl.Font = Enum.Font.GothamBlack
	emptyLbl.TextSize = 10
	emptyLbl.TextWrapped = true
	emptyLbl.Parent = slotBtn

	local statPill = Instance.new("Frame")
	statPill.Size = UDim2.new(1, -8, 0, 18)
	statPill.Position = UDim2.new(0, 4, 1, -21)
	statPill.BackgroundColor3 = Color3.fromRGB(14, 20, 38)
	statPill.Visible = false
	statPill.ZIndex = 3
	statPill.Parent = slotBtn
	addCorner(statPill, 5)
	addBorderStroke(statPill, Color3.fromRGB(8, 12, 22), 1.5)

	local statLbl = Instance.new("TextLabel")
	statLbl.Size = UDim2.new(1, -4, 1, 0)
	statLbl.Position = UDim2.new(0, 2, 0, 0)
	statLbl.BackgroundTransparency = 1
	statLbl.Text = "Lv.1 • ⚔️10"
	statLbl.TextColor3 = Color3.fromRGB(125, 245, 180)
	statLbl.Font = Enum.Font.GothamBlack
	statLbl.TextSize = 9
	statLbl.TextTruncate = Enum.TextTruncate.AtEnd
	statLbl.ZIndex = 4
	statLbl.Parent = statPill
	addTextStroke(statLbl, 1.2)

	local sIdxCopy = slotIdx
	slotBtn.MouseButton1Click:Connect(function()
		playSFX(sfxClick, 0.28)
		local maxSlots = currentState.MaxEquippedDrones or (currentState.Rates and currentState.Rates.MaxEquippedDrones) or 1
		if sIdxCopy >= 3 and sIdxCopy > maxSlots then
			toggleTab("Store", "COSMIC STORE")
		else
			toggleTab("Drones", "DRONE SHOP")
		end
	end)

	bottomDroneSlotUIs[slotIdx] = {
		Frame = slotBtn,
		Stroke = slotStroke,
		Viewport = vp,
		EmptyLabel = emptyLbl,
		StatPill = statPill,
		StatLabel = statLbl,
	}
end

-- 8B. [Q] SLIDE-OUT ATTACK UPGRADE POPUP MENU (Bottom-Right Docked to avoid Leaderboard overlap!)
local isQUpgradeOpen = false
local qPopupClosedPos = UDim2.new(1, 360, 1, -16)
local qPopupOpenPos = UDim2.new(1, -16, 1, -16)

local qUpgradeToggleTab = Instance.new("TextButton")
qUpgradeToggleTab.Name = "QUpgradeEdgeButton"
qUpgradeToggleTab.Size = UDim2.new(0, 132, 0, 36)
qUpgradeToggleTab.AnchorPoint = Vector2.new(1, 1)
qUpgradeToggleTab.Position = UDim2.new(1, -14, 1, -16)
qUpgradeToggleTab.Text = "⚔ [Q] STATS"
qUpgradeToggleTab.Font = Enum.Font.GothamBlack
qUpgradeToggleTab.TextSize = 11
qUpgradeToggleTab.Parent = inGameHUD
local qToggleStroke = UITheme.StyleBevelButton(qUpgradeToggleTab, "Slate", 10)
qToggleStroke.Color = Color3.fromRGB(68, 195, 245)
qUpgradeToggleTab.TextColor3 = Color3.fromRGB(240, 248, 255)

local qUpgradePopup = Instance.new("Frame")
qUpgradePopup.Name = "QSlideUpgradePopup"
qUpgradePopup.Size = UDim2.new(0, 336, 0, 424)
qUpgradePopup.AnchorPoint = Vector2.new(1, 1)
qUpgradePopup.Position = qPopupClosedPos
qUpgradePopup.Visible = true
qUpgradePopup.ZIndex = 6
qUpgradePopup.Parent = inGameHUD
UITheme.StyleSlatePanel(qUpgradePopup, 16)

local qHeaderTitle: TextLabel
local qInnerBody: Frame
do
	qInnerBody = Instance.new("Frame")
	qInnerBody.Size = UDim2.new(1, -12, 1, -12)
	qInnerBody.Position = UDim2.new(0, 6, 0, 6)
	qInnerBody.BackgroundTransparency = 1
	qInnerBody.ZIndex = 6
	qInnerBody.Parent = qUpgradePopup

	local qBlueHeader: Frame
	qBlueHeader, qHeaderTitle = UITheme.BuildBlueHeaderBar(qUpgradePopup, "STAT BUILDS [Q]", 36, nil)
	qHeaderTitle.TextSize = 14

	local qCloseBtn = Instance.new("TextButton")
	qCloseBtn.Size = UDim2.new(0, 26, 0, 26)
	qCloseBtn.Position = UDim2.new(1, -34, 0.5, -13)
	qCloseBtn.BackgroundColor3 = Color3.fromRGB(36, 78, 126)
	qCloseBtn.Text = "✕"
	qCloseBtn.TextColor3 = Color3.fromRGB(190, 224, 252)
	qCloseBtn.Font = Enum.Font.GothamBlack
	qCloseBtn.TextSize = 14
	qCloseBtn.ZIndex = qBlueHeader.ZIndex + 3
	qCloseBtn.Parent = qBlueHeader
	addCorner(qCloseBtn, 7)
	addBorderStroke(qCloseBtn, UITheme.Outline, 2.0)
	diepHUD.QCloseBtn = qCloseBtn
end

local function toggleQUpgradePopup(forceState: boolean?)
	if forceState ~= nil then
		isQUpgradeOpen = forceState
	else
		isQUpgradeOpen = not isQUpgradeOpen
	end
	playSFX(sfxClick, 0.28)
	TweenService:Create(
		qUpgradePopup,
		TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Position = isQUpgradeOpen and qPopupOpenPos or qPopupClosedPos }
	):Play()
	qUpgradeToggleTab.Visible = not isQUpgradeOpen
	if diepHUD.AdminToggleBtn then
		(diepHUD.AdminToggleBtn :: GuiObject).Visible = not isQUpgradeOpen
	end
end

if diepHUD.QCloseBtn then
	(diepHUD.QCloseBtn :: TextButton).MouseButton1Click:Connect(function()
		toggleQUpgradePopup(false)
	end)
end
qUpgradeToggleTab.MouseButton1Click:Connect(function()
	toggleQUpgradePopup(true)
end)

local qSlotCardsUI: {
	[string]: {
		LevelLabel: TextLabel,
		StatLabel: TextLabel,
		Button: TextButton,
		BtnGradient: UIGradient?,
		Pips: { Frame },
		StatColor: Color3,
	}
} = {}

do
	local statsList = PlanetConfig.DiepStats or {}
	for idx, sDef in ipairs(statsList) do
		local rowY = 36 + (idx - 1) * 41
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -12, 0, 38)
		row.Position = UDim2.new(0, 6, 0, rowY)
		row.BackgroundColor3 = UITheme.InsetBg
		row.ZIndex = 7
		row.Parent = qInnerBody
		addCorner(row, 8)
		addBorderStroke(row, UITheme.Outline, 1.1)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, -92, 0, 16)
		titleLbl.Position = UDim2.new(0, 8, 0, 2)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Text = sDef.Name
		titleLbl.TextColor3 = Color3.fromRGB(240, 248, 255)
		titleLbl.Font = Enum.Font.GothamBlack
		titleLbl.TextSize = 11
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.ZIndex = 8
		titleLbl.Parent = row
		addTextStroke(titleLbl, 1.3)

		local lvlLbl = Instance.new("TextLabel")
		lvlLbl.Size = UDim2.new(0, 42, 0, 16)
		lvlLbl.Position = UDim2.new(1, -82, 0, 2)
		lvlLbl.BackgroundTransparency = 1
		lvlLbl.Text = "0/7"
		lvlLbl.TextColor3 = sDef.Color
		lvlLbl.Font = Enum.Font.GothamBlack
		lvlLbl.TextSize = 11
		lvlLbl.TextXAlignment = Enum.TextXAlignment.Right
		lvlLbl.ZIndex = 8
		lvlLbl.Parent = row

		local pipsHolder = Instance.new("Frame")
		pipsHolder.Size = UDim2.new(1, -46, 0, 12)
		pipsHolder.Position = UDim2.new(0, 8, 0, 21)
		pipsHolder.BackgroundTransparency = 1
		pipsHolder.ZIndex = 8
		pipsHolder.Parent = row

		local pips: { Frame } = {}
		local maxPips = sDef.MaxLevel or 7
		for pIdx = 1, maxPips do
			local pip = Instance.new("Frame")
			pip.Size = UDim2.new(1 / maxPips, -3, 1, 0)
			pip.Position = UDim2.new((pIdx - 1) / maxPips, 0, 0, 0)
			pip.BackgroundColor3 = Color3.fromRGB(22, 30, 46)
			pip.BorderSizePixel = 0
			pip.ZIndex = 9
			pip.Parent = pipsHolder
			addCorner(pip, 3)
			addBorderStroke(pip, Color3.fromRGB(10, 14, 24), 1.4)
			pips[pIdx] = pip
		end

		local plusBtn = Instance.new("TextButton")
		plusBtn.Size = UDim2.new(0, 30, 0, 30)
		plusBtn.Position = UDim2.new(1, -34, 0.5, -15)
		plusBtn.BackgroundColor3 = Color3.fromRGB(22, 34, 54)
		plusBtn.BackgroundTransparency = 0.08
		plusBtn.Text = "+"
		plusBtn.TextColor3 = sDef.Color
		plusBtn.Font = Enum.Font.GothamBlack
		plusBtn.TextSize = 18
		plusBtn.ZIndex = 9
		plusBtn.Parent = row
		addCorner(plusBtn, 7)
		addBorderStroke(plusBtn, sDef.Color, 1.3)

		local pGrad: UIGradient? = nil

		local idCopy = sDef.Id
		plusBtn.MouseButton1Click:Connect(function()
			playSFX(sfxUpgrade, 0.4)
			UpgradePlanetValueEvent:FireServer(idCopy, false)
		end)

		qSlotCardsUI[sDef.Id] = {
			LevelLabel = lvlLbl,
			StatLabel = titleLbl,
			Button = plusBtn,
			BtnGradient = pGrad,
			Pips = pips,
			StatColor = sDef.Color,
		}
	end

	local presetDefs = {
		{ Key = "GlassCannon", Label = "GLASS", Border = Color3.fromRGB(178, 126, 245) },
		{ Key = "Rammer", Label = "RAMMER", Border = Color3.fromRGB(238, 198, 88) },
		{ Key = "SniperAce", Label = "SNIPER", Border = Color3.fromRGB(76, 205, 245) },
		{ Key = "Balanced", Label = "BAL", Border = UITheme.Outline },
	}
	for i, pr in ipairs(presetDefs) do
		local pBtn = Instance.new("TextButton")
		pBtn.Size = UDim2.new(0.24, -3, 0, 22)
		pBtn.Position = UDim2.new((i - 1) * 0.25 + 0.015, 0, 1, -44)
		pBtn.Text = pr.Label
		pBtn.Font = Enum.Font.GothamBlack
		pBtn.TextSize = 9
		pBtn.ZIndex = 8
		pBtn.Parent = qInnerBody
		local prStroke = UITheme.StyleBevelButton(pBtn, "Slate", 6)
		prStroke.Color = pr.Border
		local pKeyCopy = pr.Key
		pBtn.MouseButton1Click:Connect(function()
			playSFX(sfxUpgrade, 0.35)
			diepHUD.ApplyBuildPreset:FireServer(pKeyCopy)
		end)
	end

	local hintLbl = Instance.new("TextLabel")
	hintLbl.Size = UDim2.new(1, -12, 0, 16)
	hintLbl.Position = UDim2.new(0, 6, 1, -18)
	hintLbl.BackgroundTransparency = 1
	hintLbl.Text = "Keys [1]-[8], [+] or 1-Click Build Presets above • Max 7/stat"
	hintLbl.TextColor3 = Color3.fromRGB(185, 206, 238)
	hintLbl.Font = Enum.Font.GothamBold
	hintLbl.TextSize = 9
	hintLbl.ZIndex = 7
	hintLbl.Parent = qInnerBody
end

local bottomLeftDock = Instance.new("Frame")
bottomLeftDock.Name = "LeftBeveledButtonGrid"
bottomLeftDock.Size = UDim2.new(0, 212, 0, 252)
bottomLeftDock.Position = UDim2.new(0, 16, 0, 60)
bottomLeftDock.BackgroundTransparency = 1
bottomLeftDock.Parent = inGameHUD

do
	local dockGrid = Instance.new("UIGridLayout")
	dockGrid.CellSize = UDim2.new(0, 102, 0, 36)
	dockGrid.CellPadding = UDim2.new(0, 6, 0, 6)
	dockGrid.HorizontalAlignment = Enum.HorizontalAlignment.Left
	dockGrid.VerticalAlignment = Enum.VerticalAlignment.Top
	dockGrid.SortOrder = Enum.SortOrder.LayoutOrder
	dockGrid.Parent = bottomLeftDock

	local accentColors: { [string]: Color3 } = {
		Gold = Color3.fromRGB(238, 198, 88),
		Teal = Color3.fromRGB(76, 205, 245),
		Pink = Color3.fromRGB(178, 126, 245),
		Ice = Color3.fromRGB(135, 195, 255),
	}

	local dockBtnOrder = 0
	local function makeSimulatorActionBtn(
		accentType: string,
		whiteIconAsset: string,
		label: string,
		onClick: () -> ()
	): TextLabel
		dockBtnOrder += 1
		local accentCol = accentColors[accentType] or accentColors.Ice
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = dockBtnOrder
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.BackgroundColor3 = Color3.fromRGB(13, 21, 36)
		btn.BackgroundTransparency = 0.16
		btn.BorderSizePixel = 0
		btn.Parent = bottomLeftDock
		addCorner(btn, 9)
		local bStroke = addBorderStroke(btn, UITheme.Outline, 1.2)
		bStroke.Transparency = 0.18

		local accentBar = Instance.new("Frame")
		accentBar.Size = UDim2.new(0, 2, 0, 16)
		accentBar.Position = UDim2.new(0, 4, 0.5, -8)
		accentBar.BackgroundColor3 = accentCol
		accentBar.BackgroundTransparency = 0.15
		accentBar.BorderSizePixel = 0
		accentBar.ZIndex = 3
		accentBar.Parent = btn
		addCorner(accentBar, 1)

		local iconImg = Instance.new("ImageLabel")
		iconImg.Size = UDim2.new(0, 18, 0, 18)
		iconImg.Position = UDim2.new(0, 10, 0.5, -9)
		iconImg.BackgroundTransparency = 1
		iconImg.Image = whiteIconAsset
		iconImg.ImageColor3 = Color3.fromRGB(232, 242, 255)
		iconImg.ScaleType = Enum.ScaleType.Fit
		iconImg.ZIndex = 3
		iconImg.Parent = btn

		local lb = Instance.new("TextLabel")
		lb.Size = UDim2.new(1, -36, 1, 0)
		lb.Position = UDim2.new(0, 32, 0, 0)
		lb.BackgroundTransparency = 1
		lb.Text = label
		lb.TextColor3 = Color3.fromRGB(232, 242, 255)
		lb.Font = Enum.Font.GothamBold
		lb.TextSize = 9
		lb.TextWrapped = true
		lb.TextXAlignment = Enum.TextXAlignment.Left
		lb.ZIndex = 3
		lb.Parent = btn

		btn.MouseEnter:Connect(function()
			playSFX(sfxHover, 0.08, 0.06)
			btn.BackgroundColor3 = Color3.fromRGB(22, 34, 56)
			bStroke.Color = accentCol
			bStroke.Transparency = 0.05
		end)
		btn.MouseLeave:Connect(function()
			btn.BackgroundColor3 = Color3.fromRGB(13, 21, 36)
			bStroke.Color = UITheme.Outline
			bStroke.Transparency = 0.18
		end)
		btn.MouseButton1Click:Connect(onClick)
		return lb
	end

	-- Unified Grow a Planet Dark-Glassmorphic Nav Pills + Crisp White Monochrome Vector Icons
	makeSimulatorActionBtn("Gold", CUSTOM_UI_ICONS.BoxWhite, "DRONES", function()
		toggleTab("Drones", "DRONE SHOP")
	end)

	makeSimulatorActionBtn("Teal", CUSTOM_UI_ICONS.BasketWhite, "STATS", function()
		toggleTab("PlanetValue", "8-STAT ATTRIBUTES")
	end)

	makeSimulatorActionBtn("Ice", CUSTOM_UI_ICONS.RebirthWhite, "CLASS PATH", function()
		toggleTab("DronePath", "DIEP.IO DRONE PATH")
	end)

	makeSimulatorActionBtn("Pink", CUSTOM_UI_ICONS.PawWhite, "SKINS", function()
		toggleTab("PlanetSkins", "PLANET SKINS")
	end)

	makeSimulatorActionBtn("Gold", CUSTOM_UI_ICONS.DiceWhite, "SPIN", function()
		toggleTab("SpinWheel", "LUCKY SPIN WHEEL")
	end)

	makeSimulatorActionBtn("Teal", CUSTOM_UI_ICONS.GemWhite, "CODES & GIFTS", function()
		toggleTab("BoostsRewards", "CODES & REWARDS")
	end)

	makeSimulatorActionBtn("Gold", CUSTOM_UI_ICONS.BasketWhite, "CONTRACTS", function()
		toggleTab("Contracts", "CONTRACTS & STAR MASTERY")
	end)

	makeSimulatorActionBtn("Pink", CUSTOM_UI_ICONS.BoxWhite, "DAILY GIFTS", function()
		toggleTab("DailyRewards", "7-DAY DAILY REWARDS")
	end)

	makeSimulatorActionBtn("Gold", CUSTOM_UI_ICONS.CoinWhite, "STORE", function()
		toggleTab("Store", "COSMIC STORE & GAMEPASSES")
	end)

	makeSimulatorActionBtn("Ice", CUSTOM_UI_ICONS.HoverboardWhite, "STATIONS", function()
		toggleTab("WarpAscend", "STATIONS & WARP")
	end)

	makeSimulatorActionBtn("Teal", CUSTOM_UI_ICONS.GearWhite, "SETTINGS", function()
		toggleTab("Settings", "SETTINGS & CREDITS")
	end)

	diepHUD.HubModeBtnLbl = makeSimulatorActionBtn("Pink", CUSTOM_UI_ICONS.HoverboardWhite, "LAUNCH SPACE", function()
		if currentState.InSpaceArena then
			playSFX(sfxLaunch, 0.35)
			localVelocity = Vector3.zero
			diepHUD.ReturnToHub:FireServer()
		else
			diepHUD.PlayKenneySFX("doorOpen_000.ogg", 0.45, 1.0)
			diepHUD.EnterSpaceArena:FireServer()
		end
	end)
end

-- ============================================================================
-- 9. DIEP.IO 8-STAT ATTRIBUTE UPGRADE CARDS (`PlanetValue`)
-- ============================================================================

-- Planet Value Upgrades Grid (6 Upgrade Tracks with +1 Level & BUY MAX!)
local upgradeCardsUI: { [string]: { LevelLabel: TextLabel, CostLabel: TextLabel, BuyOneBtn: TextButton, BuyMaxBtn: TextButton } } = {}
do
	local upgGrid = Instance.new("UIGridLayout")
	upgGrid.CellSize = UDim2.new(0, 405, 0, 152)
	upgGrid.CellPadding = UDim2.new(0, 12, 0, 12)
	upgGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	upgGrid.Parent = planetValuePage

for _, upg in ipairs(PlanetConfig.PlanetUpgrades) do
	local card = Instance.new("Frame")
	card.BackgroundColor3 = Color3.fromRGB(14, 20, 36)
	card.Parent = planetValuePage
	addCorner(card, 10)
	addBorderStroke(card, Color3.fromRGB(245, 195, 65), 1.2)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -120, 0, 24)
	title.Position = UDim2.new(0, 14, 0, 8)
	title.BackgroundTransparency = 1
	title.Text = upg.Name
	title.TextColor3 = Color3.fromRGB(255, 220, 90)
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 14
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = card

	local lvlLbl = Instance.new("TextLabel")
	lvlLbl.Size = UDim2.new(0, 100, 0, 22)
	lvlLbl.Position = UDim2.new(1, -112, 0, 9)
	lvlLbl.BackgroundTransparency = 1
	lvlLbl.Text = string.format("0 / %d", upg.MaxLevel or 7)
	lvlLbl.TextColor3 = Color3.fromRGB(85, 225, 250)
	lvlLbl.Font = Enum.Font.GothamBlack
	lvlLbl.TextSize = 12
	lvlLbl.TextXAlignment = Enum.TextXAlignment.Right
	lvlLbl.Parent = card

	local desc = Instance.new("TextLabel")
	desc.Size = UDim2.new(1, -28, 0, 38)
	desc.Position = UDim2.new(0, 14, 0, 34)
	desc.BackgroundTransparency = 1
	desc.Text = upg.Description
	desc.TextColor3 = Color3.fromRGB(205, 220, 245)
	desc.Font = Enum.Font.GothamMedium
	desc.TextSize = 11
	desc.TextWrapped = true
	desc.TextXAlignment = Enum.TextXAlignment.Left
	desc.Parent = card

	local costLbl = Instance.new("TextLabel")
	costLbl.Size = UDim2.new(1, -28, 0, 20)
	costLbl.Position = UDim2.new(0, 14, 0, 76)
	costLbl.BackgroundTransparency = 1
	costLbl.Text = "Cost: 1 Stat Point"
	costLbl.TextColor3 = Color3.fromRGB(105, 240, 165)
	costLbl.Font = Enum.Font.GothamBold
	costLbl.TextSize = 12
	costLbl.TextXAlignment = Enum.TextXAlignment.Left
	costLbl.Parent = card

	local buyBtn = Instance.new("TextButton")
	buyBtn.Size = UDim2.new(0.62, -18, 0, 38)
	buyBtn.Position = UDim2.new(0, 14, 1, -46)
	buyBtn.BackgroundColor3 = Color3.fromRGB(40, 185, 110)
	buyBtn.Text = "UPGRADE (+1)"
	buyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	buyBtn.Font = Enum.Font.GothamBlack
	buyBtn.TextSize = 12
	buyBtn.Parent = card
	addCorner(buyBtn, 7)

	local buyMaxBtn = Instance.new("TextButton")
	buyMaxBtn.Size = UDim2.new(0.38, -14, 0, 38)
	buyMaxBtn.Position = UDim2.new(0.62, 4, 1, -46)
	buyMaxBtn.BackgroundColor3 = Color3.fromRGB(225, 165, 35)
	buyMaxBtn.Text = "⚡ BUY MAX"
	buyMaxBtn.TextColor3 = Color3.fromRGB(14, 18, 28)
	buyMaxBtn.Font = Enum.Font.GothamBlack
	buyMaxBtn.TextSize = 12
	buyMaxBtn.Parent = card
	addCorner(buyMaxBtn, 7)

	buyBtn.MouseButton1Click:Connect(function()
		playSFX(sfxUpgrade, 0.38)
		UpgradePlanetValueEvent:FireServer(upg.Id, false)
	end)

	buyMaxBtn.MouseButton1Click:Connect(function()
		playSFX(sfxUpgrade, 0.38)
		UpgradePlanetValueEvent:FireServer(upg.Id, true)
	end)

	upgradeCardsUI[upg.Id] = { LevelLabel = lvlLbl, CostLabel = costLbl, BuyOneBtn = buyBtn, BuyMaxBtn = buyMaxBtn }
end
end

-- ============================================================================
-- 9B. PER-DRONE ORBIT, LONG-RANGE SCOUT FLIGHT, STICKY BOMBS & PROJECTILE VFX
-- ============================================================================
type ActiveDroneEntry = {
	Model: Model,
	Uid: string,
	Phase: number,
	DroneId: string,
	BeamColor: Color3,
	CurrentPos: Vector3,
	FireTimer: number,
	RecoilOffset: Vector3,
	Stats: any,
}

local activeDroneModels: { ActiveDroneEntry } = {}
local lastDroneSignature = ""
local activeDroneTarget: Model? = nil

local beamFXFolder = Workspace:FindFirstChild("ClientDroneBeamFX")
if beamFXFolder then
	beamFXFolder:Destroy()
end
beamFXFolder = Instance.new("Folder")
beamFXFolder.Name = "ClientDroneBeamFX"
beamFXFolder.Parent = Workspace

local stickyBombsFolder = Workspace:FindFirstChild("ClientStickyBombs")
if stickyBombsFolder then
	stickyBombsFolder:Destroy()
end
stickyBombsFolder = Instance.new("Folder")
stickyBombsFolder.Name = "ClientStickyBombs"
stickyBombsFolder.Parent = Workspace

type ClientBombEntry = {
	Model: Model,
	OwnerUserId: number,
	TargetModel: Model?,
	TargetRoot: BasePart?,
	LocalOffset: Vector3,
	WorldPos: Vector3,
	Color: Color3,
	PlacedAt: number,
}
local activeStickyBombs: { [string]: ClientBombEntry } = {}

local function countLocalStickyBombs(): number
	local c = 0
	for _, b in pairs(activeStickyBombs) do
		if b.OwnerUserId == localPlayer.UserId then
			c += 1
		end
	end
	return c
end

local function rebuildOrbitingDrones()
	local owned = currentState.Companions or currentState.OwnedCompanions or {}
	local sigParts = { tostring(is2DMenuActive()), tostring(currentState.InSpaceArena == true) }
	for _, entry in ipairs(owned) do
		if entry.Equipped then
			local isGold = (entry.IsGolden == true) or (entry.Golden == true)
			local lvl = entry.Level or 1
			table.insert(sigParts, string.format("%s:%s:%s:%d", tostring(entry.Uid), tostring(entry.Id), tostring(isGold), lvl))
		end
	end
	local sig = table.concat(sigParts, "|")
	if sig == lastDroneSignature then
		return
	end
	lastDroneSignature = sig

	local prevPositions: { [string]: Vector3 } = {}
	for _, d in ipairs(activeDroneModels) do
		if d.Uid then
			prevPositions[d.Uid] = d.CurrentPos
		end
		if d.Model then
			d.Model:Destroy()
		end
	end
	table.clear(activeDroneModels)

	if is2DMenuActive() or (not currentState.InSpaceArena) then
		return
	end

	local idx = 0
	for _, entry in ipairs(owned) do
		if entry.Equipped then
			idx += 1
			local isGold = (entry.IsGolden == true) or (entry.Golden == true)
			local lvl = entry.Level or 1
			local cDef = PlanetConfig.Companions[entry.Id]
			local dStats = PlanetConfig.GetDroneStats(entry.Id, lvl, isGold)
			local dm = PlanetGenerator.BuildCompanionDroneModel(entry.Id, isGold, lvl)
			dm.Parent = Workspace
			local uid = tostring(entry.Uid)
			table.insert(activeDroneModels, {
				Model = dm,
				Uid = uid,
				Phase = idx * ((math.pi * 2) / math.max(1, #sigParts - 1)),
				DroneId = entry.Id,
				BeamColor = (cDef and cDef.BeamColor) or Color3.fromRGB(85, 225, 255),
				CurrentPos = prevPositions[uid] or (localPlanetPos + Vector3.new(0, 12, 0)),
				FireTimer = dStats.FireCooldown,
				RecoilOffset = Vector3.zero,
				Stats = dStats,
			})
		end
	end
end

-- Auto-hot-swap local planet & drones whenever ReplicatedStorage.CustomModels replicates from server
do
	local pendingHotSwap = false
	local function scheduleCustomModelHotSwap()
		if pendingHotSwap then
			return
		end
		pendingHotSwap = true
		task.delay(0.25, function()
			pendingHotSwap = false
			lastBuiltPlanetSignature = ""
			lastDroneSignature = ""
			refreshShowroomAndActivePlanetModels()
			rebuildOrbitingDrones()
		end)
	end

	local function hookCustomFolder(f: Folder)
		f.ChildAdded:Connect(scheduleCustomModelHotSwap)
		f.ChildRemoved:Connect(scheduleCustomModelHotSwap)
		scheduleCustomModelHotSwap()
	end

	local existingCM = ReplicatedStorage:FindFirstChild("CustomModels")
	if existingCM and existingCM:IsA("Folder") then
		hookCustomFolder(existingCM)
	end
	ReplicatedStorage.ChildAdded:Connect(function(ch)
		if ch.Name == "CustomModels" and ch:IsA("Folder") then
			hookCustomFolder(ch)
		end
	end)
end

local function spawnLaserBeamSegment(fromPos: Vector3, toPos: Vector3, beamColor: Color3, thickness: number?, fadeTime: number?)
	local diff = toPos - fromPos
	local dist = diff.Magnitude
	if dist < 0.5 or dist > 1100 then
		return
	end
	local mid = fromPos + diff * 0.5
	local bWidth = thickness or 0.55
	local dur = fadeTime or 0.20

	local beamPart = Instance.new("Part")
	beamPart.Name = "DroneLaserBeam"
	beamPart.Shape = Enum.PartType.Cylinder
	beamPart.Anchored = true
	beamPart.CanCollide = false
	beamPart.CastShadow = false
	beamPart.Material = Enum.Material.Neon
	beamPart.Color = beamColor
	beamPart.Transparency = 0.06
	beamPart.Size = Vector3.new(dist, bWidth, bWidth)
	beamPart.CFrame = CFrame.lookAt(mid, toPos) * CFrame.Angles(0, math.rad(90), 0)
	beamPart.Parent = beamFXFolder

	TweenService:Create(beamPart, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
		Size = Vector3.new(dist, bWidth * 0.14, bWidth * 0.14),
	}):Play()
	task.delay(dur + 0.03, function()
		if beamPart and beamPart.Parent then
			beamPart:Destroy()
		end
	end)
end

local function spawnHitImpactFX(pos: Vector3, color: Color3, size: number, textStr: string?, textCol: Color3?, duration: number?)
	if (pos - localPlanetPos).Magnitude > 950 then
		return
	end
	local spark = Instance.new("Part")
	spark.Name = "LaserHitSpark"
	spark.Shape = Enum.PartType.Ball
	spark.Anchored = true
	spark.CanCollide = false
	spark.CastShadow = false
	spark.Material = Enum.Material.Neon
	spark.Color = color
	spark.Transparency = 0.15
	spark.Size = Vector3.new(size, size, size)
	spark.CFrame = CFrame.new(pos)
	spark.Parent = beamFXFolder

	local dur = duration or 0.38
	if textStr and #textStr > 0 then
		local jx = (math.random() - 0.5) * 4.5
		local jz = (math.random() - 0.5) * 3.5
		local isCrit = string.find(textStr, "💥") ~= nil or string.find(textStr, "K") ~= nil

		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(130, 34)
		bb.StudsOffset = Vector3.new(jx, 4.5, jz)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 460
		bb.Adornee = spark
		bb.Parent = spark

		local uiScale = Instance.new("UIScale")
		uiScale.Scale = isCrit and 1.65 or 1.4
		uiScale.Parent = bb

		local dmgLbl = Instance.new("TextLabel")
		dmgLbl.Size = UDim2.fromScale(1, 1)
		dmgLbl.BackgroundTransparency = 1
		dmgLbl.Text = textStr
		dmgLbl.TextColor3 = textCol or Color3.fromRGB(255, 255, 255)
		dmgLbl.Font = Enum.Font.GothamBlack
		dmgLbl.TextSize = isCrit and 17 or 14
		dmgLbl.Parent = bb
		addTextStroke(dmgLbl, 1.4)

		TweenService:Create(uiScale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1.0,
		}):Play()
		TweenService:Create(bb, TweenInfo.new(dur + 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			StudsOffset = Vector3.new(jx * 1.45, 13, jz * 1.45),
		}):Play()
		TweenService:Create(dmgLbl, TweenInfo.new(dur + 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			TextTransparency = 0.95,
		}):Play()
	end

	TweenService:Create(spark, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
		Size = Vector3.new(size * 2.3, size * 2.3, size * 2.3),
	}):Play()

	-- White-hot inner flash core + 3 fast radial plasma spark streaks
	local flashCore = Instance.new("Part")
	flashCore.Name = "ImpactWhiteCore"
	flashCore.Shape = Enum.PartType.Ball
	flashCore.Anchored = true
	flashCore.CanCollide = false
	flashCore.CastShadow = false
	flashCore.Material = Enum.Material.Neon
	flashCore.Color = Color3.fromRGB(255, 252, 245)
	flashCore.Transparency = 0.08
	flashCore.Size = Vector3.new(size * 0.58, size * 0.58, size * 0.58)
	flashCore.CFrame = CFrame.new(pos)
	flashCore.Parent = beamFXFolder
	TweenService:Create(flashCore, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
		Size = Vector3.new(size * 1.4, size * 1.4, size * 1.4),
	}):Play()
	task.delay(0.16, function()
		if flashCore and flashCore.Parent then
			flashCore:Destroy()
		end
	end)

	for sIdx = 1, 3 do
		local sDir = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
		sDir = (sDir.Magnitude > 0.05) and sDir.Unit or Vector3.new(sIdx == 1 and 1 or -1, 0.4, 0).Unit
		local streak = Instance.new("Part")
		streak.Name = "ImpactPlasmaStreak"
		streak.Anchored = true
		streak.CanCollide = false
		streak.CastShadow = false
		streak.Material = Enum.Material.Neon
		streak.Color = (sIdx == 1) and Color3.fromRGB(255, 252, 240) or color
		streak.Transparency = 0.12
		streak.Size = Vector3.new(0.35, 0.35, 1.8)
		streak.CFrame = CFrame.lookAt(pos + sDir * 0.6, pos + sDir * 3.0)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = streak
		streak.Parent = beamFXFolder
		TweenService:Create(streak, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.lookAt(pos + sDir * (size * 1.9 + 4.5), pos + sDir * (size * 2.5 + 8.0)),
			Size = Vector3.new(0.08, 0.08, 0.6),
			Transparency = 1,
		}):Play()
		task.delay(0.20, function()
			if streak and streak.Parent then
				streak:Destroy()
			end
		end)
	end

	-- Grow a Planet expanding circular ripple shockwave
	local ripple = Instance.new("Part")
	ripple.Name = "ImpactRippleRing"
	ripple.Shape = Enum.PartType.Cylinder
	ripple.Anchored = true
	ripple.CanCollide = false
	ripple.CastShadow = false
	ripple.Material = Enum.Material.Neon
	ripple.Color = color:Lerp(Color3.fromRGB(245, 252, 255), 0.55)
	ripple.Transparency = 0.25
	ripple.Size = Vector3.new(0.18, size * 0.8, size * 0.8)
	ripple.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	ripple.Parent = beamFXFolder
	TweenService:Create(ripple, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
		Size = Vector3.new(0.08, size * 4.2, size * 4.2),
	}):Play()
	task.delay(0.36, function()
		if ripple and ripple.Parent then
			ripple:Destroy()
		end
	end)

	task.delay(dur + 0.08, function()
		if spark and spark.Parent then
			spark:Destroy()
		end
	end)
end

local function spawnVoxelBlastFX(center: Vector3, radius: number, color: Color3, dmg: number?)
	if (center - localPlanetPos).Magnitude > 950 then
		return
	end
	local dmgTxt = (dmg and dmg > 0) and ("💥 -" .. PlanetConfig.FormatNumber(dmg)) or nil
	spawnHitImpactFX(center, color, math.clamp(radius * 0.48, 8, 22), dmgTxt, Color3.fromRGB(255, 215, 75), 0.45)

	-- Burst of glowing voxel cube debris
	for k = 1, 7 do
		local dir = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
		if dir.Magnitude < 0.05 then
			dir = Vector3.new(0, 1, 0)
		else
			dir = dir.Unit
		end
		local cube = Instance.new("Part")
		cube.Shape = Enum.PartType.Block
		cube.Anchored = true
		cube.CanCollide = false
		cube.CastShadow = false
		cube.Material = (k % 2 == 0) and Enum.Material.Neon or Enum.Material.SmoothPlastic
		cube.Color = (k % 2 == 0) and color or Color3.fromRGB(255, 195, 55)
		local sz = 1.6 + math.random() * 1.4
		cube.Size = Vector3.new(sz, sz, sz)
		cube.CFrame = CFrame.new(center) * CFrame.Angles(math.random() * 3, math.random() * 3, 0)
		cube.Parent = beamFXFolder

		local endCF = CFrame.new(center + dir * math.clamp(radius * 0.72, 10, 32)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		TweenService:Create(cube, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = endCF,
			Transparency = 1,
			Size = Vector3.new(0.2, 0.2, 0.2),
		}):Play()
		task.delay(0.45, function()
			if cube and cube.Parent then
				cube:Destroy()
			end
		end)
	end
end

local function findActiveDroneByUid(uid: string?): ActiveDroneEntry?
	if uid then
		for _, dInfo in ipairs(activeDroneModels) do
			if dInfo.Uid == uid and dInfo.Model and dInfo.Model.Parent then
				return dInfo
			end
		end
	end
	return activeDroneModels[1]
end

local function getDroneMuzzlePos(dInfo: ActiveDroneEntry?): Vector3
	if not dInfo or not dInfo.Model or not dInfo.Model.Parent then
		return localPlanetPos
	end
	local root = dInfo.Model.PrimaryPart
	local muzzle = root and root:FindFirstChild("BeamMuzzle") :: Attachment?
	return (muzzle and muzzle.WorldPosition) or dInfo.Model:GetPivot().Position
end

StickyBombFXEvent.OnClientEvent:Connect(function(action: string, ownerUserId: number, payload: any)
	if action == "ClearPlayer" then
		for bId, bEntry in pairs(activeStickyBombs) do
			if bEntry.OwnerUserId == ownerUserId then
				if bEntry.Model and bEntry.Model.Parent then
					bEntry.Model:Destroy()
				end
				activeStickyBombs[bId] = nil
			end
		end
		return
	elseif action == "RemoveByTarget" then
		local targetModel = payload
		for bId, bEntry in pairs(activeStickyBombs) do
			if bEntry.TargetModel == targetModel then
				if bEntry.Model and bEntry.Model.Parent then
					bEntry.Model:Destroy()
				end
				activeStickyBombs[bId] = nil
			end
		end
		return
	elseif action == "Remove" and type(payload) == "table" and payload.BombId then
		local entry = activeStickyBombs[payload.BombId]
		if entry then
			if entry.Model and entry.Model.Parent then
				entry.Model:Destroy()
			end
			activeStickyBombs[payload.BombId] = nil
		end
		return
	elseif action == "DetonateAll" then
		for bId, bEntry in pairs(activeStickyBombs) do
			if bEntry.OwnerUserId == ownerUserId then
				if bEntry.Model and bEntry.Model.Parent then
					bEntry.Model:Destroy()
				end
				activeStickyBombs[bId] = nil
			end
		end
		if type(payload) == "table" then
			diepHUD.PlayKenneySFX("explosionCrunch_00" .. tostring(math.random(0, 4)) .. ".ogg", 0.45, 1.0)
			for _, blast in ipairs(payload) do
				if typeof(blast.Pos) == "Vector3" then
					spawnVoxelBlastFX(blast.Pos, blast.Radius or 32, blast.Color or Color3.fromRGB(255, 95, 45), blast.Damage)
				end
			end
		end
		return
	elseif action == "Attach" and type(payload) == "table" and payload.BombId then
		if ownerUserId == localPlayer.UserId then
			diepHUD.PlayKenneySFX("doorClose_000.ogg", 0.14, 1.45)
		end
		local bColor = payload.Color or Color3.fromRGB(255, 85, 45)
		local bScale = payload.Scale or 1.0
		local destPos = payload.WorldPos or localPlanetPos

		local startPos = destPos
		if ownerUserId == localPlayer.UserId then
			local shooter = findActiveDroneByUid(payload.DroneUid)
			startPos = getDroneMuzzlePos(shooter)
		end

		local bombModel = PlanetGenerator.BuildStickyBombModel(bColor, bScale)
		bombModel.Parent = stickyBombsFolder
		local rotCF = CFrame.Angles(math.random() * 0.6, math.random() * 6.28, math.random() * 0.6)
		bombModel:PivotTo(CFrame.new(startPos) * rotCF)

		local entry: ClientBombEntry = {
			Model = bombModel,
			OwnerUserId = ownerUserId,
			TargetModel = payload.TargetModel,
			TargetRoot = payload.TargetRoot,
			LocalOffset = payload.LocalOffset or Vector3.zero,
			WorldPos = destPos,
			Color = bColor,
			PlacedAt = os.clock(),
		}
		activeStickyBombs[payload.BombId] = entry

		-- Smooth fast 0.14s visual lob from drone barrel to stick point
		local lobSteps = 6
		task.spawn(function()
			for step = 1, lobSteps do
				if not bombModel.Parent or activeStickyBombs[payload.BombId] ~= entry then
					return
				end
				local alpha = step / lobSteps
				local liveDest = destPos
				if entry.TargetRoot and entry.TargetRoot.Parent and entry.TargetRoot:GetAttribute("Available") ~= false then
					liveDest = entry.TargetRoot.CFrame:PointToWorldSpace(entry.LocalOffset)
				end
				local p = startPos:Lerp(liveDest, alpha) + Vector3.new(0, math.sin(alpha * math.pi) * 3.5, 0)
				bombModel:PivotTo(CFrame.new(p) * rotCF)
				task.wait(0.022)
			end
		end)
	end
end)

-- ============================================================================
-- 9B. HOMING 3D DIEP.IO PROJECTILES & HUB PROXIMITY PROMPTS
-- ============================================================================
do
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, triggerPlayer: Player)
		if triggerPlayer ~= localPlayer then
			return
		end
		local action = prompt:GetAttribute("HubAction")
		if type(action) ~= "string" then
			return
		end
		if action == "LaunchArena" then
			diepHUD.PlayKenneySFX("doorOpen_000.ogg", 0.45, 1.0)
			diepHUD.EnterSpaceArena:FireServer()
		elseif action == "RollDrones" then
			toggleTab("Drones", "DRONE SHOP")
		elseif action == "SpinWheel" then
			toggleTab("SpinWheel", "LUCKY SPIN WHEEL")
		elseif action == "Codes" or action == "GroupRewards" then
			toggleTab("BoostsRewards", "CODES & REWARDS")
		elseif action == "PlanetSkins" then
			toggleTab("PlanetSkins", "PLANET SKINS")
		elseif action == "DronePath" then
			toggleTab("DronePath", "DIEP.IO DRONE PATH")
		elseif action == "Tutorial" then
			diepHUD.PlayAudio("UIPop")
			diepHUD.SentBoostTutorial = false
			diepHUD.TutorialAction:FireServer("Restart")
		elseif action == "Contracts" then
			toggleTab("Contracts", "CONTRACTS & STAR MASTERY")
		elseif action == "DailyRewards" then
			toggleTab("DailyRewards", "7-DAY DAILY REWARDS")
		end
	end)

	diepHUD.SpawnMuzzleFlashFX = function(muzzlePos: Vector3, dir: Vector3, color: Color3, scale: number?)
		if (muzzlePos - localPlanetPos).Magnitude > 550 then
			return
		end
		local sc = math.clamp(scale or 1.45, 0.9, 3.2)
		local aimDir = (dir.Magnitude > 0.01) and dir.Unit or Vector3.new(0, 0, -1)
		local flash = Instance.new("Part")
		flash.Name = "MuzzleFlashCore"
		flash.Shape = Enum.PartType.Ball
		flash.Anchored = true
		flash.CanCollide = false
		flash.CastShadow = false
		flash.Material = Enum.Material.Neon
		flash.Color = Color3.fromRGB(255, 252, 240)
		flash.Transparency = 0.05
		flash.Size = Vector3.new(sc * 1.25, sc * 1.25, sc * 1.25)
		flash.CFrame = CFrame.new(muzzlePos + aimDir * 0.45)
		flash.Parent = beamFXFolder

		local ring = Instance.new("Part")
		ring.Name = "MuzzleFlashRing"
		ring.Anchored = true
		ring.CanCollide = false
		ring.CastShadow = false
		ring.Material = Enum.Material.Neon
		ring.Color = color
		ring.Transparency = 0.22
		ring.Size = Vector3.new(sc * 2.0, sc * 2.0, 0.28)
		ring.CFrame = CFrame.lookAt(muzzlePos + aimDir * 0.55, muzzlePos + aimDir * 3.0)
		local rMesh = Instance.new("SpecialMesh")
		rMesh.MeshType = Enum.MeshType.Sphere
		rMesh.Parent = ring
		ring.Parent = beamFXFolder

		TweenService:Create(flash, TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(sc * 0.15, sc * 0.15, sc * 0.15),
			Transparency = 1,
		}):Play()
		TweenService:Create(ring, TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(sc * 3.2, sc * 3.2, 0.1),
			Transparency = 1,
		}):Play()
		task.delay(0.12, function()
			if flash and flash.Parent then flash:Destroy() end
			if ring and ring.Parent then ring:Destroy() end
		end)
	end

	diepHUD.SpawnHomingBullet = function(
		startPos: Vector3,
		dir: Vector3,
		hitPos: Vector3,
		targetModel: Model?,
		color: Color3,
		radius: number?,
		speed: number?,
		style: string?,
		onImpact: ((Vector3) -> ())?
	)
		if (startPos - localPlanetPos).Magnitude > 1150 then
			return
		end
		-- Cap active projectiles at 90 by recycling oldest entry
		local pool = diepHUD.ActiveProjectiles
		if #pool >= 90 then
			local oldest = table.remove(pool, 1)
			if oldest then
				if oldest.Part and oldest.Part.Parent then oldest.Part:Destroy() end
				if oldest.CorePart and oldest.CorePart.Parent then oldest.CorePart:Destroy() end
			end
		end

		local diam = math.clamp((radius or 1.45) * 2.0, 1.8, 9.5)
		local spd = math.clamp(speed or 230, 120, 340)
		local initDir = (dir.Magnitude > 0.01) and dir.Unit or Vector3.new(0, 0, -1)
		local initCF = CFrame.lookAt(startPos, startPos + initDir)

		-- Distinct high-craft directional plasma silhouettes (SpecialMesh Sphere for smooth ellipsoids!)
		local outerSz: Vector3
		local coreSz: Vector3
		local outerTrans: number
		local trailLife: number
		local lightRange: number
		if style == "SniperBeam" then
			outerSz = Vector3.new(diam * 0.46, diam * 0.46, diam * 3.8)
			coreSz = Vector3.new(diam * 0.24, diam * 0.24, diam * 4.1)
			outerTrans = 0.22
			trailLife = 0.28
			lightRange = 16
		elseif style == "HeavySlug" then
			outerSz = Vector3.new(diam * 1.28, diam * 1.28, diam * 1.38)
			coreSz = Vector3.new(diam * 0.76, diam * 0.76, diam * 0.82)
			outerTrans = 0.28
			trailLife = 0.34
			lightRange = 22
		elseif style == "RapidBolt" then
			outerSz = Vector3.new(diam * 0.52, diam * 0.52, diam * 2.35)
			coreSz = Vector3.new(diam * 0.26, diam * 0.26, diam * 2.55)
			outerTrans = 0.22
			trailLife = 0.18
			lightRange = 14
		else
			outerSz = Vector3.new(diam * 0.64, diam * 0.64, diam * 2.1)
			coreSz = Vector3.new(diam * 0.34, diam * 0.34, diam * 2.3)
			outerTrans = 0.22
			trailLife = 0.24
			lightRange = 16
		end

		local outer = Instance.new("Part")
		outer.Name = "DiepPlasmaBolt"
		outer.Anchored = true
		outer.CanCollide = false
		outer.CastShadow = false
		outer.Material = Enum.Material.Neon
		outer.Color = color
		outer.Transparency = outerTrans
		outer.Size = outerSz
		outer.CFrame = initCF
		local oMesh = Instance.new("SpecialMesh")
		oMesh.MeshType = Enum.MeshType.Sphere
		oMesh.Parent = outer

		local pLight = Instance.new("PointLight")
		pLight.Color = color
		pLight.Brightness = 1.4
		pLight.Range = lightRange
		pLight.Shadows = false
		pLight.Parent = outer

		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, outerSz.Y * 0.42, 0)
		a0.Parent = outer

		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -outerSz.Y * 0.42, 0)
		a1.Parent = outer

		local tr = Instance.new("Trail")
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Lifetime = trailLife
		tr.MinLength = 0.1
		tr.FaceCamera = true
		tr.LightEmission = 1.0
		tr.Color = ColorSequence.new(Color3.fromRGB(255, 252, 245), color)
		tr.WidthScale = NumberSequence.new(1.0, 0.04)
		tr.Transparency = NumberSequence.new(0.10, 1.0)
		tr.Parent = outer

		local core = Instance.new("Part")
		core.Name = "DiepPlasmaCore"
		core.Anchored = true
		core.CanCollide = false
		core.CastShadow = false
		core.Material = Enum.Material.Neon
		core.Color = Color3.fromRGB(255, 252, 245)
		core.Transparency = 0.04
		core.Size = coreSz
		core.CFrame = initCF
		local cMesh = Instance.new("SpecialMesh")
		cMesh.MeshType = Enum.MeshType.Sphere
		cMesh.Parent = core

		outer.Parent = beamFXFolder
		core.Parent = beamFXFolder

		local dist = (hitPos - startPos).Magnitude
		table.insert(pool, {
			Part = outer,
			CorePart = core,
			Pos = startPos,
			Dir = initDir,
			TargetPos = hitPos,
			TargetModel = targetModel,
			Speed = spd,
			Elapsed = 0,
			MaxTime = math.clamp((dist / spd) + 0.85, 0.32, 2.5),
			OnImpact = onImpact,
		})
	end

	diepHUD.StepProjectiles = function(dt: number)
		local pool = diepHUD.ActiveProjectiles
		local i = #pool
		while i >= 1 do
			local p = pool[i]
			p.Elapsed += dt
			if p.TargetModel and p.TargetModel.Parent then
				local prim = p.TargetModel.PrimaryPart
				if prim then
					p.TargetPos = prim.Position
				else
					p.TargetPos = p.TargetModel:GetPivot().Position
				end
				local toTarget = p.TargetPos - p.Pos
				if toTarget.Magnitude > 0.2 then
					p.Dir = p.Dir:Lerp(toTarget.Unit, math.clamp(dt * 8.5, 0, 1)).Unit
				end
			end
			p.Pos += p.Dir * (p.Speed * dt)
			local cf = CFrame.lookAt(p.Pos, p.Pos + p.Dir)
			if p.Part and p.Part.Parent then
				p.Part.CFrame = cf
			end
			if p.CorePart and p.CorePart.Parent then
				p.CorePart.CFrame = cf
			end
			local remain = (p.TargetPos - p.Pos).Magnitude
			if remain <= math.max(5.5, p.Speed * dt * 1.4) or p.Elapsed >= p.MaxTime or (not p.Part) or (not p.Part.Parent) then
				if p.Part and p.Part.Parent then
					p.Part:Destroy()
				end
				if p.CorePart and p.CorePart.Parent then
					p.CorePart:Destroy()
				end
				if p.OnImpact then
					p.OnImpact(p.TargetModel and p.TargetPos or p.Pos)
				end
				local last = #pool
				pool[i] = pool[last]
				pool[last] = nil
			end
			i -= 1
		end
	end
end

-- World Boss Attack Telegraph Danger Rings (PlasmaStrike & NovaRing)
do
	diepHUD.BossTelegraphFX.OnClientEvent:Connect(function(data: any)
		if type(data) ~= "table" or typeof(data.Pos) ~= "Vector3" then
			return
		end
		local pos = data.Pos
		if (pos - localPlanetPos).Magnitude > 950 then
			return
		end
		local radius = math.max(10, tonumber(data.Radius) or 44)
		local duration = math.max(0.4, tonumber(data.Duration) or 1.6)
		local col = typeof(data.Color) == "Color3" and data.Color or Color3.fromRGB(255, 78, 72)

		local outer = Instance.new("Part")
		outer.Name = "BossTelegraphOuter"
		outer.Shape = Enum.PartType.Cylinder
		outer.Anchored = true
		outer.CanCollide = false
		outer.CastShadow = false
		outer.Material = Enum.Material.Neon
		outer.Color = col
		outer.Transparency = 0.68
		outer.Size = Vector3.new(0.65, radius * 2, radius * 2)
		outer.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
		outer.Parent = beamFXFolder

		local inner = Instance.new("Part")
		inner.Name = "BossTelegraphCharge"
		inner.Shape = Enum.PartType.Cylinder
		inner.Anchored = true
		inner.CanCollide = false
		inner.CastShadow = false
		inner.Material = Enum.Material.Neon
		inner.Color = Color3.fromRGB(255, 224, 92)
		inner.Transparency = 0.45
		inner.Size = Vector3.new(0.95, 4, 4)
		inner.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
		inner.Parent = beamFXFolder

		TweenService:Create(inner, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
			Size = Vector3.new(0.95, radius * 2, radius * 2),
			Color = col,
		}):Play()
		diepHUD.PlayKenneySFX("laserSmall_000.ogg", 0.22, 0.72)

		task.delay(duration, function()
			if outer and outer.Parent then
				outer.Transparency = 0.25
				TweenService:Create(outer, TweenInfo.new(0.22), { Transparency = 1 }):Play()
			end
			if inner and inner.Parent then
				TweenService:Create(inner, TweenInfo.new(0.22), { Transparency = 1 }):Play()
			end
			diepHUD.AddScreenShake(data.Kind == "NovaRing" and 0.9 or 0.4)
			task.delay(0.25, function()
				if outer and outer.Parent then outer:Destroy() end
				if inner and inner.Parent then inner:Destroy() end
			end)
		end)
	end)
end

-- Grand Size-Scaled Celestial Shatter & Supernova VFX + Subtle Blue Border Vignette
do
	-- 1) Subtle Smooth Blue Screen-Edge Vignette + Warning Pill (Arena Border)
	local borderEdges: { Frame } = {}
	local edgeColor = Color3.fromRGB(48, 138, 255)
	for _, spec in ipairs({
		{ Name = "BorderEdgeTop", Size = UDim2.new(1, 0, 0, 120), Pos = UDim2.new(0, 0, 0, 0), Anchor = Vector2.new(0, 0), Rot = 90 },
		{ Name = "BorderEdgeBottom", Size = UDim2.new(1, 0, 0, 120), Pos = UDim2.new(0, 0, 1, 0), Anchor = Vector2.new(0, 1), Rot = -90 },
		{ Name = "BorderEdgeLeft", Size = UDim2.new(0, 140, 1, 0), Pos = UDim2.new(0, 0, 0, 0), Anchor = Vector2.new(0, 0), Rot = 0 },
		{ Name = "BorderEdgeRight", Size = UDim2.new(0, 140, 1, 0), Pos = UDim2.new(1, 0, 0, 0), Anchor = Vector2.new(1, 0), Rot = 180 },
	}) do
		local f = Instance.new("Frame")
		f.Name = spec.Name
		f.Size = spec.Size
		f.Position = spec.Pos
		f.AnchorPoint = spec.Anchor
		f.BackgroundColor3 = edgeColor
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Active = false
		f.ZIndex = 2
		f.Parent = screenGui
		local g = Instance.new("UIGradient")
		g.Rotation = spec.Rot
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.45, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = f
		table.insert(borderEdges, f)
	end

	local borderPill = Instance.new("Frame")
	borderPill.Name = "BorderWarningPill"
	borderPill.Size = UDim2.new(0, 356, 0, 34)
	borderPill.AnchorPoint = Vector2.new(0.5, 0)
	borderPill.Position = UDim2.new(0.5, 0, 0, 96)
	borderPill.BackgroundColor3 = Color3.fromRGB(12, 22, 42)
	borderPill.BackgroundTransparency = 1
	borderPill.Visible = false
	borderPill.ZIndex = 12
	borderPill.Parent = inGameHUD
	addCorner(borderPill, 10)
	local bpStroke = addBorderStroke(borderPill, Color3.fromRGB(78, 168, 255), 1.4)
	bpStroke.Transparency = 1

	local bpLbl = Instance.new("TextLabel")
	bpLbl.Size = UDim2.fromScale(1, 1)
	bpLbl.BackgroundTransparency = 1
	bpLbl.Text = "⚠ APPROACHING DEEP SPACE BORDER — TURN BACK"
	bpLbl.TextColor3 = Color3.fromRGB(168, 222, 255)
	bpLbl.TextTransparency = 1
	bpLbl.Font = Enum.Font.GothamBlack
	bpLbl.TextSize = 11
	bpLbl.ZIndex = 13
	bpLbl.Parent = borderPill

	diepHUD.BorderAlpha = 0
	diepHUD.UpdateBorderVignette = function(alpha: number)
		local a = math.clamp(alpha, 0, 1)
		local edgeTransp = 1 - (a * 0.28) -- Very subtle, smooth blue tint (max 0.28 opacity)
		for _, f in ipairs(borderEdges) do
			f.BackgroundTransparency = edgeTransp
		end
		if a > 0.04 then
			borderPill.Visible = true
			borderPill.BackgroundTransparency = 1 - (a * 0.84)
			bpStroke.Transparency = 1 - (a * 0.72)
			bpLbl.TextTransparency = 1 - a
		else
			borderPill.Visible = false
		end
	end

	-- 2) Grand Size-Scaled Supernova & Planet Shatter Animation (`CelestialShatterFX`)
	local shatterRemote = Remotes:WaitForChild("CelestialShatterFX") :: RemoteEvent
	shatterRemote.OnClientEvent:Connect(function(data: any)
		if type(data) ~= "table" or typeof(data.Pos) ~= "Vector3" then
			return
		end
		local pos = data.Pos :: Vector3
		local dist = (pos - localPlanetPos).Magnitude
		if dist > 4800 then
			return
		end
		local radius = math.max(14, tonumber(data.Radius) or 28)
		local isStar = (data.Kind == "Star")
		local primaryCol = typeof(data.PrimaryColor) == "Color3" and (data.PrimaryColor :: Color3) or Color3.fromRGB(255, 195, 75)
		local secondaryCol = typeof(data.SecondaryColor) == "Color3" and (data.SecondaryColor :: Color3) or Color3.fromRGB(255, 250, 225)
		local sizeScale = math.clamp(radius / 24, 1.0, 9.5)

		-- Distance-scaled cinematic camera shake
		local distFalloff = math.clamp(1 - (dist / 2200), 0.12, 1.0)
		diepHUD.AddScreenShake(math.clamp(sizeScale * 0.35, 0.45, 2.2) * distFalloff)

		-- Deep explosion SFX (deeper & grander for huge stars/planets!)
		if isStar then
			diepHUD.PlayKenneySFX("explosionCrunch_000.ogg", 0.55 * distFalloff, 0.58)
			diepHUD.PlayAudio("ClassEvolve", 0.72, 0.75 * distFalloff)
		else
			diepHUD.PlayKenneySFX("explosionCrunch_001.ogg", math.clamp(0.32 + sizeScale * 0.04, 0.32, 0.52) * distFalloff, math.clamp(1.0 - sizeScale * 0.05, 0.65, 0.98))
		end

		-- Stage 1: Blazing Supernova Core Flash + Dynamic PointLight Burst
		local flash = Instance.new("Part")
		flash.Name = "CelestialShatterCore"
		flash.Shape = Enum.PartType.Ball
		flash.Anchored = true
		flash.CanCollide = false
		flash.CastShadow = false
		flash.Material = Enum.Material.Neon
		flash.Color = Color3.fromRGB(255, 252, 240)
		flash.Transparency = 0.02
		flash.Size = Vector3.new(radius * 0.6, radius * 0.6, radius * 0.6)
		flash.CFrame = CFrame.new(pos)
		flash.Parent = beamFXFolder

		local pLight = Instance.new("PointLight")
		pLight.Color = primaryCol
		pLight.Brightness = isStar and 6.0 or 3.5
		pLight.Range = math.min(60, radius * 2.5)
		pLight.Shadows = false
		pLight.Parent = flash

		TweenService:Create(flash, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(radius * 2.8, radius * 2.8, radius * 2.8),
			Color = primaryCol,
		}):Play()
		task.delay(0.24, function()
			if flash and flash.Parent then
				TweenService:Create(flash, TweenInfo.new(isStar and 0.95 or 0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Size = Vector3.new(radius * 4.4, radius * 4.4, radius * 4.4),
					Transparency = 1,
				}):Play()
			end
			task.delay(isStar and 1.0 or 0.7, function()
				if flash and flash.Parent then
					flash:Destroy()
				end
			end)
		end)

		-- Stage 2: 3 Tilted Expanding Shockwave Rings sweeping up to Radius * 5.2
		for rIdx, tiltSpec in ipairs({
			{ Ang = CFrame.Angles(0, 0, 0), Col = Color3.fromRGB(255, 250, 225) },
			{ Ang = CFrame.Angles(math.rad(38), math.rad(22), 0), Col = primaryCol },
			{ Ang = CFrame.Angles(math.rad(-44), math.rad(-18), math.rad(16)), Col = secondaryCol },
		}) do
			local ring = Instance.new("Part")
			ring.Name = "ShatterShockwave_" .. rIdx
			ring.Anchored = true
			ring.CanCollide = false
			ring.CastShadow = false
			ring.Material = Enum.Material.Neon
			ring.Color = tiltSpec.Col
			ring.Transparency = 0.22
			ring.Size = Vector3.new(radius * 0.9, math.max(0.8, radius * 0.08), radius * 0.9)
			ring.CFrame = CFrame.new(pos) * tiltSpec.Ang
			local rm = Instance.new("SpecialMesh")
			rm.MeshType = Enum.MeshType.Sphere
			rm.Parent = ring
			ring.Parent = beamFXFolder

			local targetDiam = radius * (isStar and 5.6 or 4.8) * (0.9 + rIdx * 0.14)
			local dur = (isStar and 1.45 or 0.95) + rIdx * 0.18
			TweenService:Create(ring, TweenInfo.new(dur, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
				Size = Vector3.new(targetDiam, math.max(0.4, radius * 0.03), targetDiam),
				Transparency = 1,
			}):Play()
			task.delay(dur + 0.08, function()
				if ring and ring.Parent then
					ring:Destroy()
				end
			end)
		end

		-- Stage 3: 18..36 Spinning Glowing Crust Shards & Plasma Comets blasting radially outward
		local debrisCount = math.clamp(math.floor(16 + sizeScale * 2.4), 18, 36)
		for dIdx = 1, debrisCount do
			local dir = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
			dir = (dir.Magnitude > 0.05) and dir.Unit or Vector3.new(1, 0.2, 0).Unit
			local travelDist = radius * (2.6 + math.random() * 2.8)
			local shardSz = math.clamp(radius * (0.14 + math.random() * 0.16), 1.8, 22)
			local dur = (isStar and 1.6 or 1.2) + math.random() * 0.8

			local shard = Instance.new("Part")
			shard.Name = "ShatterDebris_" .. dIdx
			shard.Anchored = true
			shard.CanCollide = false
			shard.CastShadow = false
			shard.Material = (dIdx % 3 == 0) and Enum.Material.Basalt or Enum.Material.Neon
			shard.Color = (dIdx % 3 == 0) and Color3.fromRGB(38, 36, 48) or ((dIdx % 2 == 0) and primaryCol or secondaryCol)
			shard.Size = Vector3.new(shardSz, shardSz * 0.65, shardSz * 1.45)
			shard.CFrame = CFrame.new(pos + dir * (radius * 0.45)) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
			shard.Parent = beamFXFolder

			TweenService:Create(shard, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(pos + dir * travelDist) * CFrame.Angles(math.random() * 10, math.random() * 10, math.random() * 10),
				Size = Vector3.new(shardSz * 0.2, shardSz * 0.15, shardSz * 0.2),
				Transparency = 1,
			}):Play()
			task.delay(dur + 0.08, function()
				if shard and shard.Parent then
					shard:Destroy()
				end
			end)
		end
	end)
end

-- Damage Flash Tick, Elastic Recoil Bounce & Mutual Body Ram Feedback
do
	local function flashModelRed(mdl: Model?)
		if not mdl or not mdl.Parent then
			return
		end
		local hl = mdl:FindFirstChild("DamageFlashHL") :: Highlight?
		if not hl then
			hl = Instance.new("Highlight")
			hl.Name = "DamageFlashHL"
			hl.DepthMode = Enum.HighlightDepthMode.Occluded
			hl.Parent = mdl
		end
		hl.FillColor = Color3.fromRGB(255, 38, 38)
		hl.OutlineColor = Color3.fromRGB(255, 138, 112)
		hl.FillTransparency = 0.14
		hl.OutlineTransparency = 0.06
		TweenService:Create(hl, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			FillTransparency = 1,
			OutlineTransparency = 1,
		}):Play()
	end

	diepHUD.DamageTickFX.OnClientEvent:Connect(function(data: any)
		if type(data) ~= "table" then
			return
		end
		flashModelRed(localActivePlanetModel)
		if typeof(data.TargetModel) == "Instance" and data.TargetModel:IsA("Model") then
			flashModelRed(data.TargetModel)
		end

		local awayDir = Vector3.new(0, 0, 1)
		if typeof(data.SourcePos) == "Vector3" then
			if diepHUD.AddThreatIndicator then
				diepHUD.AddThreatIndicator(data.SourcePos)
			end
			local delta = localPlanetPos - data.SourcePos
			if delta.Magnitude > 0.1 then
				awayDir = delta.Unit
			end
		end
		local kb = tonumber(data.KnockbackForce) or 0
		if kb > 0 then
			localVelocity += awayDir * kb
		end
		diepHUD.DamageBounceAt = os.clock()
		diepHUD.DamageBounceDir = awayDir
		diepHUD.DamageBounceAmp = (data.IsBodyRam == true) and 4.8 or 2.2

		local selfDmg = tonumber(data.SelfDamage) or 0
		if selfDmg > 0 then
			local txt = "-" .. PlanetConfig.FormatNumber(selfDmg)
			spawnHitImpactFX(localPlanetPos + Vector3.new(0, 12, 0), Color3.fromRGB(255, 48, 48), 4.8, txt, Color3.fromRGB(255, 72, 72), 0.45)
		end
		if data.IsBodyRam == true then
			diepHUD.PlayKenneySFX("explosionCrunch_000.ogg", 0.28, 1.25)
			diepHUD.AddScreenShake(0.68)
		else
			diepHUD.AddScreenShake(0.28)
		end
	end)
end

DroneBeamFXEvent.OnClientEvent:Connect(function(
	shooterUserId: number,
	targetModel: Model?,
	totalDamage: number,
	destroyed: boolean,
	hitPosArg: Vector3?,
	fxData: any?
)
	local targetPos = hitPosArg
	if not targetPos and targetModel and targetModel.Parent then
		targetPos = targetModel:GetPivot().Position
	end
	if not targetPos then
		return
	end

	local style = (type(fxData) == "table" and fxData.Style) or "Standard"
	local beamColor = (type(fxData) == "table" and fxData.BeamColor) or Color3.fromRGB(115, 235, 255)
	local bRadius = (type(fxData) == "table" and fxData.BulletRadius) or (style == "HeavySlug" and 2.7 or (style == "RapidBolt" and 1.1 or 1.45))
	local bSpeed = (type(fxData) == "table" and fxData.BulletSpeed) or (style == "SniperBeam" and 330 or (style == "HeavySlug" and 205 or 235))

	local isLocal = (shooterUserId == localPlayer.UserId)
	local originPos = localPlanetPos
	local fxColor = isLocal and beamColor or ((type(fxData) == "table" and fxData.BeamColor) or Color3.fromRGB(255, 115, 95))

	if isLocal then
		if targetModel and targetModel.Parent and not destroyed then
			activeDroneTarget = targetModel
			spawnHitImpactFX(targetPos, beamColor, 4.2, nil, nil, 0.18)
		elseif destroyed and activeDroneTarget == targetModel then
			activeDroneTarget = nil
		end
		local dInfo = findActiveDroneByUid(type(fxData) == "table" and fxData.DroneUid or nil)
		originPos = getDroneMuzzlePos(dInfo)
		fxColor = (type(fxData) == "table" and fxData.BeamColor) or (dInfo and dInfo.BeamColor) or beamColor

		if style == "HeavySlug" then
			diepHUD.PlayKenneySFX("laserLarge_00" .. tostring(math.random(0, 4)) .. ".ogg", 0.34, 0.85)
		elseif style == "SniperBeam" then
			diepHUD.PlayKenneySFX("laserLarge_00" .. tostring(math.random(0, 4)) .. ".ogg", 0.30, 1.25)
		elseif style == "RapidBolt" then
			diepHUD.PlayKenneySFX("laserSmall_00" .. tostring(math.random(0, 4)) .. ".ogg", 0.19, 1.25)
		else
			diepHUD.PlayKenneySFX("laserSmall_00" .. tostring(math.random(0, 4)) .. ".ogg", 0.25, 1.02)
		end
		if destroyed then
			diepHUD.PlayKenneySFX("explosionCrunch_00" .. tostring(math.random(0, 4)) .. ".ogg", 0.36, 1.1)
			diepHUD.AddScreenShake(0.32)
			diepHUD.KillFovKick = math.max(tonumber(diepHUD.KillFovKick) or 0, 1.8)
		end
	elseif shooterUserId == -999 and type(fxData) == "table" and typeof(fxData.OriginPos) == "Vector3" then
		originPos = fxData.OriginPos
	else
		local pFolder = Workspace:FindFirstChild("PlayerPlanets")
		if pFolder then
			for _, pm in ipairs(pFolder:GetChildren()) do
				if pm:IsA("Model") and pm:GetAttribute("OwnerUserId") == shooterUserId then
					originPos = pm:GetPivot().Position
					if (originPos - localPlanetPos).Magnitude < 450 then
						for _, ch in ipairs(pm:GetChildren()) do
							if ch:IsA("Model") and string.sub(ch.Name, 1, 9) == "BotDrone_" then
								local mAtt = ch:FindFirstChild("BeamMuzzle", true) :: Attachment?
								if mAtt then
									originPos = mAtt.WorldPosition
								else
									originPos = ch:GetPivot().Position
								end
								break
							end
						end
					end
					break
				end
			end
		end
	end

	local function emitImpactFX(impPos: Vector3)
		if totalDamage and totalDamage > 0 then
			local isPylonHit = (targetModel ~= nil) and (targetModel:GetAttribute("IsBossPylon") == true)
			local isHeavy = destroyed or (totalDamage >= 80)
			local initSz = destroyed and 6.2 or (isHeavy and 5.2 or 3.0)
			local col = destroyed and Color3.fromRGB(255, 215, 75)
				or (isPylonHit and Color3.fromRGB(95, 240, 255)
				or (isHeavy and Color3.fromRGB(255, 198, 68) or fxColor))
			local txt = (isHeavy and "💥 -" or "-") .. PlanetConfig.FormatNumber(totalDamage)
			spawnHitImpactFX(impPos, col, initSz, txt, col, isHeavy and 0.52 or 0.40)
		end
		if isLocal and style == "HeavySlug" and type(fxData) == "table" and (fxData.BlastRadius or 0) > 0 then
			spawnVoxelBlastFX(impPos, math.min(22, fxData.BlastRadius), fxColor, nil)
		end
	end

	local bullets = (type(fxData) == "table" and type(fxData.Bullets) == "table") and fxData.Bullets or nil
	local localDInfo = isLocal and findActiveDroneByUid(type(fxData) == "table" and fxData.DroneUid or nil) or nil
	if bullets and #bullets > 0 then
		for idx, b in ipairs(bullets) do
			local bHit = (typeof(b.HitPos) == "Vector3") and b.HitPos or targetPos
			local bDir = (typeof(b.Dir) == "Vector3" and b.Dir.Magnitude > 0.01) and b.Dir.Unit or (bHit - originPos).Unit
			local bStart = (style == "Octo360" or style == "Flank") and ((isLocal and localPlanetPos or originPos) + bDir * 9) or originPos
			if idx == 1 then
				if localDInfo then
					localDInfo.RecoilOffset = -bDir * (style == "HeavySlug" and 2.8 or (style == "SniperBeam" and 2.2 or 1.25))
				end
				if diepHUD.SpawnMuzzleFlashFX then
					diepHUD.SpawnMuzzleFlashFX(bStart, bDir, fxColor, bRadius)
				end
			end
			diepHUD.SpawnHomingBullet(
				bStart,
				bDir,
				bHit,
				b.TargetModel,
				fxColor,
				bRadius,
				bSpeed,
				style,
				(idx == 1) and emitImpactFX or nil
			)
		end
	else
		local fallbackDir = (targetPos - originPos).Magnitude > 0.1 and (targetPos - originPos).Unit or Vector3.new(0, 0, -1)
		if localDInfo then
			localDInfo.RecoilOffset = -fallbackDir * (style == "HeavySlug" and 2.8 or (style == "SniperBeam" and 2.2 or 1.25))
		end
		if diepHUD.SpawnMuzzleFlashFX then
			diepHUD.SpawnMuzzleFlashFX(originPos, fallbackDir, fxColor, bRadius)
		end
		diepHUD.SpawnHomingBullet(originPos, fallbackDir, targetPos, targetModel, fxColor, bRadius, bSpeed, style, emitImpactFX)
	end
end)

-- ============================================================================
-- 10. STATE SYNC & LIVE UI REFRESH
-- ============================================================================
local function getMissionProgressLocal(goalType: string): number
	if goalType == "ResourceMinerals" then
		return (currentState.Resources and currentState.Resources.Minerals) or 0
	elseif goalType == "DroneLevels" then
		return currentState.DroneLevels or 0
	elseif goalType == "TotalUpgrades" then
		local s = 0
		for _, v in pairs(currentState.PlanetUpgrades or {}) do
			s += (v or 0)
		end
		return s
	elseif goalType == "TotalMachineTiers" or goalType == "MachineTiers" then
		local s = 0
		for _, v in pairs(currentState.MachineTiers or {}) do
			s += (v or 0)
		end
		return s
	elseif goalType == "OrbsHarvested" then
		return currentState.OrbsHarvested or 0
	elseif goalType == "UnlockedEvolutions" then
		local c = 0
		for _, v in pairs(currentState.UnlockedEvolutions or {}) do
			if v then
				c += 1
			end
		end
		return c
	elseif goalType == "StationsUnlocked" or goalType == "UnlockedStations" then
		local c = 0
		for _, v in pairs(currentState.UnlockedStations or {}) do
			if v then
				c += 1
			end
		end
		return math.max(0, c - 1)
	elseif goalType == "DronesHatched" or goalType == "CompanionsHatched" then
		return currentState.DronesHatched or #(currentState.Companions or {})
	elseif goalType == "DrillLevel" then
		return (currentState.Rates and currentState.Rates.DrillPower) or 1
	elseif goalType == "PlanetValue" then
		return currentState.PlanetValueScore or 0
	elseif goalType == "LevelReached" then
		return currentState.Level or 1
	end
	return 0
end

local function formatSecondsMMSS(sec: number): string
	local s = math.max(0, math.floor(sec))
	local m = math.floor(s / 60)
	local r = s % 60
	return string.format("%02d:%02d", m, r)
end

refreshUI = function()
	local inSpace = (currentState.InSpaceArena == true)
	inGameHUD.Visible = true
	bottomDroneSlotsBar.Visible = inSpace
	if diepHUD.HPBarFrame then
		diepHUD.HPBarFrame.Visible = inSpace
	end
	if diepHUD.AutoFireBtn then
		diepHUD.AutoFireBtn.Visible = inSpace
	end
	if diepHUD.StarterQuickHint then
		diepHUD.StarterQuickHint.Visible = inSpace and ((currentState.Level or 1) <= 2) and (not modalFrame.Visible)
	end
	if diepHUD.MobileTouchHUD then
		diepHUD.MobileTouchHUD.Visible = inSpace and (not modalFrame.Visible)
	end
	if not inSpace then
		for _, chv in ipairs(threatChevrons) do
			chv.Visible = false
		end
	end
	if diepHUD.OverdriveBtn then
		diepHUD.OverdriveBtn.Visible = inSpace
		local odActive = (currentState.OverdriveActive == true)
		local odRem = tonumber(currentState.OverdriveRemaining) or 0
		local odPct = math.clamp(tonumber(currentState.OverdriveCharge) or 0, 0, 100)
		local fillRatio = odActive and math.clamp(odRem / 8.0, 0, 1) or (odPct / 100)
		if diepHUD.OverdriveFill then
			diepHUD.OverdriveFill.Size = UDim2.fromScale(fillRatio, 1)
			diepHUD.OverdriveFill.BackgroundColor3 = odActive and Color3.fromRGB(255, 115, 55) or ((odPct >= 100) and Color3.fromRGB(255, 224, 65) or Color3.fromRGB(72, 215, 255))
		end
		if diepHUD.OverdriveLbl then
			if odActive then
				diepHUD.OverdriveLbl.Text = string.format("🔥 OVERDRIVE (%.1fs)!", odRem)
			elseif odPct >= 100 then
				diepHUD.OverdriveLbl.Text = "⚡ [V] OVERDRIVE READY!"
			else
				diepHUD.OverdriveLbl.Text = string.format("⚡ OVERDRIVE: %d%%", math.floor(odPct))
			end
		end
	end
	if diepHUD.ServerBoostBanner then
		local srvRemState = tonumber(currentState.ServerBoostRemaining) or 0
		if srvRemState > 1 and (diepHUD.ServerBoostEndsAt or 0) <= os.clock() then
			diepHUD.ServerBoostEndsAt = os.clock() + srvRemState
			diepHUD.ServerBoostActivator = tostring(currentState.ServerBoostActivator or "")
		end
		local sbLeft = math.max(0, (diepHUD.ServerBoostEndsAt or 0) - os.clock())
		diepHUD.ServerBoostBanner.Visible = (sbLeft > 1) and (not modalFrame.Visible)
		diepHUD.ServerBoostBanner.Position = inSpace and UDim2.new(0.5, 0, 0, 46) or UDim2.new(0.5, 0, 0, 100)
		if diepHUD.ServerBoostLbl and sbLeft > 1 then
			local actBy = (type(diepHUD.ServerBoostActivator) == "string" and diepHUD.ServerBoostActivator ~= "") and (" by " .. diepHUD.ServerBoostActivator) or ""
			diepHUD.ServerBoostLbl.Text = string.format("🌐 SERVER 2x XP & GEMS (%s)%s!", formatSecondsMMSS(sbLeft), actBy)
		end
	end
	if diepHUD.HubLaunchBanner then
		diepHUD.HubLaunchBanner.Visible = (not inSpace) and (not modalFrame.Visible)
	end
	if diepHUD.LeaderboardFrame then
		diepHUD.LeaderboardFrame.Visible = true
	end
	if diepHUD.HubModeBtnLbl then
		diepHUD.HubModeBtnLbl.Text = inSpace and "RETURN HUB" or "LAUNCH SPACE"
	end

	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
	end)

	refreshShowroomAndActivePlanetModels()
	rebuildOrbitingDrones()

	-- Sync Planet Skins picker, Lucky Spin Wheel & Join Group Chest states
	do
		local activeSkin = (currentState.Look and currentState.Look.PlanetType) or (currentState.Look and currentState.Look.Biome) or "Terrestrial"
		if diepHUD.SkinEquipBtns then
			for skinId, eqBtn in pairs(diepHUD.SkinEquipBtns) do
				local isCur = (skinId == activeSkin)
				eqBtn.Text = isCur and "★ EQUIPPED" or "EQUIP SKIN"
				UITheme.StyleBevelButton(eqBtn, isCur and "Gold" or "Teal", 9)
			end
		end

		local freeSpins = currentState.FreeSpins or 0
		local nextIn = math.max(0, math.floor(currentState.NextFreeSpinIn or 0))
		if diepHUD.SpinStatusLbl then
			diepHUD.SpinStatusLbl.Text = string.format(
				"🎡 FREE SPINS: %d  |  NEXT FREE SPIN: %s",
				freeSpins,
				(freeSpins > 0 or nextIn <= 0) and "READY NOW!" or formatSecondsMMSS(nextIn)
			)
		end
		if diepHUD.SpinFreeBtn then
			diepHUD.SpinFreeBtn.Text = (freeSpins > 0)
				and string.format("🎡 FREE SPIN (%d READY)", freeSpins)
				or ("⏳ FREE IN " .. formatSecondsMMSS(nextIn))
			UITheme.StyleBevelButton(diepHUD.SpinFreeBtn, (freeSpins > 0) and "Gold" or "Slate", 12)
		end
		if diepHUD.SpinGemsBtn then
			local cost = PlanetConfig.SpinCostGems or 75
			local hasGems = (currentState.Gems or 0) >= cost
			UITheme.StyleBevelButton(diepHUD.SpinGemsBtn, hasGems and "Teal" or "Slate", 12)
		end

		if diepHUD.GroupChestBtn then
			local claimed = (currentState.ClaimedGroupReward == true)
			diepHUD.GroupChestBtn.Text = claimed and "CLAIMED ✓" or "CLAIM CHEST"
			UITheme.StyleBevelButton(diepHUD.GroupChestBtn, claimed and "Slate" or "Gold", 10)
		end
	end

	local rates = currentState.Rates or {}
	local res = currentState.Resources or {}
	local ownedDrones = currentState.Companions or {}
	local eqCount = 0
	for _, entry in ipairs(ownedDrones) do
		if entry.Equipped then
			eqCount += 1
		end
	end
	local maxSlots = currentState.MaxEquippedDrones or rates.MaxEquippedDrones or 5
	local drillPower = rates.DrillPower or 0
	local droneDamage = rates.DroneDamage or 0
	local fleetDPS = rates.DroneDPS or droneDamage

	-- Update Top-Left Currency Bars, Level/XP Bar & Modal Header Mini Pills
	local playerLvl = currentState.Level or 1
	local curXP = currentState.XP or 0
	local reqXP = currentState.XPToNextLevel or PlanetConfig.GetXPForLevel(playerLvl)
	local xpRatio = math.clamp(curXP / math.max(1, reqXP), 0, 1)

	levelXPBarFill.Size = UDim2.new(xpRatio, 0, 1, 0)
	levelXPBarText.Text = string.format(
		"LEVEL %d  •  %s / %s XP",
		playerLvl,
		PlanetConfig.FormatNumber(curXP),
		PlanetConfig.FormatNumber(reqXP)
	)

	statCards.Minerals.ValueLabel.Text = PlanetConfig.FormatNumber(res.Minerals or 0)
	statCards.Gems.ValueLabel.Text = PlanetConfig.FormatNumber(currentState.Gems or 0)

	modalHeaderOreLbl.Text = "⛏ " .. PlanetConfig.FormatNumber(res.Minerals or 0)

	-- Update Top-Center Status Banner + Orange-Red Sub-Banner + Collapsible Drawer
	local rIdx = currentState.RankIndex or 1
	local rankDef = PlanetConfig.PlanetaryRanks[rIdx] or PlanetConfig.PlanetaryRanks[1]
	local nextRankDef = PlanetConfig.PlanetaryRanks[rIdx + 1]
	local ascCount = currentState.Ascensions or 0
	local ascMult = math.pow(2.5, ascCount)
	local ascTag = (ascCount > 0) and string.format(" • ASC.%d (%sx)", ascCount, PlanetConfig.FormatNumber(ascMult)) or ""

	local zTier = rates.CurrentZoneTier or 1
	local zShortNames = { "Sanctuary Orbit", "Golden Belt", "Bio-Nebula", "Magma Rift", "Void Core", "Eternity Singularity" }
	topCompactSummaryLbl.Text = string.format("NOW: %s", zShortNames[zTier] or ("Zone " .. tostring(zTier)))
	topCompactBadge.Text = string.format("Rank %d  •  %d/%d Drones Active", rankDef.Rank, eqCount, maxSlots)
	topRallyText.Text = string.format("🔥 DRILL x%s  •  DPS %s", PlanetConfig.FormatNumber(drillPower), PlanetConfig.FormatNumber(fleetDPS))

	local activeBoostTags = {}
	for _, bDef in ipairs(PlanetConfig.Boosters) do
		local rem = (currentState.ActiveBoosters and currentState.ActiveBoosters[bDef.Id]) or 0
		if rem > 0 then
			table.insert(activeBoostTags, string.format("%s %s", bDef.Icon, formatSecondsMMSS(rem)))
		end
	end
	local nextStationText = "All Gates Unlocked"
	for _, st in ipairs(PlanetConfig.SpaceStations) do
		local isUnl = (st.GemCost == 0) or (currentState.UnlockedStations and currentState.UnlockedStations[st.Id] == true)
		if not isUnl then
			local d = math.floor((st.Position - localPlanetPos).Magnitude)
			nextStationText = string.format("Next Gate: %s (%s studs • %s💎)", st.Name, PlanetConfig.FormatNumber(d), PlanetConfig.FormatNumber(st.GemCost))
			break
		end
	end
	local boostSummary = (#activeBoostTags > 0) and (" • " .. table.concat(activeBoostTags, " ")) or ""
	boosterStatusLbl.Text = string.format(
		"🛸 Drones: %d/%d  •  🔨 Drill: %s (Req %s)  •  ⚔️ DPS: %s  •  %s%s",
		eqCount,
		maxSlots,
		PlanetConfig.FormatNumber(drillPower),
		PlanetConfig.FormatNumber(rates.CurrentZoneReqDrill or 1),
		PlanetConfig.FormatNumber(fleetDPS),
		nextStationText,
		boostSummary
	)

	rankTitleLbl.Text = string.format(
		"RANK %d // %s (%sx YIELD)%s",
		rankDef.Rank,
		string.upper(rankDef.Title),
		PlanetConfig.FormatNumber(rankDef.YieldMultiplier),
		ascTag
	)
	rankTitleLbl.TextColor3 = rankDef.BadgeColor

	if nextRankDef then
		local span = math.max(1, nextRankDef.MinValue - rankDef.MinValue)
		local prog = math.clamp((currentState.PlanetValueScore - rankDef.MinValue) / span, 0, 1)
		rankBarFill.Size = UDim2.new(prog, 0, 1, 0)
		rankBarText.Text = string.format(
			"Planet Value: %s / %s  ➔  Next: %s (%s)",
			PlanetConfig.FormatNumber(currentState.PlanetValueScore),
			PlanetConfig.FormatNumber(nextRankDef.MinValue),
			nextRankDef.Title,
			nextRankDef.RewardDesc
		)
	else
		rankBarFill.Size = UDim2.new(1, 0, 1, 0)
		rankBarText.Text = string.format("MAX PLANETARY RANK ACHIEVED (Value: %s)", PlanetConfig.FormatNumber(currentState.PlanetValueScore))
	end

	if rates.ActiveDistrictName and #rates.ActiveDistrictName > 0 then
		zoneTitleLbl.Text = string.format("HUB TERMINAL // %s • Press [E] to Access", rates.ActiveDistrictName)
		zoneTitleLbl.TextColor3 = Color3.fromRGB(255, 225, 95)
	else
		local zTier = rates.CurrentZoneTier or 1
		local zDef = PlanetConfig.DeepSpaceZones[zTier] or PlanetConfig.DeepSpaceZones[1]
		zoneTitleLbl.Text = string.format("%s • Click Asteroids/Enemies or Fly Close to Mine", rates.CurrentSectorName or zDef.Name)
		zoneTitleLbl.TextColor3 = zDef.ThemeColor
	end

	-- Update Guided Mission Card
	local mIdx = currentState.MissionIndex or 1
	local mDef = PlanetConfig.Missions[mIdx]
	if mDef then
		missionHeader.Text = string.format("DIRECTIVE %02d // %s", mDef.Id, string.upper(mDef.Title))
		missionDescLbl.Text = mDef.Description
		local curProg = getMissionProgressLocal(mDef.GoalType)
		local ratio = math.clamp(curProg / math.max(1, mDef.Target), 0, 1)
		missionBarFill.Size = UDim2.new(ratio, 0, 1, 0)
		missionBarText.Text = string.format("%s / %s", PlanetConfig.FormatNumber(curProg), PlanetConfig.FormatNumber(mDef.Target))
		missionRewardLbl.Text = "REWARD // " .. formatCost(mDef.Reward)
	else
		missionHeader.Text = "ALL DIRECTIVES COMPLETED"
		missionDescLbl.Text = "Unlock Deep-Space Station Warp Gates or Ascend your planet!"
		missionBarFill.Size = UDim2.new(1, 0, 1, 0)
		missionBarText.Text = "COMPLETE"
		missionRewardLbl.Text = "Ready for Planetary Ascension"
	end

	-- Update Deep-Space Stations, Ascension & Cosmic Shard Shop UI
	for _, st in ipairs(PlanetConfig.SpaceStations) do
		local ui = warpStationBtns[st.Id]
		if ui then
			local isUnlocked = (st.GemCost == 0) or (currentState.UnlockedStations and currentState.UnlockedStations[st.Id] == true)
			if isUnlocked then
				ui.Btn.Text = "🌀 WARP HERE"
				ui.Btn.BackgroundColor3 = st.Color
				ui.ReqLabel.Text = "✓ WARP GATE UNLOCKED & ACTIVE"
				ui.ReqLabel.TextColor3 = Color3.fromRGB(105, 245, 165)
			else
				ui.Btn.Text = string.format("🔓 UNLOCK (%s 💎)", PlanetConfig.FormatNumber(st.GemCost))
				local canUnlock = (currentState.Gems or 0) >= st.GemCost and drillPower >= (st.ReqDrill or 0)
				ui.Btn.BackgroundColor3 = canUnlock and Color3.fromRGB(45, 205, 115) or Color3.fromRGB(65, 58, 92)
				ui.ReqLabel.Text = string.format(
					"Requires 🔨 %s Drill Power  •  Unlock Cost: %s 💎 Gems",
					PlanetConfig.FormatNumber(st.ReqDrill or 0),
					PlanetConfig.FormatNumber(st.GemCost)
				)
				ui.ReqLabel.TextColor3 = canUnlock and Color3.fromRGB(255, 225, 95) or Color3.fromRGB(255, 115, 115)
			end
		end
	end

	local reqAscVal = math.floor(32000 * math.pow(4.2, ascCount))
	ascensionInfoLabel.Text = string.format(
		"Current Ascensions: %d (%sx Permanent All-Yield Multiplier) • 🪐 Cosmic Shards: %s\nNext Ascension Requires: %s Planet Value Score (Keep Gems, Stations & Drones!)",
		ascCount,
		PlanetConfig.FormatNumber(ascMult),
		PlanetConfig.FormatNumber(currentState.CosmicShards or 0),
		PlanetConfig.FormatNumber(reqAscVal)
	)

	for _, sUpg in ipairs(PlanetConfig.ShardUpgrades) do
		local ui = shardUpgBtns[sUpg.Id]
		if ui then
			local lvl = (currentState.ShardUpgrades and currentState.ShardUpgrades[sUpg.Id]) or 0
			ui.LvlLabel.Text = string.format("Lv. %d / %d", lvl, sUpg.MaxLevel)
			if lvl >= sUpg.MaxLevel then
				ui.Btn.Text = "✓ MAXED"
				ui.Btn.BackgroundColor3 = Color3.fromRGB(55, 68, 95)
			else
				local cost = math.floor(sUpg.BaseShardCost * math.pow(sUpg.CostScale, lvl))
				ui.Btn.Text = string.format("🪐 %d SHARDS", cost)
				ui.Btn.BackgroundColor3 = ((currentState.CosmicShards or 0) >= cost) and Color3.fromRGB(155, 60, 225) or Color3.fromRGB(65, 52, 85)
			end
		end
	end

	-- Update Drone Foundry Summary, Slot Upgrade Button, Vertical Rarity Cards & Spotlight Inspector
	if droneSummaryLabel then
		droneSummaryLabel.Text = string.format(
			"SLOTS: %d/%d  •  🔨 %s  •  ⚔️ %s",
			eqCount,
			maxSlots,
			PlanetConfig.FormatNumber(drillPower),
			PlanetConfig.FormatNumber(fleetDPS)
		)
	end
	if buyDroneSlotBtn then
		local slotLvl = currentState.DroneSlotLevel or 0
		local owned = currentState.OwnedGamepasses or {}
		local nextSlotDef = PlanetConfig.DroneSlotUpgrades[slotLvl + 1]
		if nextSlotDef then
			local canBuy = (currentState.Gems or 0) >= nextSlotDef.GemCost
			buyDroneSlotBtn.Text = string.format("+SLOT #%d (%s💎)", nextSlotDef.SlotNumber, PlanetConfig.FormatNumber(nextSlotDef.GemCost))
			buyDroneSlotBtn.BackgroundColor3 = canBuy and Color3.fromRGB(215, 62, 242) or Color3.fromRGB(55, 48, 82)
		else
			buyDroneSlotBtn.Text = "✓ FREE MAX (2/2)"
			buyDroneSlotBtn.BackgroundColor3 = Color3.fromRGB(45, 62, 88)
		end
		if robuxDroneSlotBtn then
			if not owned.DroneSlot3 and owned.ExtraDroneSlots ~= true then
				robuxDroneSlotBtn.Text = "🔑 SLOT #3 (249 R$)"
			elseif not owned.DroneSlot4 and owned.ExtraDroneSlots ~= true then
				robuxDroneSlotBtn.Text = "🔑 SLOT #4 (449 R$)"
			else
				robuxDroneSlotBtn.Text = "✓ 4/4 MAX SLOTS"
			end
		end
	end

	if droneInventoryGridFrame then
		local invSigParts = {
			tostring(maxSlots),
			tostring(selectedShowcaseItem.Uid or ""),
		}
		for _, entry in ipairs(ownedDrones) do
			table.insert(
				invSigParts,
				string.format("%s:%s:%s:%d:%s", tostring(entry.Uid), tostring(entry.Id), tostring(entry.Equipped), entry.Level or 1, tostring(entry.IsGolden))
			)
		end
		local invSig = table.concat(invSigParts, "|")
		if invSig ~= lastDroneInvUISignature then
			lastDroneInvUISignature = invSig
			for _, ch in ipairs(droneInventoryGridFrame:GetChildren()) do
				if ch:IsA("GuiButton") or ch:IsA("Frame") then
					ch:Destroy()
				end
			end

			local rarityGradients: { [string]: { Top: Color3, Bot: Color3 } } = {
				Common = { Top = Color3.fromRGB(122, 142, 168), Bot = Color3.fromRGB(76, 92, 116) },
				Uncommon = { Top = Color3.fromRGB(62, 212, 118), Bot = Color3.fromRGB(28, 142, 68) },
				Rare = { Top = Color3.fromRGB(58, 168, 245), Bot = Color3.fromRGB(28, 108, 198) },
				Epic = { Top = Color3.fromRGB(168, 72, 245), Bot = Color3.fromRGB(108, 32, 188) },
				Legendary = { Top = Color3.fromRGB(255, 205, 52), Bot = Color3.fromRGB(218, 138, 18) },
				Mythic = { Top = Color3.fromRGB(255, 68, 132), Bot = Color3.fromRGB(188, 22, 78) },
			}

			for _, entry in ipairs(ownedDrones) do
				local cDef = PlanetConfig.Companions[entry.Id]
				if cDef then
					local isGold = (entry.IsGolden == true) or (entry.Golden == true)
					local lvl = entry.Level or 1
					local stats = PlanetConfig.GetDroneStats(entry.Id, lvl, isGold)
					local rGrad = rarityGradients[cDef.Rarity] or rarityGradients.Common
					local isSelected = (selectedShowcaseItem.Kind == "Drone" and selectedShowcaseItem.Uid == entry.Uid)

					local dCard = Instance.new("TextButton")
					dCard.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					dCard.Text = ""
					dCard.AutoButtonColor = false
					dCard.Parent = droneInventoryGridFrame
					addCorner(dCard, 12)
					addBorderStroke(
						dCard,
						isSelected and Color3.fromRGB(108, 248, 56) or Color3.fromRGB(10, 14, 24),
						isSelected and 3.2 or 2.5
					)
					addGradient(dCard, rGrad.Top, rGrad.Bot, 90)

					-- Top-Left Corner Ribbon ("EQUIPPED" in Lime Green or "LV.X" in Red)
					local ribbon = Instance.new("TextLabel")
					ribbon.Size = UDim2.new(0, entry.Equipped and 68 or 48, 0, 20)
					ribbon.Position = UDim2.new(0, -2, 0, -2)
					ribbon.BackgroundColor3 = entry.Equipped and Color3.fromRGB(72, 225, 42) or Color3.fromRGB(238, 52, 48)
					ribbon.Text = entry.Equipped and "EQUIPPED" or ("LV." .. tostring(lvl))
					ribbon.TextColor3 = Color3.fromRGB(255, 255, 255)
					ribbon.Font = Enum.Font.GothamBlack
					ribbon.TextSize = 10
					ribbon.ZIndex = 4
					ribbon.Parent = dCard
					addCorner(ribbon, 6)
					addBorderStroke(ribbon, Color3.fromRGB(10, 14, 22), 2.0)
					addTextStroke(ribbon, 1.4)

					-- Live 3D Drone ViewportFrame inside Card
					local vp = Instance.new("ViewportFrame")
					vp.Size = UDim2.new(1, -12, 0, 78)
					vp.Position = UDim2.new(0, 6, 0, 16)
					vp.BackgroundTransparency = 1
					vp.Parent = dCard
					populateDroneViewport(vp, entry.Id, isGold, lvl)

					local dName = Instance.new("TextLabel")
					dName.Size = UDim2.new(1, -8, 0, 18)
					dName.Position = UDim2.new(0, 4, 1, -50)
					dName.BackgroundTransparency = 1
					dName.Text = (isGold and "★ " or "") .. cDef.Name
					dName.TextColor3 = Color3.fromRGB(255, 255, 255)
					dName.Font = Enum.Font.GothamBlack
					dName.TextSize = 11
					dName.TextTruncate = Enum.TextTruncate.AtEnd
					dName.Parent = dCard
					addTextStroke(dName, 1.6)

					-- Bottom Dark-Navy Stat Pill (Matches Price/Stat Pill in Screenshot!)
					local statPill = Instance.new("Frame")
					statPill.Size = UDim2.new(1, -12, 0, 24)
					statPill.Position = UDim2.new(0, 6, 1, -29)
					statPill.BackgroundColor3 = Color3.fromRGB(20, 28, 48)
					statPill.Parent = dCard
					addCorner(statPill, 7)
					addBorderStroke(statPill, Color3.fromRGB(8, 12, 22), 2.0)

					local statTxt = Instance.new("TextLabel")
					statTxt.Size = UDim2.new(1, -6, 1, 0)
					statTxt.Position = UDim2.new(0, 3, 0, 0)
					statTxt.BackgroundTransparency = 1
					statTxt.Text = string.format("🔨%s • ⚔️%s", PlanetConfig.FormatNumber(stats.DrillPower), PlanetConfig.FormatNumber(stats.Damage))
					statTxt.TextColor3 = Color3.fromRGB(115, 245, 175)
					statTxt.Font = Enum.Font.GothamBlack
					statTxt.TextSize = 10
					statTxt.TextTruncate = Enum.TextTruncate.AtEnd
					statTxt.Parent = statPill
					addTextStroke(statTxt, 1.3)

					local uidCopy = entry.Uid
					dCard.MouseButton1Click:Connect(function()
						playSFX(sfxClick, 0.30)
						if selectedShowcaseItem.Kind == "Drone" and selectedShowcaseItem.Uid == uidCopy then
							-- Clicking an already-selected drone card toggles equip immediately!
							CompanionActionEvent:FireServer("ToggleEquip", uidCopy)
						else
							selectedShowcaseItem = { Kind = "Drone", Id = entry.Id, Uid = uidCopy }
							lastDroneInvUISignature = ""
							refreshUI()
						end
					end)
				end
			end
		end
	end

	if updateDroneSpotlightPanel then
		updateDroneSpotlightPanel()
	end

	-- Update Playtime Gifts & Boosters UI
	local pSec = currentState.PlaytimeSeconds or 0
	for _, gDef in ipairs(PlanetConfig.PlaytimeRewards) do
		local ui = giftButtonsUI[gDef.Id]
		if ui then
			local claimed = currentState.ClaimedPlaytimeGifts
				and (currentState.ClaimedPlaytimeGifts[gDef.Id] == true or currentState.ClaimedPlaytimeGifts[tostring(gDef.Id)] == true)
			if claimed then
				ui.Btn.Text = "✓ CLAIMED"
				ui.Btn.BackgroundColor3 = Color3.fromRGB(48, 60, 82)
			elseif pSec >= gDef.TimeReq then
				ui.Btn.Text = "🎁 CLAIM"
				ui.Btn.BackgroundColor3 = Color3.fromRGB(40, 195, 110)
			else
				ui.Btn.Text = formatSecondsMMSS(gDef.TimeReq - pSec)
				ui.Btn.BackgroundColor3 = Color3.fromRGB(45, 125, 205)
			end
		end
	end

	for _, bDef in ipairs(PlanetConfig.Boosters) do
		local ui = boosterButtonsUI[bDef.Id]
		if ui then
			local rem = (currentState.ActiveBoosters and currentState.ActiveBoosters[bDef.Id]) or 0
			if rem > 0 then
				ui.TimerLbl.Text = "⚡ ACTIVE: " .. formatSecondsMMSS(rem) .. " remaining"
				ui.TimerLbl.TextColor3 = Color3.fromRGB(105, 245, 165)
			else
				ui.TimerLbl.Text = "Inactive (+15m per purchase)"
				ui.TimerLbl.TextColor3 = Color3.fromRGB(195, 210, 235)
			end
		end
	end

	-- Update Planet Upgrades Grid (Uses Upgrade Points)
	local upgPoints = currentState.UpgradePoints or 0
	for _, upg in ipairs(PlanetConfig.PlanetUpgrades) do
		local cardUI = upgradeCardsUI[upg.Id]
		if cardUI then
			local lvl = currentState.PlanetUpgrades[upg.Id] or 0
			cardUI.LevelLabel.Text = string.format("Lv. %d / %d", lvl, upg.MaxLevel)

			if lvl >= upg.MaxLevel then
				cardUI.CostLabel.Text = "MAX LEVEL REACHED"
				cardUI.BuyOneBtn.Text = "✓ MAXED OUT"
				cardUI.BuyMaxBtn.Text = "✓ MAX"
			else
				cardUI.CostLabel.Text = string.format("Cost: 1 Upgrade Point (Have: %d Pts)", upgPoints)
				cardUI.BuyOneBtn.Text = "UPGRADE (1 PT)"
				cardUI.BuyMaxBtn.Text = "⚡ BUY MAX"
			end
		end
	end

	-- Update Bottom 4 Equipped Drone Slots HUD (Slots 1-2 Free, 3-4 Gamepass)
	local equippedList = {}
	for _, entry in ipairs(ownedDrones) do
		if entry.Equipped then
			table.insert(equippedList, entry)
		end
	end
	local droneDmgMult = rates.DroneDamageMult or 1.0
	local slotSigParts = { tostring(droneDmgMult), tostring(maxSlots) }
	for slotIdx = 1, 4 do
		local entry = equippedList[slotIdx]
		if entry and slotIdx <= maxSlots then
			table.insert(
				slotSigParts,
				string.format("%d:%s:%s:%d:%s", slotIdx, tostring(entry.Uid), tostring(entry.Id), entry.Level or 1, tostring(entry.IsGolden))
			)
		else
			table.insert(slotSigParts, string.format("%d:%s", slotIdx, (slotIdx <= maxSlots) and "EMPTY" or "LOCKED"))
		end
	end
	local bottomSig = table.concat(slotSigParts, "|")
	if bottomSig ~= lastBottomSlotsSignature then
		lastBottomSlotsSignature = bottomSig
		for slotIdx = 1, 4 do
			local ui = bottomDroneSlotUIs[slotIdx]
			if ui then
				local isUnlocked = (slotIdx <= maxSlots)
				local entry = isUnlocked and equippedList[slotIdx] or nil
				if entry then
					local cDef = PlanetConfig.Companions[entry.Id]
					local isGold = (entry.IsGolden == true) or (entry.Golden == true)
					local lvl = entry.Level or 1
					local stats = PlanetConfig.GetDroneStats(entry.Id, lvl, isGold)
					local rInfo = cDef and PlanetConfig.DroneRarities[cDef.Rarity]
					local borderC = isGold and Color3.fromRGB(255, 215, 65) or ((rInfo and rInfo.Color) or (cDef and cDef.Color) or Color3.fromRGB(85, 225, 255))

					ui.Viewport.Visible = true
					ui.EmptyLabel.Visible = false
					ui.StatPill.Visible = true
					ui.Stroke.Color = borderC
					ui.Frame.BackgroundColor3 = Color3.fromRGB(28, 46, 86)
					ui.StatLabel.Text = string.format("Lv.%d • ⚔️%s", lvl, PlanetConfig.FormatNumber(math.floor(stats.Damage * droneDmgMult + 0.5)))
					populateDroneViewport(ui.Viewport, entry.Id, isGold, lvl)
				else
					ui.Viewport.Visible = false
					for _, ch in ipairs(ui.Viewport:GetChildren()) do
						ch:Destroy()
					end
					ui.EmptyLabel.Visible = true
					ui.StatPill.Visible = false
					if not isUnlocked then
						if slotIdx >= 3 then
							ui.EmptyLabel.Text = "🔒 PASS\nSLOT #" .. tostring(slotIdx)
							ui.EmptyLabel.TextColor3 = Color3.fromRGB(255, 215, 78)
							ui.Stroke.Color = Color3.fromRGB(215, 165, 42)
							ui.Frame.BackgroundColor3 = Color3.fromRGB(38, 28, 16)
						else
							ui.EmptyLabel.Text = "🔒 750💎\nSLOT #2"
							ui.EmptyLabel.TextColor3 = Color3.fromRGB(145, 225, 255)
							ui.Stroke.Color = Color3.fromRGB(58, 138, 195)
							ui.Frame.BackgroundColor3 = Color3.fromRGB(22, 34, 58)
						end
					else
						ui.EmptyLabel.Text = "EMPTY"
						ui.EmptyLabel.TextColor3 = Color3.fromRGB(110, 130, 168)
						ui.Stroke.Color = Color3.fromRGB(48, 66, 104)
						ui.Frame.BackgroundColor3 = Color3.fromRGB(20, 28, 52)
					end
				end
			end
		end
	end

	-- Update Planet HP Bar & [Q] 8-Stat Build Popup
	local upgPoints = currentState.UpgradePoints or 0
	if diepHUD.HPBarFill and diepHUD.HPBarText then
		local curHP = math.max(0, math.floor((currentState.HP or 120) + 0.5))
		local maxHP = math.max(1, math.floor((currentState.MaxHP or 120) + 0.5))
		local ratio = math.clamp(curHP / maxHP, 0, 1)
		diepHUD.HPBarFill.Size = UDim2.fromScale(ratio, 1)
		if currentState.ShieldActive then
			diepHUD.HPBarFill.BackgroundColor3 = Color3.fromRGB(75, 225, 255)
		elseif ratio > 0.55 then
			diepHUD.HPBarFill.BackgroundColor3 = Color3.fromRGB(68, 232, 138)
		elseif ratio > 0.25 then
			diepHUD.HPBarFill.BackgroundColor3 = Color3.fromRGB(255, 206, 58)
		else
			diepHUD.HPBarFill.BackgroundColor3 = Color3.fromRGB(255, 85, 85)
		end
		local statusTag = currentState.ShieldActive and " [SHIELD]" or (currentState.IsCloaked and " [CLOAKED]" or "")
		diepHUD.HPBarText.Text = string.format("HP: %s / %s%s", PlanetConfig.FormatNumber(curHP), PlanetConfig.FormatNumber(maxHP), statusTag)
	end

	qHeaderTitle.Text = string.format("⚔️ STAT BUILDS [Q] • %d PTS", upgPoints)
	qUpgradeToggleTab.Text = (upgPoints > 0) and string.format("⚔️ [Q] STATS (%d)", upgPoints) or "⚔️ [Q] STATS"

	for _, upg in ipairs(PlanetConfig.DiepStats or PlanetConfig.PlanetUpgrades) do
		local qUI = qSlotCardsUI[upg.Id]
		if qUI then
			local lvl = (currentState.PlanetUpgrades and currentState.PlanetUpgrades[upg.Id]) or 0
			local maxLv = upg.MaxLevel or 7
			qUI.LevelLabel.Text = string.format("%d/%d", lvl, maxLv)

			if qUI.Pips then
				for pIdx, pip in ipairs(qUI.Pips) do
					pip.BackgroundColor3 = (pIdx <= lvl) and (qUI.StatColor or Color3.fromRGB(85, 235, 255)) or Color3.fromRGB(22, 30, 46)
				end
			end

			if lvl >= maxLv then
				qUI.Button.Text = "✓"
				qUI.Button.BackgroundColor3 = Color3.fromRGB(64, 82, 102)
				qUI.Button.TextColor3 = Color3.fromRGB(205, 220, 238)
			elseif upgPoints >= 1 then
				qUI.Button.Text = "+"
				qUI.Button.BackgroundColor3 = qUI.StatColor or Color3.fromRGB(47, 212, 168)
				qUI.Button.TextColor3 = Color3.fromRGB(16, 22, 34)
			else
				qUI.Button.Text = "+"
				qUI.Button.BackgroundColor3 = Color3.fromRGB(54, 68, 86)
				qUI.Button.TextColor3 = Color3.fromRGB(160, 178, 200)
			end
		end
	end

	-- Update Sticky Bomb Detonate HUD Button (Space Arena Only)
	local bombCount = currentState.InSpaceArena and math.max(currentState.StickyBombCount or 0, countLocalStickyBombs()) or 0
	if bombCount > 0 then
		detonateBombsBtn.Visible = true
		local comboPct = math.min(120, (bombCount - 1) * 8)
		detonateBombsBtn.Text = (comboPct > 0)
			and string.format("💥 DETONATE [R] (%d BOMBS • +%d%%)", bombCount, comboPct)
			or string.format("💥 DETONATE [R] (%d BOMB)", bombCount)
	else
		detonateBombsBtn.Visible = false
	end

	-- Update 3-Tier Diep.io Class Tree Tab (`dronePathCardsUI`)
	do
		local unlockTier1Lv = (PlanetConfig.DronePathUnlockLevels and PlanetConfig.DronePathUnlockLevels.Tier1) or 5
		local ownedClasses: { [string]: boolean } = {}
		local canEvolveTo: { [string]: boolean } = {}
		for _, entry in ipairs(ownedDrones) do
			ownedClasses[entry.Id] = true
			local nextList = PlanetConfig.GetDroneEvolutionChoices(entry.Id, playerLvl)
			for _, nxtId in ipairs(nextList) do
				canEvolveTo[nxtId] = true
			end
		end

		local pathClassId = currentState.DronePathClassId or "BasicDrone"
		local pathDef = PlanetConfig.Companions[pathClassId] or PlanetConfig.Companions.BasicDrone
		if dronePathHeaderLbl then
			dronePathHeaderLbl.Text = string.format(
				"🧬 DIEP.IO DRONE TREE: %s (%s) • LV.%d  •  T1 @ Lv.5  •  T2 @ Lv.15  •  T3 @ Lv.30",
				string.upper(pathDef.Name),
				pathDef.RoleTag or "STARTER",
				playerLvl
			)
		end

		for cId, pUI in pairs(dronePathCardsUI) do
			local cDef = PlanetConfig.Companions[cId]
			if cDef then
				local reqLv = cDef.UnlockLevel or unlockTier1Lv
				local unlocked = playerLvl >= reqLv
				if not unlocked then
					pUI.EvolveBtn.Text = "🔒 REACH LV." .. tostring(reqLv)
					pUI.EvolveBtn.BackgroundColor3 = Color3.fromRGB(52, 60, 88)
					pUI.EvolveBtn.TextColor3 = Color3.fromRGB(220, 232, 248)
				elseif canEvolveTo[cId] then
					pUI.EvolveBtn.Text = "🧬 EVOLVE NOW!"
					pUI.EvolveBtn.BackgroundColor3 = Color3.fromRGB(78, 228, 52)
					pUI.EvolveBtn.TextColor3 = Color3.fromRGB(16, 28, 14)
				elseif pathClassId == cId or ownedClasses[cId] then
					pUI.EvolveBtn.Text = "✓ ACTIVE IN FLEET"
					pUI.EvolveBtn.BackgroundColor3 = Color3.fromRGB(48, 165, 195)
					pUI.EvolveBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
				else
					local pName = (cDef.ParentId and PlanetConfig.Companions[cDef.ParentId] and PlanetConfig.Companions[cDef.ParentId].Name) or "Previous"
					pUI.EvolveBtn.Text = "EVOLVE " .. string.upper(pName) .. " FIRST"
					pUI.EvolveBtn.BackgroundColor3 = Color3.fromRGB(48, 58, 92)
					pUI.EvolveBtn.TextColor3 = Color3.fromRGB(190, 208, 235)
				end
			end
		end
	end

	-- Update Top-Center Live Diep.io Evolution Banner, Contracts, Mastery & Tutorial HUD
	if updateDiepEvoBanner then
		updateDiepEvoBanner()
	end
	if diepHUD.RefreshContractsAndMastery then
		diepHUD.RefreshContractsAndMastery()
	end
	if diepHUD.RefreshDailyAndStore then
		diepHUD.RefreshDailyAndStore()
	end
	if diepHUD.RefreshProgressionHUD then
		diepHUD.RefreshProgressionHUD()
	end
end

updateDiepEvoBanner = function()
	local playerLvl = currentState.Level or 1
	local evoCandidate: any = nil
	local choices: { string } = {}
	for _, entry in ipairs(currentState.Companions or {}) do
		if entry.Equipped then
			local list = PlanetConfig.GetDroneEvolutionChoices(entry.Id, playerLvl)
			if #list > 0 then
				evoCandidate = entry
				choices = list
				break
			end
		end
	end

	if (#choices == 0) or is2DMenuActive() or modalFrame.Visible or (not currentState.InSpaceArena) then
		diepEvoPanel.Visible = false
		diepToggleBtn.Visible = false
		return
	end

	local candDef = PlanetConfig.Companions[evoCandidate.Id]
	local candName = candDef and candDef.Name or "Drone"

	if isDiepBannerMinimized then
		diepEvoPanel.Visible = false
		diepToggleBtn.Visible = true
		diepToggleBtn.Text = string.format("🧬 %s UPGRADE READY! (%d)", string.upper(candName), #choices)
		return
	end

	diepToggleBtn.Visible = false
	diepEvoPanel.Visible = true
	local candUid = tostring(evoCandidate.Uid)
	local sig = candUid .. ":" .. tostring(evoCandidate.Id) .. ":" .. table.concat(choices, ",")
	if sig == lastDiepSig then
		return
	end
	lastDiepSig = sig

	for _, ch in ipairs(diepCardsRow:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end

	local cardWidth = math.clamp(math.floor(590 / math.max(1, #choices)) - 8, 110, 240)
	diepEvoPanel.Size = UDim2.new(0, math.max(360, (#choices * (cardWidth + 8)) + 22), 0, 142)

	for _, nextId in ipairs(choices) do
		local cDef = PlanetConfig.Companions[nextId]
		if cDef then
			local cardBtn = Instance.new("TextButton")
			cardBtn.Size = UDim2.new(0, cardWidth, 1, -4)
			cardBtn.BackgroundColor3 = Color3.fromRGB(16, 26, 54)
			cardBtn.Text = ""
			cardBtn.AutoButtonColor = false
			cardBtn.ZIndex = 9
			cardBtn.Parent = diepCardsRow
			addCorner(cardBtn, 10)
			addBorderStroke(cardBtn, cDef.Color, 2.2)

			local vp = Instance.new("ViewportFrame")
			vp.Size = UDim2.new(1, -12, 0, 58)
			vp.Position = UDim2.new(0, 6, 0, 4)
			vp.BackgroundTransparency = 1
			vp.ZIndex = 10
			vp.Parent = cardBtn
			populateDroneViewport(vp, nextId, false, 1)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(1, -8, 0, 18)
			nameLbl.Position = UDim2.new(0, 4, 0, 64)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Text = cDef.Icon .. " " .. cDef.Name
			nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
			nameLbl.Font = Enum.Font.GothamBlack
			nameLbl.TextSize = 11
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nameLbl.ZIndex = 10
			nameLbl.Parent = cardBtn
			addTextStroke(nameLbl, 1.4)

			local roleLbl = Instance.new("TextLabel")
			roleLbl.Size = UDim2.new(1, -8, 0, 16)
			roleLbl.Position = UDim2.new(0, 4, 0, 82)
			roleLbl.BackgroundTransparency = 1
			roleLbl.Text = cDef.RoleTag or ""
			roleLbl.TextColor3 = cDef.Color
			roleLbl.Font = Enum.Font.GothamBlack
			roleLbl.TextSize = 9
			roleLbl.TextTruncate = Enum.TextTruncate.AtEnd
			roleLbl.ZIndex = 10
			roleLbl.Parent = cardBtn

			local idCopy = nextId
			local uidCopy = candUid
			cardBtn.MouseButton1Click:Connect(function()
				playSFX(sfxEvolve, 0.45)
				EvolveDronePathEvent:FireServer(idCopy, uidCopy)
			end)
		end
	end
end

-- ============================================================================
-- 11. 3D CAMERA, FLIGHT CONTROLS, CLICK-TO-TARGET DRONES & STATION DETECTOR
-- ============================================================================
;(function()
UserInputService.MouseBehavior = Enum.MouseBehavior.Default
local camCtrl = {
	Yaw = 0,
	Pitch = -0.18,
	Dist = 92,
	TargetYaw = 0,
	TargetPitch = -0.18,
	TargetDist = 92,
	FocusPos = Vector3.new(0, 48, 480),
	NextCometAt = 4.0,
	CreatorYaw = 0.35,
	CreatorPitch = -0.15,
	CreatorZoom = 56,
	RightDown = false,
	LeftDown = false,
	LastSideDir = Vector3.new(1, 0, 0),
	OrbitClock = 0,
}

local moveKeys = {
	W = false,
	A = false,
	S = false,
	D = false,
	E = false,
	Q = false,
	Space = false,
	LeftShift = false,
	LeftControl = false,
}

function diepHUD.ResetCameraAndControls()
	camCtrl.LeftDown = false
	camCtrl.RightDown = false
	camCtrl.TargetYaw = camCtrl.Yaw
	camCtrl.TargetPitch = camCtrl.Pitch
	camCtrl.TargetDist = camCtrl.Dist
	camCtrl.FocusPos = localPlanetPos
	diepHUD.RecoilVel = Vector3.zero
	for k, _ in pairs(moveKeys) do
		moveKeys[k] = false
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
end

local function buildAimExcludeList(): { Instance }
	local excludeList: { Instance } = { clientStarsFolder, beamFXFolder, stickyBombsFolder }
	if localActivePlanetModel then
		table.insert(excludeList, localActivePlanetModel)
	end
	for _, dInfo in ipairs(activeDroneModels) do
		if dInfo.Model then
			table.insert(excludeList, dInfo.Model)
		end
	end
	return excludeList
end

local function handleHubFoundryClick(screenPos: Vector2): boolean
	if not camera or is2DMenuActive() or modalFrame.Visible then
		return false
	end
	local unitRay = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	local rParams = RaycastParams.new()
	rParams.FilterType = Enum.RaycastFilterType.Exclude
	rParams.FilterDescendantsInstances = buildAimExcludeList()

	local hit = Workspace:Raycast(unitRay.Origin, unitRay.Direction * 650, rParams)
	if not hit or not hit.Instance then
		return false
	end

	local inst: Instance? = hit.Instance
	while inst and inst ~= Workspace do
		if inst.Name == "OrbitalDroneFoundry" or inst:GetAttribute("PodId") ~= nil or inst:GetAttribute("DronePodId") ~= nil then
			local clickedPodId = inst:GetAttribute("PodId") or inst:GetAttribute("DronePodId")
			if type(clickedPodId) == "string" and #clickedPodId > 0 then
				selectedShowcaseItem = { Kind = "Pod", Id = clickedPodId, Uid = nil }
				if updateDroneSpotlightPanel then
					updateDroneSpotlightPanel()
				end
			end
			playSFX(sfxClick, 0.32)
			toggleTab("Drones", "DRONE SHOP")
			return true
		end
		inst = inst.Parent
	end
	return false
end

local function getMaxFleetRange(): number
	local maxR = 260
	for _, dInfo in ipairs(activeDroneModels) do
		local r = (dInfo.Stats and dInfo.Stats.Range) or 260
		if r > maxR then
			maxR = r
		end
	end
	return maxR
end

local function getMouseAimData(camRot: CFrame): (Model?, Vector3, Vector3)
	if not camera then
		return nil, localPlanetPos + camCtrl.LastSideDir * 80, camCtrl.LastSideDir
	end
	local maxRange = getMaxFleetRange()
	local mPos = UserInputService.TouchEnabled
		and (camera.ViewportSize * 0.5)
		or UserInputService:GetMouseLocation()
	local unitRay = camera:ViewportPointToRay(mPos.X, mPos.Y)
	local camLook = camRot.LookVector
	local denom = unitRay.Direction:Dot(camLook)
	local tPlane = (math.abs(denom) > 0.05) and ((localPlanetPos - unitRay.Origin):Dot(camLook) / denom) or 100
	local planePoint = unitRay.Origin + unitRay.Direction * math.max(10, tPlane)
	local sideOffset = planePoint - localPlanetPos
	if sideOffset.Magnitude > 0.5 then
		camCtrl.LastSideDir = sideOffset.Unit
	end

	local rParams = RaycastParams.new()
	rParams.FilterType = Enum.RaycastFilterType.Exclude
	rParams.FilterDescendantsInstances = buildAimExcludeList()

	local hit = Workspace:Raycast(unitRay.Origin, unitRay.Direction * (maxRange + 140), rParams)
	local aimWorldPos = (hit and hit.Position) or (unitRay.Origin + unitRay.Direction * math.clamp(tPlane + 55, 70, math.min(maxRange, 420)))
	local aimedTarget: Model? = nil

	if hit and hit.Instance then
		local inst: Instance? = hit.Instance
		while inst and inst ~= Workspace do
			if inst:IsA("Model") and (inst:GetAttribute("IsSpaceCollectible") == true or inst:GetAttribute("NodeType") ~= nil or inst:GetAttribute("OwnerUserId") ~= nil or inst:GetAttribute("IsWorldBoss") == true or inst:GetAttribute("IsBossPylon") == true) then
				if inst:GetAttribute("OwnerUserId") ~= localPlayer.UserId then
					local mySq = (type(diepHUD.SocialState) == "table" and tostring(diepHUD.SocialState.SquadId or "")) or ""
					local tgtSq = tostring(inst:GetAttribute("SquadId") or "")
					local isAlly = (mySq ~= "" and tgtSq ~= "" and tgtSq == mySq)
					local hp = (inst:GetAttribute("HP") :: number?) or 1
					if (not isAlly) and inst:GetAttribute("Available") ~= false and hp > 0 then
						aimedTarget = inst
					end
				end
				break
			end
			inst = inst.Parent
		end
	end

	if not aimedTarget then
		local env = Workspace:FindFirstChild("CosmicEnvironment")
		local nodes = env and env:FindFirstChild("CosmicResourceNodes")
		if nodes then
			local bestD = 26
			for _, chunk in ipairs(nodes:GetChildren()) do
				if chunk:IsA("Model") then
					for _, ch in ipairs(chunk:GetChildren()) do
						if ch:IsA("Model") and ch:GetAttribute("Available") ~= false and ((ch:GetAttribute("HP") :: number?) or 0) > 0 then
							local d = (ch:GetPivot().Position - aimWorldPos).Magnitude
							if d < bestD and (ch:GetPivot().Position - localPlanetPos).Magnitude <= maxRange then
								bestD = d
								aimedTarget = ch
							end
						end
					end
				end
			end
		end
	end

	return aimedTarget, aimWorldPos, camCtrl.LastSideDir
end

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		if currentState.InSpaceArena or is2DMenuActive() then
			camCtrl.RightDown = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not gameProcessed then
		if currentState.InSpaceArena and (not is2DMenuActive()) and (not modalFrame.Visible) then
			if not handleHubFoundryClick(Vector2.new(input.Position.X, input.Position.Y)) then
				camCtrl.LeftDown = true
				local odMult = (currentState.OverdriveActive == true) and 1.45 or 1.0
				for _, dInfo in ipairs(activeDroneModels) do
					local reloadLvl = (currentState.PlanetUpgrades and currentState.PlanetUpgrades.DroneReloadSpeed) or 0
					local effCd = math.max(0.05, ((dInfo.Stats and dInfo.Stats.FireCooldown) or 0.45) / ((1 + reloadLvl * 0.14) * odMult))
					dInfo.FireTimer = effCd
				end
			end
		end
	end
	if gameProcessed then
		return
	end
	local kc = input.KeyCode
	if kc == Enum.KeyCode.W then
		moveKeys.W = true
	elseif kc == Enum.KeyCode.S then
		moveKeys.S = true
	elseif kc == Enum.KeyCode.A then
		moveKeys.A = true
	elseif kc == Enum.KeyCode.D then
		moveKeys.D = true
	elseif kc == Enum.KeyCode.Space then
		moveKeys.Space = true
	elseif kc == Enum.KeyCode.Q then
		if not is2DMenuActive() then
			toggleQUpgradePopup()
		end
	elseif kc == Enum.KeyCode.R then
		if currentState.InSpaceArena and (not is2DMenuActive()) then
			diepHUD.PlayKenneySFX("explosionCrunch_000.ogg", 0.45, 1.0)
			DetonateStickyBombsEvent:FireServer()
		end
	elseif kc == Enum.KeyCode.LeftControl then
		moveKeys.Q = true
	elseif kc == Enum.KeyCode.LeftShift then
		moveKeys.LeftShift = true
	elseif kc == Enum.KeyCode.E then
		if currentState.InSpaceArena and (not is2DMenuActive()) and (not modalFrame.Visible) then
			diepHUD.AutoFireEnabled = not (diepHUD.AutoFireEnabled == true)
			if diepHUD.UpdateAutoFireVisual then
				diepHUD.UpdateAutoFireVisual()
			end
			playSFX(sfxClick, 0.25)
			showToast(
				diepHUD.AutoFireEnabled and "🎯 AUTO-FIRE ON [E]" or "🎯 AUTO-FIRE OFF [E]",
				diepHUD.AutoFireEnabled and Color3.fromRGB(255, 222, 90) or Color3.fromRGB(165, 210, 245)
			)
		end
	elseif kc == Enum.KeyCode.V then
		if currentState.InSpaceArena and (not is2DMenuActive()) and (not modalFrame.Visible) then
			diepHUD.ActivateOverdrive:FireServer()
		end
	elseif kc == Enum.KeyCode.F then
		if (not is2DMenuActive()) and (nearestHubMachineId or nearestSpaceStationId) then
			triggerNearestMachineUI()
		end
	elseif isQUpgradeOpen and (not is2DMenuActive()) then
		local numKeyMap: { [Enum.KeyCode]: number } = {
			[Enum.KeyCode.One] = 1,
			[Enum.KeyCode.Two] = 2,
			[Enum.KeyCode.Three] = 3,
			[Enum.KeyCode.Four] = 4,
			[Enum.KeyCode.Five] = 5,
			[Enum.KeyCode.Six] = 6,
			[Enum.KeyCode.Seven] = 7,
			[Enum.KeyCode.Eight] = 8,
		}
		local idx = numKeyMap[kc]
		if idx and PlanetConfig.DiepStats and PlanetConfig.DiepStats[idx] then
			playSFX(sfxUpgrade, 0.35)
			UpgradePlanetValueEvent:FireServer(PlanetConfig.DiepStats[idx].Id, false)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		camCtrl.RightDown = false
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		camCtrl.LeftDown = false
	end
	local kc = input.KeyCode
	if kc == Enum.KeyCode.W then
		moveKeys.W = false
	elseif kc == Enum.KeyCode.S then
		moveKeys.S = false
	elseif kc == Enum.KeyCode.A then
		moveKeys.A = false
	elseif kc == Enum.KeyCode.D then
		moveKeys.D = false
	elseif kc == Enum.KeyCode.Space then
		moveKeys.Space = false
	elseif kc == Enum.KeyCode.LeftControl then
		moveKeys.Q = false
	elseif kc == Enum.KeyCode.LeftShift then
		moveKeys.LeftShift = false
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseMovement and camCtrl.RightDown then
		if is2DMenuActive() then
			camCtrl.CreatorYaw -= input.Delta.X * 0.005
			camCtrl.CreatorPitch = math.clamp(camCtrl.CreatorPitch - input.Delta.Y * 0.005, -1.1, 1.1)
		elseif currentState.InSpaceArena then
			camCtrl.TargetYaw -= input.Delta.X * 0.0042
			camCtrl.TargetPitch = math.clamp(camCtrl.TargetPitch - input.Delta.Y * 0.0042, -1.25, 1.25)
		end
	elseif input.UserInputType == Enum.UserInputType.Touch and not gameProcessed and currentState.InSpaceArena and UserInputService.TouchEnabled then
		if input ~= mobileControlsState.StickTouch then
			local cam = Workspace.CurrentCamera
			local halfX = cam and (cam.ViewportSize.X * 0.5) or 350
			if input == mobileControlsState.CamTouch or input.Position.X >= halfX then
				mobileControlsState.CamTouch = input
				camCtrl.TargetYaw -= input.Delta.X * 0.0065
				camCtrl.TargetPitch = math.clamp(camCtrl.TargetPitch - input.Delta.Y * 0.0065, -1.25, 1.25)
			end
		end
	elseif input.UserInputType == Enum.UserInputType.MouseWheel and not gameProcessed then
		if is2DMenuActive() then
			camCtrl.CreatorZoom = math.clamp(camCtrl.CreatorZoom - input.Position.Z * 5, 34, 95)
		elseif currentState.InSpaceArena then
			camCtrl.TargetDist = math.clamp(camCtrl.TargetDist - input.Position.Z * 10, 48, 280)
		end
	end
end)

-- 60 FPS Grow-a-Planet Moon, Cloud, Dust Ring & Distant Shooting Star Animator
diepHUD.AnimateCelestialOrbits = function(planetModel: Model?, tNow: number)
	if not planetModel or not planetModel.Parent then
		return
	end
	local centerPos = planetModel:GetPivot().Position
	for _, ch in ipairs(planetModel:GetChildren()) do
		if ch:IsA("Model") then
			if string.sub(ch.Name, 1, 13) == "OrbitingMoon_" then
				local r = tonumber(ch:GetAttribute("MoonRadius")) or 36
				local tilt = tonumber(ch:GetAttribute("MoonTilt")) or 0.14
				local spd = tonumber(ch:GetAttribute("MoonSpeed")) or 0.35
				local phase = tonumber(ch:GetAttribute("MoonPhase")) or 0
				local a = phase + tNow * spd
				local mPos = centerPos + Vector3.new(math.cos(a) * r, math.sin(a) * r * tilt, math.sin(a) * r)
				ch:PivotTo(CFrame.new(mPos) * CFrame.Angles(0, a * 0.6, 0))
			elseif ch.Name == "OrbitingClouds" or ch.Name == "OrbitalDustRing" then
				local spd = tonumber(ch:GetAttribute("OrbSpeed")) or 0.12
				ch:PivotTo(CFrame.new(centerPos) * CFrame.Angles(0, tNow * spd, math.rad(6)))
			end
		end
	end
end

diepHUD.SpawnDistantComet = function(anchorPos: Vector3)
	local startOff = Vector3.new(math.random(-650, 650), math.random(220, 460), math.random(-650, 650))
	local startPos = anchorPos + startOff
	local dir = Vector3.new(math.random(-10, 10), -math.random(3, 6), math.random(-10, 10)).Unit
	local endPos = startPos + dir * 920

	local comet = Instance.new("Part")
	comet.Name = "DistantShootingStar"
	comet.Shape = Enum.PartType.Ball
	comet.Size = Vector3.new(3.2, 3.2, 3.2)
	comet.Color = Color3.fromRGB(235, 248, 255)
	comet.Material = Enum.Material.Neon
	comet.Anchored = true
	comet.CanCollide = false
	comet.CastShadow = false
	comet.CFrame = CFrame.new(startPos)
	comet.Parent = beamFXFolder

	local a0 = Instance.new("Attachment", comet)
	a0.Position = Vector3.new(0, 0.9, 0)
	local a1 = Instance.new("Attachment", comet)
	a1.Position = Vector3.new(0, -0.9, 0)
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.85
	trail.LightEmission = 1
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 248, 210), Color3.fromRGB(85, 210, 255))
	trail.Transparency = NumberSequence.new(0.05, 1)
	trail.Parent = comet

	TweenService:Create(comet, TweenInfo.new(2.0, Enum.EasingStyle.Linear), { CFrame = CFrame.new(endPos) }):Play()
	task.delay(2.6, function()
		if comet and comet.Parent then
			comet:Destroy()
		end
	end)
end

-- Ambient Serene Cosmic Sky Phenomena (Zero audio spam, non-overstimulating, camera-biased forward upper arc!)
local COSMIC_EVENT_KINDS = { "MeteorShower", "GrandComet", "DistantSupernova", "CosmicAurora", "StardustRiver" }
local lastCosmicEventKind = ""

local function getSkyFrameBasis(): (Vector3, Vector3)
	local cam = Workspace.CurrentCamera
	local fwd = (cam and cam.CFrame.LookVector) or Vector3.new(0, 0, -1)
	local flatFwd = Vector3.new(fwd.X, 0, fwd.Z)
	if flatFwd.Magnitude < 0.05 then
		flatFwd = Vector3.new(0, 0, -1)
	else
		flatFwd = flatFwd.Unit
	end
	local right = flatFwd:Cross(Vector3.yAxis)
	if right.Magnitude < 0.05 then
		right = Vector3.xAxis
	else
		right = right.Unit
	end
	return flatFwd, right
end

local function makeSkyAnchor(name: string, pos: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(1, 1, 1)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.CFrame = CFrame.new(pos)
	p.Parent = beamFXFolder
	return p
end

diepHUD.TriggerCosmicSkyEvent = function(anchorPos: Vector3, forcedKind: string?)
	local kind = forcedKind
	if not kind or kind == "" then
		local candidates: { string } = {}
		for _, k in ipairs(COSMIC_EVENT_KINDS) do
			if k ~= lastCosmicEventKind then
				table.insert(candidates, k)
			end
		end
		kind = candidates[math.random(1, #candidates)]
	end
	lastCosmicEventKind = kind
	local flatFwd, right = getSkyFrameBasis()

	if kind == "MeteorShower" then
		if diepHUD.ShowCosmicWhisper then
			diepHUD.ShowCosmicWhisper("✨ Celestial Meteor Shower", Color3.fromRGB(165, 224, 255))
		end
		local palettes = {
			{ Color3.fromRGB(250, 252, 255), Color3.fromRGB(145, 215, 255) },
			{ Color3.fromRGB(255, 244, 214), Color3.fromRGB(255, 198, 128) },
			{ Color3.fromRGB(220, 246, 255), Color3.fromRGB(110, 198, 255) },
		}
		local showerDir = (right * 0.86 + Vector3.new(0, -0.44, 0) + flatFwd * 0.24).Unit
		for i = 1, 15 do
			local delaySec = (i - 1) * (0.45 + math.random() * 0.35)
			task.delay(delaySec, function()
				local dist = math.random(520, 920)
				local lateral = math.random(-560, 560)
				local elev = math.random(170, 420)
				local startPos = anchorPos + flatFwd * dist + right * lateral + Vector3.new(0, elev, 0)
				local travelLen = math.random(760, 1080)
				local dur = 1.6 + math.random() * 0.9
				local pal = palettes[math.random(1, #palettes)]

				local m = Instance.new("Part")
				m.Name = "SkyMeteor_" .. i
				m.Shape = Enum.PartType.Ball
				local sz = 2.0 + math.random() * 2.0
				m.Size = Vector3.new(sz, sz, sz)
				m.Color = pal[1]
				m.Material = Enum.Material.Neon
				m.Anchored = true
				m.CanCollide = false
				m.CastShadow = false
				m.CFrame = CFrame.new(startPos)
				m.Parent = beamFXFolder

				local a0 = Instance.new("Attachment", m)
				a0.Position = Vector3.new(0, sz * 0.45, 0)
				local a1 = Instance.new("Attachment", m)
				a1.Position = Vector3.new(0, -sz * 0.45, 0)
				local tr = Instance.new("Trail")
				tr.Attachment0 = a0
				tr.Attachment1 = a1
				tr.Lifetime = 1.15
				tr.LightEmission = 1
				tr.FaceCamera = true
				tr.Color = ColorSequence.new(pal[1], pal[2])
				tr.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.08),
					NumberSequenceKeypoint.new(0.45, 0.35),
					NumberSequenceKeypoint.new(1, 1),
				})
				tr.WidthScale = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1.0),
					NumberSequenceKeypoint.new(1, 0.05),
				})
				tr.Parent = m

				local pe = Instance.new("ParticleEmitter")
				pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
				pe.Color = ColorSequence.new(pal[1], pal[2])
				pe.LightEmission = 1
				pe.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, sz * 0.9),
					NumberSequenceKeypoint.new(1, 0),
				})
				pe.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.25),
					NumberSequenceKeypoint.new(1, 1),
				})
				pe.Speed = NumberRange.new(2, 8)
				pe.Lifetime = NumberRange.new(0.45, 0.9)
				pe.Rate = 18
				pe.Parent = m

				TweenService:Create(m, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.new(startPos + showerDir * travelLen) }):Play()
				task.delay(dur + 0.1, function()
					if pe and pe.Parent then
						pe.Enabled = false
					end
				end)
				task.delay(dur + 1.4, function()
					if m and m.Parent then
						m:Destroy()
					end
				end)
			end)
		end

	elseif kind == "GrandComet" then
		if diepHUD.ShowCosmicWhisper then
			diepHUD.ShowCosmicWhisper("☄️ Passing Comet", Color3.fromRGB(115, 228, 255))
		end
		local sideSign = (math.random(1, 2) == 1) and 1 or -1
		local fwdDist = math.random(750, 1050)
		local startPos = anchorPos + flatFwd * fwdDist - right * (960 * sideSign) + Vector3.new(0, math.random(210, 340), 0)
		local endPos = anchorPos + flatFwd * (fwdDist + 160) + right * (980 * sideSign) + Vector3.new(0, math.random(60, 180), 0)
		local dur = 18.0

		local nuc = Instance.new("Part")
		nuc.Name = "GrandCometNucleus"
		nuc.Shape = Enum.PartType.Ball
		nuc.Size = Vector3.new(9, 9, 9)
		nuc.Color = Color3.fromRGB(235, 250, 255)
		nuc.Material = Enum.Material.Neon
		nuc.Anchored = true
		nuc.CanCollide = false
		nuc.CastShadow = false
		nuc.CFrame = CFrame.new(startPos)
		nuc.Parent = beamFXFolder

		-- Feathered Coma Halo + Subtle Horizontal Glint
		local comaBB = Instance.new("BillboardGui")
		comaBB.Size = UDim2.new(96, 0, 96, 0)
		comaBB.AlwaysOnTop = false
		comaBB.LightInfluence = 0
		comaBB.MaxDistance = 12000
		comaBB.Adornee = nuc
		comaBB.Parent = nuc

		local comaImg = Instance.new("ImageLabel")
		comaImg.Size = UDim2.fromScale(1, 1)
		comaImg.BackgroundTransparency = 1
		comaImg.Image = "rbxasset://textures/particles/sparkles_main.dds"
		comaImg.ImageColor3 = Color3.fromRGB(145, 232, 255)
		comaImg.ImageTransparency = 0.25
		comaImg.Parent = comaBB

		local glintBB = Instance.new("BillboardGui")
		glintBB.Size = UDim2.new(135, 0, 7, 0)
		glintBB.AlwaysOnTop = false
		glintBB.LightInfluence = 0
		glintBB.MaxDistance = 12000
		glintBB.Adornee = nuc
		glintBB.Parent = nuc

		local glintBar = Instance.new("Frame")
		glintBar.Size = UDim2.fromScale(1, 0.55)
		glintBar.AnchorPoint = Vector2.new(0.5, 0.5)
		glintBar.Position = UDim2.fromScale(0.5, 0.5)
		glintBar.BorderSizePixel = 0
		glintBar.BackgroundColor3 = Color3.fromRGB(220, 248, 255)
		glintBar.Parent = glintBB
		local gGrad = Instance.new("UIGradient")
		gGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.32, 0.72),
			NumberSequenceKeypoint.new(0.5, 0.22),
			NumberSequenceKeypoint.new(0.68, 0.72),
			NumberSequenceKeypoint.new(1, 1),
		})
		gGrad.Parent = glintBar

		-- Straight Electric-Cyan Ion Tail
		local ia0 = Instance.new("Attachment", nuc)
		ia0.Position = Vector3.new(0, 4.2, 0)
		local ia1 = Instance.new("Attachment", nuc)
		ia1.Position = Vector3.new(0, -4.2, 0)
		local ionTrail = Instance.new("Trail")
		ionTrail.Attachment0 = ia0
		ionTrail.Attachment1 = ia1
		ionTrail.Lifetime = 2.8
		ionTrail.LightEmission = 1
		ionTrail.FaceCamera = true
		ionTrail.Color = ColorSequence.new(Color3.fromRGB(165, 242, 255), Color3.fromRGB(58, 165, 255))
		ionTrail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14),
			NumberSequenceKeypoint.new(0.55, 0.48),
			NumberSequenceKeypoint.new(1, 1),
		})
		ionTrail.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(1, 0.18),
		})
		ionTrail.Parent = nuc

		-- Soft Silver-Gold Dust Tail
		local dust = Instance.new("ParticleEmitter")
		dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
		dust.Color = ColorSequence.new(Color3.fromRGB(240, 236, 224), Color3.fromRGB(185, 214, 245))
		dust.LightEmission = 0.65
		dust.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 10),
			NumberSequenceKeypoint.new(0.5, 24),
			NumberSequenceKeypoint.new(1, 36),
		})
		dust.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.62),
			NumberSequenceKeypoint.new(0.6, 0.84),
			NumberSequenceKeypoint.new(1, 1),
		})
		dust.Speed = NumberRange.new(2, 7)
		dust.SpreadAngle = Vector2.new(18, 18)
		dust.Lifetime = NumberRange.new(2.2, 3.2)
		dust.Rate = 22
		dust.Parent = nuc

		TweenService:Create(nuc, TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = CFrame.new(endPos) }):Play()
		task.delay(dur - 0.5, function()
			if dust and dust.Parent then
				dust.Enabled = false
			end
			if comaImg and comaImg.Parent then
				TweenService:Create(comaImg, TweenInfo.new(1.5), { ImageTransparency = 1 }):Play()
			end
			if glintBar and glintBar.Parent then
				TweenService:Create(glintBar, TweenInfo.new(1.5), { BackgroundTransparency = 1 }):Play()
			end
			if nuc and nuc.Parent then
				TweenService:Create(nuc, TweenInfo.new(1.5), { Transparency = 1 }):Play()
			end
		end)
		task.delay(dur + 3.5, function()
			if nuc and nuc.Parent then
				nuc:Destroy()
			end
		end)

	elseif kind == "DistantSupernova" then
		local palettes = {
			{ Name = "Gold-Amber", Core = Color3.fromRGB(255, 244, 198), Mid = Color3.fromRGB(255, 178, 86), Nebula = Color3.fromRGB(214, 118, 64) },
			{ Name = "Sapphire-Cyan", Core = Color3.fromRGB(228, 248, 255), Mid = Color3.fromRGB(96, 202, 255), Nebula = Color3.fromRGB(48, 108, 224) },
			{ Name = "Rose-Violet", Core = Color3.fromRGB(255, 228, 248), Mid = Color3.fromRGB(226, 128, 255), Nebula = Color3.fromRGB(132, 62, 198) },
			{ Name = "Emerald-Teal", Core = Color3.fromRGB(224, 255, 244), Mid = Color3.fromRGB(92, 238, 196), Nebula = Color3.fromRGB(36, 148, 142) },
		}
		local pal = palettes[math.random(1, #palettes)]
		if diepHUD.ShowCosmicWhisper then
			diepHUD.ShowCosmicWhisper("🌟 Distant Supernova", pal.Mid)
		end

		local dist = math.random(1550, 2150)
		local lateral = math.random(-760, 760)
		local elev = math.random(240, 620)
		local snPos = anchorPos + flatFwd * dist + right * lateral + Vector3.new(0, elev, 0)
		local snAnchor = makeSkyAnchor("DistantSupernovaAnchor", snPos)

		-- Central Soft Halo + Thin Horizontal Anamorphic Flare (never blinding!)
		local haloBB = Instance.new("BillboardGui")
		haloBB.Size = UDim2.new(36, 0, 36, 0)
		haloBB.AlwaysOnTop = false
		haloBB.LightInfluence = 0
		haloBB.MaxDistance = 24000
		haloBB.Adornee = snAnchor
		haloBB.Parent = snAnchor

		local haloImg = Instance.new("ImageLabel")
		haloImg.Size = UDim2.fromScale(1, 1)
		haloImg.BackgroundTransparency = 1
		haloImg.Image = "rbxasset://textures/particles/sparkles_main.dds"
		haloImg.ImageColor3 = pal.Core
		haloImg.ImageTransparency = 0.85
		haloImg.Parent = haloBB

		local flareBB = Instance.new("BillboardGui")
		flareBB.Size = UDim2.new(40, 0, 6, 0)
		flareBB.AlwaysOnTop = false
		flareBB.LightInfluence = 0
		flareBB.MaxDistance = 24000
		flareBB.Adornee = snAnchor
		flareBB.Parent = snAnchor

		local flareFrame = Instance.new("Frame")
		flareFrame.Size = UDim2.fromScale(1, 0.55)
		flareFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		flareFrame.Position = UDim2.fromScale(0.5, 0.5)
		flareFrame.BorderSizePixel = 0
		flareFrame.BackgroundColor3 = pal.Core
		flareFrame.BackgroundTransparency = 0.9
		flareFrame.Parent = flareBB
		local fGrad = Instance.new("UIGradient")
		fGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.28, 0.72),
			NumberSequenceKeypoint.new(0.5, 0.16),
			NumberSequenceKeypoint.new(0.72, 0.72),
			NumberSequenceKeypoint.new(1, 1),
		})
		fGrad.Parent = flareFrame

		-- Phase 1 (0–2.5s): Swell gently to radiant supernova peak
		TweenService:Create(haloBB, TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Size = UDim2.new(340, 0, 340, 0) }):Play()
		TweenService:Create(haloImg, TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { ImageTransparency = 0.25 }):Play()
		TweenService:Create(flareBB, TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Size = UDim2.new(760, 0, 20, 0) }):Play()
		TweenService:Create(flareFrame, TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 0.22 }):Play()

		-- Phase 2 (2.5–9s): Thin expanding shockwave ring + slow-motion stardust while core dims to twinkling pulsar
		task.delay(2.5, function()
			if not snAnchor.Parent then
				return
			end
			TweenService:Create(haloBB, TweenInfo.new(6.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(58, 0, 58, 0) }):Play()
			TweenService:Create(haloImg, TweenInfo.new(6.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { ImageTransparency = 0.58 }):Play()
			TweenService:Create(flareBB, TweenInfo.new(5.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(140, 0, 5, 0) }):Play()
			TweenService:Create(flareFrame, TweenInfo.new(5.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.72 }):Play()

			local ringBB = Instance.new("BillboardGui")
			ringBB.Size = UDim2.new(80, 0, 80, 0)
			ringBB.AlwaysOnTop = false
			ringBB.LightInfluence = 0
			ringBB.MaxDistance = 24000
			ringBB.Adornee = snAnchor
			ringBB.Parent = snAnchor

			local ringFrame = Instance.new("Frame")
			ringFrame.Size = UDim2.fromScale(1, 1)
			ringFrame.BackgroundTransparency = 1
			ringFrame.Parent = ringBB
			addCorner(ringFrame, 999)
			local ringStroke = Instance.new("UIStroke")
			ringStroke.Color = pal.Mid
			ringStroke.Thickness = 4
			ringStroke.Transparency = 0.35
			ringStroke.Parent = ringFrame

			TweenService:Create(ringBB, TweenInfo.new(6.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(980, 0, 980, 0) }):Play()
			TweenService:Create(ringStroke, TweenInfo.new(6.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Thickness = 1.5, Transparency = 1 }):Play()

			local dustPE = Instance.new("ParticleEmitter")
			dustPE.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			dustPE.Color = ColorSequence.new(pal.Core, pal.Mid)
			dustPE.LightEmission = 1
			dustPE.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 12),
				NumberSequenceKeypoint.new(0.6, 20),
				NumberSequenceKeypoint.new(1, 0),
			})
			dustPE.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.3),
				NumberSequenceKeypoint.new(1, 1),
			})
			dustPE.Speed = NumberRange.new(28, 72)
			dustPE.SpreadAngle = Vector2.new(180, 180)
			dustPE.Lifetime = NumberRange.new(4.5, 6.8)
			dustPE.Rate = 0
			dustPE.Parent = snAnchor
			dustPE:Emit(36)
		end)

		-- Phase 3 (4–17s): 4 layered soft feathered nebula wisps gently bloom and drift away
		task.delay(4.0, function()
			if not snAnchor.Parent then
				return
			end
			local nebBB = Instance.new("BillboardGui")
			nebBB.Size = UDim2.new(860, 0, 860, 0)
			nebBB.AlwaysOnTop = false
			nebBB.LightInfluence = 0
			nebBB.MaxDistance = 24000
			nebBB.Adornee = snAnchor
			nebBB.Parent = snAnchor

			for w = 1, 4 do
				local wisp = Instance.new("ImageLabel")
				wisp.Size = UDim2.fromScale(0.42 + w * 0.14, 0.38 + w * 0.12)
				wisp.AnchorPoint = Vector2.new(0.5, 0.5)
				wisp.Position = UDim2.fromScale(0.5 + (w - 2.5) * 0.05, 0.5 + ((w % 2 == 0) and 0.04 or -0.04))
				wisp.Rotation = w * 68 + math.random(0, 25)
				wisp.BackgroundTransparency = 1
				wisp.Image = "rbxasset://textures/particles/smoke_main.dds"
				wisp.ImageColor3 = (w % 2 == 0) and pal.Mid or pal.Nebula
				wisp.ImageTransparency = 0.96
				wisp.Parent = nebBB

				TweenService:Create(wisp, TweenInfo.new(5.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
					ImageTransparency = 0.80,
					Rotation = wisp.Rotation + 24,
					Size = UDim2.fromScale(0.56 + w * 0.14, 0.52 + w * 0.12),
				}):Play()
				task.delay(6.0, function()
					if wisp and wisp.Parent then
						TweenService:Create(wisp, TweenInfo.new(6.8, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
							ImageTransparency = 1,
							Rotation = wisp.Rotation + 22,
						}):Play()
					end
				end)
			end
		end)

		task.delay(15.5, function()
			if haloImg and haloImg.Parent then
				TweenService:Create(haloImg, TweenInfo.new(2.0), { ImageTransparency = 1 }):Play()
			end
			if flareFrame and flareFrame.Parent then
				TweenService:Create(flareFrame, TweenInfo.new(2.0), { BackgroundTransparency = 1 }):Play()
			end
		end)
		task.delay(18.0, function()
			if snAnchor and snAnchor.Parent then
				snAnchor:Destroy()
			end
		end)

	elseif kind == "CosmicAurora" then
		if diepHUD.ShowCosmicWhisper then
			diepHUD.ShowCosmicWhisper("🌌 Cosmic Aurora Drift", Color3.fromRGB(92, 242, 198))
		end
		local auroraFolder = Instance.new("Folder")
		auroraFolder.Name = "CosmicAuroraEvent"
		auroraFolder.Parent = beamFXFolder

		local curtains: { { A0: Attachment, A1: Attachment, BaseP0: Vector3, BaseP1: Vector3, Beam: Beam, Phase: number } } = {}
		local colorPairs = {
			{ Color3.fromRGB(64, 245, 196), Color3.fromRGB(98, 124, 255) },
			{ Color3.fromRGB(92, 224, 255), Color3.fromRGB(168, 92, 255) },
			{ Color3.fromRGB(82, 242, 182), Color3.fromRGB(74, 158, 255) },
			{ Color3.fromRGB(132, 206, 255), Color3.fromRGB(142, 82, 232) },
		}

		for c = 1, 4 do
			local fwdDist = 920 + c * 110
			local elev = 300 + (c - 1) * 58
			local span = 880 + (c % 2) * 180
			local p0 = anchorPos + flatFwd * fwdDist - right * span + Vector3.new(0, elev, 0)
			local p1 = anchorPos + flatFwd * (fwdDist + 140) + right * span + Vector3.new(0, elev + 45, 0)
			local part0 = makeSkyAnchor("AuroraA0_" .. c, p0)
			local part1 = makeSkyAnchor("AuroraA1_" .. c, p1)
			part0.Parent = auroraFolder
			part1.Parent = auroraFolder

			local a0 = Instance.new("Attachment", part0)
			local a1 = Instance.new("Attachment", part1)
			local b = Instance.new("Beam")
			b.Attachment0 = a0
			b.Attachment1 = a1
			b.Width0 = 95
			b.Width1 = 125
			b.CurveSize0 = 260 * ((c % 2 == 0) and 1 or -1)
			b.CurveSize1 = -220 * ((c % 2 == 0) and 1 or -1)
			b.FaceCamera = true
			b.LightEmission = 1
			b.Segments = 20
			local cp = colorPairs[c]
			b.Color = ColorSequence.new(cp[1], cp[2])
			b.Transparency = NumberSequence.new(1)
			b.Parent = part0

			table.insert(curtains, { A0 = a0, A1 = a1, BaseP0 = p0, BaseP1 = p1, Beam = b, Phase = c * 1.3 })
		end

		task.spawn(function()
			local elapsed = 0
			local totalDur = 19.0
			while elapsed < totalDur and auroraFolder.Parent do
				local stepDt = RunService.Heartbeat:Wait()
				elapsed += stepDt
				local alpha: number
				if elapsed < 4.0 then
					alpha = elapsed / 4.0
				elseif elapsed < 14.0 then
					alpha = 1.0
				else
					alpha = math.max(0, 1.0 - (elapsed - 14.0) / 5.0)
				end
				for _, ct in ipairs(curtains) do
					local shimmer = 0.88 + 0.12 * math.sin(elapsed * 0.9 + ct.Phase)
					local midTrans = 1.0 - (0.34 * alpha * shimmer)
					local edgeTrans = 1.0 - (0.12 * alpha * shimmer)
					ct.Beam.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.22, edgeTrans),
						NumberSequenceKeypoint.new(0.5, midTrans),
						NumberSequenceKeypoint.new(0.78, edgeTrans),
						NumberSequenceKeypoint.new(1, 1),
					})
					local sway = math.sin(elapsed * 0.35 + ct.Phase) * 32
					ct.Beam.CurveSize0 = 260 + sway
					ct.Beam.CurveSize1 = -220 + sway * 0.8
				end
			end
			if auroraFolder and auroraFolder.Parent then
				auroraFolder:Destroy()
			end
		end)

	elseif kind == "StardustRiver" then
		if diepHUD.ShowCosmicWhisper then
			diepHUD.ShowCosmicWhisper("💫 Stardust Stream", Color3.fromRGB(255, 224, 148))
		end
		local sideSign = (math.random(1, 2) == 1) and 1 or -1
		local fwdDist = math.random(580, 860)
		local startPos = anchorPos + flatFwd * fwdDist - right * (620 * sideSign) + Vector3.new(0, math.random(150, 290), 0)
		local endPos = anchorPos + flatFwd * (fwdDist + 100) + right * (620 * sideSign) + Vector3.new(0, math.random(190, 340), 0)
		local ribbonAnchor = makeSkyAnchor("StardustRiverAnchor", startPos)

		local goldPE = Instance.new("ParticleEmitter")
		goldPE.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		goldPE.Color = ColorSequence.new(Color3.fromRGB(255, 232, 168), Color3.fromRGB(255, 206, 128))
		goldPE.LightEmission = 1
		goldPE.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 9),
			NumberSequenceKeypoint.new(0.7, 11),
			NumberSequenceKeypoint.new(1, 0),
		})
		goldPE.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.25),
			NumberSequenceKeypoint.new(0.75, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		goldPE.Speed = NumberRange.new(8, 22)
		goldPE.SpreadAngle = Vector2.new(35, 35)
		goldPE.Lifetime = NumberRange.new(3.5, 5.5)
		goldPE.Rate = 24
		goldPE.Parent = ribbonAnchor

		local icePE = goldPE:Clone()
		icePE.Color = ColorSequence.new(Color3.fromRGB(178, 234, 255), Color3.fromRGB(115, 198, 255))
		icePE.Rate = 18
		icePE.Parent = ribbonAnchor

		TweenService:Create(ribbonAnchor, TweenInfo.new(14.0, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = CFrame.new(endPos) }):Play()
		task.delay(13.5, function()
			if goldPE and goldPE.Parent then
				goldPE.Enabled = false
			end
			if icePE and icePE.Parent then
				icePE.Enabled = false
			end
		end)
		task.delay(19.5, function()
			if ribbonAnchor and ribbonAnchor.Parent then
				ribbonAnchor:Destroy()
			end
		end)
	end
end

RunService.RenderStepped:Connect(function(dt: number)
	camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	local rotSpeed = getRotationSpeedValue()
	local tNow = os.clock()

	-- Silky spring-damped camera angles & zoom (exponential smoothing, frame-rate independent!)
	local camAlpha = 1 - math.exp(-dt * 6.5)
	local zoomAlpha = 1 - math.exp(-dt * 7.5)
	camCtrl.Yaw = camCtrl.Yaw + (camCtrl.TargetYaw - camCtrl.Yaw) * camAlpha
	camCtrl.Pitch = camCtrl.Pitch + (camCtrl.TargetPitch - camCtrl.Pitch) * camAlpha
	camCtrl.Dist = camCtrl.Dist + (camCtrl.TargetDist - camCtrl.Dist) * zoomAlpha

	-- Periodic distant shooting star across space skybox
	if tNow >= (camCtrl.NextCometAt or 0) then
		camCtrl.NextCometAt = tNow + math.random(14, 22)
		diepHUD.SpawnDistantComet(currentState.InSpaceArena and localPlanetPos or Vector3.new(0, 60000, 0))
	end

	-- Organic serene cosmic sky phenomena (first spectacle 12s after join, then every 32–48s!)
	if camCtrl.NextPhenomenonAt == nil then
		camCtrl.NextPhenomenonAt = tNow + 12
	elseif tNow >= camCtrl.NextPhenomenonAt then
		camCtrl.NextPhenomenonAt = tNow + math.random(32, 48)
		diepHUD.TriggerCosmicSkyEvent(currentState.InSpaceArena and localPlanetPos or Vector3.new(0, 60000, 0))
	end

	-- Animate & Reliably Hydrate Hub Showcase Planets (Fix first-join lobby planets before line 7935 return!)
	if not currentState.InSpaceArena then
		local env = Workspace:FindFirstChild("CosmicEnvironment")
		local hub = env and env:FindFirstChild("WalkableHubLobby")
		if hub then
			for _, ch in ipairs(hub:GetChildren()) do
				if ch:IsA("Model") and ch:GetAttribute("_IsGrowPlanet") == true then
					PlanetGenerator.HydrateClientPlanetModel(ch)
				end
			end
			local centerPl = hub:FindFirstChild("HubCenterShowcasePlanet") :: Model?
			if centerPl then
				local baseP = Vector3.new(0, 60028 + math.sin(tNow * 0.9) * 1.4, 0)
				centerPl:PivotTo(CFrame.new(baseP) * CFrame.Angles(0, tNow * 0.25, math.rad(7)))
				diepHUD.AnimateCelestialOrbits(centerPl, tNow)
			end
		end
		if env and not diepHUD.HydratedHubStars then
			local resNodes = env:FindFirstChild("CosmicResourceNodes")
			local starsChunk = resNodes and resNodes:FindFirstChild("SpaceChunk_CosmicStars")
			if starsChunk then
				for _, sm in ipairs(starsChunk:GetChildren()) do
					if sm:IsA("Model") and sm:GetAttribute("_IsBoilingStar") == true then
						PlanetGenerator.HydrateClientStarModel(sm)
					end
				end
				diepHUD.HydratedHubStars = true
			end
		end
	end

	if diepHUD.StepProjectiles then
		diepHUD.StepProjectiles(dt)
	end

	-- Animate 3D Spotlight Model when Drone Shop modal is open
	if modalFrame.Visible and activeTab == "Drones" and spotlightViewportModel and spotlightViewportModel.Parent then
		spotlightViewportModel:PivotTo(
			CFrame.new(0, math.sin(os.clock() * 2.4) * 0.25, 0) * CFrame.Angles(math.rad(10), os.clock() * 1.15, 0)
		)
	end

	-- HUB LOBBY AVATAR MODE (Normal Roblox Character Walking on Observation Deck!)
	if not currentState.InSpaceArena then
		-- Only reset CameraType/MouseBehavior ONCE on transition so Right-Click camera drag works natively!
		if camera.CameraType ~= Enum.CameraType.Custom then
			camera.CameraType = Enum.CameraType.Custom
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			camCtrl.RightDown = false
		end
		camera.FieldOfView = userSettings.BaseFOV
		sfxThrusterLoop.Volume = 0
		sfxAmbientLoop.Volume = math.clamp(0.045 * (userSettings.MusicVolume or 0), 0, 0.12)
		targetLockCard.Visible = false
		nearestSpaceStationId = nil
		nearestHubMachineId = nil
		proximityPromptBtn.Visible = false

		if diepHUD.UpdateHubGuideBeam then
			diepHUD.UpdateHubGuideBeam()
		end
		if diepHUD.UpdateDynamicArenaOverlays then
			diepHUD.UpdateDynamicArenaOverlays()
		end

		if diepHUD.UpdateBorderVignette then
			diepHUD.BorderAlpha = 0
			diepHUD.UpdateBorderVignette(0)
		end
		local char = localPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and camera.CameraSubject ~= hum then
			camera.CameraSubject = hum
		end

		-- Gentle 60 FPS Idle Breathing, Hand Waving & Head Tracking for Expressive Hub NPCs
		do
			local hrpChar = char and char:FindFirstChild("HumanoidRootPart")
			local playerPos = (hrpChar and hrpChar:IsA("BasePart")) and hrpChar.Position or nil
			local env = Workspace:FindFirstChild("CosmicEnvironment")
			local lobby = env and env:FindFirstChild("CosmicHubLobby")
			if lobby then
				local tNow = os.clock()
				for idx, npcModel in ipairs(lobby:GetChildren()) do
					if npcModel:IsA("Model") and npcModel:GetAttribute("IsHubNPC") == true then
						if npcModel:GetAttribute("IsRealR15NPC") == true then
							if playerPos and npcModel.PrimaryPart then
								diepHUD.NPCWaveCache = diepHUD.NPCWaveCache or {}
								local rec = diepHUD.NPCWaveCache[npcModel]
								if not rec then
									rec = { LastWaveAt = 0, Track = nil :: AnimationTrack? }
									diepHUD.NPCWaveCache[npcModel] = rec
									npcModel.Destroying:Connect(function()
										if diepHUD.NPCWaveCache then
											diepHUD.NPCWaveCache[npcModel] = nil
										end
									end)
								end
								local distToPlayer = (playerPos - npcModel.PrimaryPart.Position).Magnitude
								if distToPlayer <= 18 and (tNow - rec.LastWaveAt) >= 7.5 then
									rec.LastWaveAt = tNow
									if not rec.Track then
										local hum = npcModel:FindFirstChildOfClass("Humanoid")
										local animObj = (hum and hum:FindFirstChild("WaveAnimation")) or npcModel:FindFirstChild("WaveAnimation")
										if hum and animObj and animObj:IsA("Animation") then
											local animator = hum:FindFirstChildOfClass("Animator")
											if not animator then
												animator = Instance.new("Animator")
												animator.Parent = hum
											end
											local ok, tr = pcall(function()
												return (animator :: Animator):LoadAnimation(animObj)
											end)
											if ok and tr then
												tr.Priority = Enum.AnimationPriority.Action
												tr.Looped = false
												rec.Track = tr
											end
										end
									end
									if rec.Track then
										pcall(function()
											rec.Track:Play(0.15)
										end)
									end
								end
							end
						else
							local torso = npcModel:FindFirstChild("Torso")
						local head = npcModel:FindFirstChild("Head")
						local rightArm = npcModel:FindFirstChild("RightArm")
						local baseTorsoCF = torso and torso:GetAttribute("NPCTorsoBaseCF")
						local baseHeadCF = head and head:GetAttribute("NPCHeadBaseCF")
						local baseArmCF = rightArm and rightArm:GetAttribute("NPCRightArmBaseCF")
						if torso and torso:IsA("BasePart") and typeof(baseTorsoCF) == "CFrame" then
							local breathY = math.sin(tNow * 2.1 + idx) * 0.06
							local newTorsoCF = baseTorsoCF * CFrame.new(0, breathY, 0)
							torso.CFrame = newTorsoCF

							local distToPlayer = playerPos and (playerPos - baseTorsoCF.Position).Magnitude or 999
							local newHeadCF = typeof(baseHeadCF) == "CFrame" and (baseHeadCF * CFrame.new(0, breathY * 1.15, 0)) or nil
							if newHeadCF and playerPos and distToPlayer <= 30 then
								local localRel = baseHeadCF:PointToObjectSpace(playerPos)
								local yawAngle = math.clamp(math.atan2(-localRel.X, -localRel.Z), -0.62, 0.62)
								newHeadCF = newHeadCF * CFrame.Angles(0, yawAngle, 0)
							end
							if head and head:IsA("BasePart") and newHeadCF then
								head.CFrame = newHeadCF
							end

							local newArmCF = typeof(baseArmCF) == "CFrame" and (baseArmCF * CFrame.new(0, breathY, 0)) or nil
							if newArmCF then
								if distToPlayer <= 24 then
									local wave = math.sin(tNow * 5.2 + idx) * 0.24
									newArmCF = newArmCF * CFrame.Angles(math.rad(16), 0, math.rad(14) + wave)
								else
									newArmCF = newArmCF * CFrame.Angles(math.sin(tNow * 1.6 + idx) * 0.04, 0, 0)
								end
								if rightArm and rightArm:IsA("BasePart") then
									rightArm.CFrame = newArmCF
								end
							end

							for _, part in ipairs(npcModel:GetChildren()) do
								if part:IsA("BasePart") then
									local grp = part:GetAttribute("NPCRigPart")
									local relCF = part:GetAttribute("NPCRelCF")
									if typeof(relCF) == "CFrame" then
										if grp == "Torso" then
											part.CFrame = newTorsoCF * relCF
										elseif grp == "Head" and newHeadCF then
											part.CFrame = newHeadCF * relCF
										elseif grp == "RightArm" and newArmCF then
											part.CFrame = newArmCF * relCF
										end
									end
								end
							end
						end
						end
					end
				end
			end
		end
		return
	end

	sfxAmbientLoop.Volume = math.clamp(0.095 * (userSettings.MusicVolume or 0), 0, 0.16)
	if diepHUD.UpdateHubGuideBeam then
		diepHUD.UpdateHubGuideBeam()
	end

	camera.CameraType = Enum.CameraType.Scriptable
	hideServerDuplicateOfMyPlanet(false)

	-- ACTIVE THIRD-PERSON PLANET GAMEPLAY IN OPEN SPACE!
	if not localActivePlanetModel or not localActivePlanetModel.Parent then
		refreshShowroomAndActivePlanetModels()
	end

	local camRot = CFrame.fromEulerAnglesYXZ(camCtrl.Pitch, camCtrl.Yaw, 0)
	local lookForward = camRot.LookVector
	local lookRight = camRot.RightVector

	local moveDir = Vector3.zero
	local strafeInput = 0
	local forwardInput = 0
	if moveKeys.W then
		moveDir += lookForward
		forwardInput += 1
	end
	if moveKeys.S then
		moveDir -= lookForward
		forwardInput -= 1
	end
	if moveKeys.D then
		moveDir += lookRight
		strafeInput += 1
	end
	if moveKeys.A then
		moveDir -= lookRight
		strafeInput -= 1
	end
	if moveKeys.Space then
		moveDir += Vector3.new(0, 1, 0)
	end
	if moveKeys.Q then
		moveDir -= Vector3.new(0, 1, 0)
	end
	if math.abs(mobileControlsState.StickY) > 0.08 then
		moveDir += lookForward * (-mobileControlsState.StickY)
		forwardInput += -mobileControlsState.StickY
	end
	if math.abs(mobileControlsState.StickX) > 0.08 then
		moveDir += lookRight * mobileControlsState.StickX
		strafeInput += mobileControlsState.StickX
	end
	if mobileControlsState.UpHeld then
		moveDir += Vector3.new(0, 1, 0)
	end
	if mobileControlsState.DownHeld then
		moveDir -= Vector3.new(0, 1, 0)
	end

	local baseSpeed = (currentState.Rates and currentState.Rates.FlightSpeed) or 135
	local isBoosting = (moveKeys.LeftShift or mobileControlsState.BoostHeld) and (moveDir.Magnitude > 0.01)
	local boostMult = isBoosting and 2.1 or 1.0

	if moveDir.Magnitude > 0.01 then
		moveDir = moveDir.Unit
	end

	local targetVel = moveDir * (baseSpeed * boostMult)
	localVelocity = localVelocity:Lerp(targetVel, math.clamp(dt * 8.5, 0, 1))

	-- Separate damped horizontal shooting recoil so WASD flying stays butter-smooth!
	local recoilVel: Vector3 = (typeof(diepHUD.RecoilVel) == "Vector3") and diepHUD.RecoilVel or Vector3.zero
	recoilVel = recoilVel:Lerp(Vector3.zero, math.clamp(dt * 9.5, 0, 1))
	if recoilVel.Magnitude < 0.05 then
		recoilVel = Vector3.zero
	end
	diepHUD.RecoilVel = recoilVel

	-- Center Nest Black Hole Gravitational Pull (stronger near Event Horizon!)
	local bhVec = Vector3.new(0, 48, 0) - localPlanetPos
	local bhDist = bhVec.Magnitude
	if bhDist > 2 and bhDist < 210 then
		local pullRatio = 1 - (bhDist / 210)
		localVelocity += bhVec.Unit * (pullRatio * 185 * dt)
	end

	-- Smooth Deep Space Arena Border Warning, Gentle Inward Force-Field & Subtle Blue Edge Vignette
	local ARENA_WARN_XZ = 4750
	local ARENA_HARD_XZ = 5400
	local ARENA_WARN_Y = 920
	local ARENA_HARD_Y = 1080

	local nextPos = localPlanetPos + (localVelocity + recoilVel) * dt
	local overXZ = math.max(math.abs(nextPos.X) - ARENA_WARN_XZ, math.abs(nextPos.Z) - ARENA_WARN_XZ) / (ARENA_HARD_XZ - ARENA_WARN_XZ)
	local overY = (math.abs(nextPos.Y) - ARENA_WARN_Y) / (ARENA_HARD_Y - ARENA_WARN_Y)
	local targetBorderAlpha = math.clamp(math.max(overXZ, overY), 0, 1)
	diepHUD.BorderAlpha = (diepHUD.BorderAlpha or 0) + (targetBorderAlpha - (diepHUD.BorderAlpha or 0)) * (1 - math.exp(-5.5 * dt))
	if diepHUD.UpdateBorderVignette then
		diepHUD.UpdateBorderVignette(diepHUD.BorderAlpha)
	end

	-- Gentle inward pushback beyond hard border so players smoothly glide back in bounds
	if math.abs(nextPos.X) > ARENA_HARD_XZ then
		localVelocity = Vector3.new(-math.sign(nextPos.X) * math.max(95, math.abs(localVelocity.X) * 0.5), localVelocity.Y, localVelocity.Z)
	end
	if math.abs(nextPos.Z) > ARENA_HARD_XZ then
		localVelocity = Vector3.new(localVelocity.X, localVelocity.Y, -math.sign(nextPos.Z) * math.max(95, math.abs(localVelocity.Z) * 0.5))
	end
	if math.abs(nextPos.Y) > ARENA_HARD_Y then
		localVelocity = Vector3.new(localVelocity.X, -math.sign(nextPos.Y) * math.max(95, math.abs(localVelocity.Y) * 0.5), localVelocity.Z)
	end

	localPlanetPos = Vector3.new(
		math.clamp(nextPos.X, -5550, 5550),
		math.clamp(nextPos.Y, -1140, 1140),
		math.clamp(nextPos.Z, -5550, 5550)
	)

	-- Update Infinite 3D Scattered Starfield around the player (throttled)
	updateInfiniteStarfield(localPlanetPos)

	-- Dynamic Axial Spin + Smooth Flight Banking
	spinAngle += dt * rotSpeed * (isBoosting and 2.0 or 1.0)
	local targetRoll = -strafeInput * math.rad(14)
	local targetPitch = -forwardInput * math.rad(9)
	currentBankRoll = currentBankRoll + (targetRoll - currentBankRoll) * math.clamp(dt * 6, 0, 1)
	currentBankPitch = currentBankPitch + (targetPitch - currentBankPitch) * math.clamp(dt * 6, 0, 1)

	local planetTiltCF = CFrame.fromEulerAnglesYXZ(0, camCtrl.Yaw, 0)
		* CFrame.Angles(currentBankPitch, 0, currentBankRoll)
		* CFrame.Angles(0, spinAngle - camCtrl.Yaw, math.rad(8))

	local bounceOffset = Vector3.zero
	if diepHUD.DamageBounceAt then
		local bt = os.clock() - (diepHUD.DamageBounceAt :: number)
		if bt < 0.36 then
			local bDir = typeof(diepHUD.DamageBounceDir) == "Vector3" and diepHUD.DamageBounceDir or Vector3.new(0, 1, 0)
			local bAmp = tonumber(diepHUD.DamageBounceAmp) or 3.0
			bounceOffset = bDir * (math.sin(bt * 34) * math.exp(-bt * 11) * bAmp)
		else
			diepHUD.DamageBounceAt = nil
		end
	end

	if localActivePlanetModel then
		localActivePlanetModel:PivotTo(CFrame.new(localPlanetPos + bounceOffset) * planetTiltCF)
		if diepHUD.AnimateCelestialOrbits then
			diepHUD.AnimateCelestialOrbits(localActivePlanetModel, tNow)
		end
		local rootPart = localActivePlanetModel.PrimaryPart
		if rootPart then
			local wake = rootPart:FindFirstChild("PlanetarySlipstreamVFX") :: ParticleEmitter?
			if wake then
				local spd = localVelocity.Magnitude
				local odOn = (currentState.OverdriveActive == true)
				local hasPrism = (currentState.OwnedGamepasses and currentState.OwnedGamepasses.CosmicAuraPack == true)
				if odOn then
					wake.Color = ColorSequence.new(Color3.fromRGB(255, 224, 68), Color3.fromRGB(255, 95, 55))
					wake.Rate = (not currentState.IsCloaked) and math.floor(math.clamp(spd * 0.22 + 12, 12, 36)) or 0
				elseif hasPrism then
					wake.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 85, 195)),
						ColorSequenceKeypoint.new(0.5, Color3.fromRGB(85, 235, 255)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 225, 75)),
					})
					wake.Rate = (spd > 10 and not currentState.IsCloaked) and math.floor(math.clamp(spd * 0.18 + 6, 8, 32)) or 0
				else
					wake.Rate = (spd > 15 and not currentState.IsCloaked) and math.floor(math.clamp(spd * 0.14, 6, 28)) or 0
				end
			end
		end
		-- Visual Stealth Cloak for StalkerDrone when stationary
		local targetCloak = (currentState.IsCloaked == true)
		if localActivePlanetModel:GetAttribute("_ClientCloak") ~= targetCloak then
			localActivePlanetModel:SetAttribute("_ClientCloak", targetCloak)
			for _, desc in ipairs(localActivePlanetModel:GetDescendants()) do
				if desc:IsA("BasePart") then
					if desc:GetAttribute("_OrigTrans") == nil then
						desc:SetAttribute("_OrigTrans", desc.Transparency)
					end
					local orig = (desc:GetAttribute("_OrigTrans") :: number?) or 0
					if orig < 0.99 then
						desc.Transparency = targetCloak and math.max(orig, 0.84) or orig
					end
				end
			end
		end
	end

	-- Hydrate Hub Showcase Planets once on Client & Breakable Rogue Planets every 0.5s
	local cosmosEnv = Workspace:FindFirstChild("CosmicEnvironment")
	if cosmosEnv then
		local hubLobbyModel = cosmosEnv:FindFirstChild("WalkableHubLobby")
		if hubLobbyModel and not diepHUD.HydratedHubShowcases then
			local foundAny = false
			for _, ch in ipairs(hubLobbyModel:GetChildren()) do
				if ch:IsA("Model") and ch:GetAttribute("_IsGrowPlanet") == true then
					PlanetGenerator.HydrateClientPlanetModel(ch)
					foundAny = true
				end
			end
			if foundAny then
				diepHUD.HydratedHubShowcases = true
			end
		end
		if (tNow - (diepHUD.LastRogueHydrateAt or 0)) >= 0.5 then
			diepHUD.LastRogueHydrateAt = tNow
			local resNodes = cosmosEnv:FindFirstChild("CosmicResourceNodes")
			local rogueChunk = resNodes and resNodes:FindFirstChild("SpaceChunk_RoguePlanets")
			if rogueChunk then
				for _, rm in ipairs(rogueChunk:GetChildren()) do
					if rm:IsA("Model") and rm:GetAttribute("_IsGrowPlanet") == true then
						PlanetGenerator.HydrateClientPlanetModel(rm)
					end
				end
			end
			local starsChunk = resNodes and resNodes:FindFirstChild("SpaceChunk_CosmicStars")
			if starsChunk then
				for _, sm in ipairs(starsChunk:GetChildren()) do
					if sm:IsA("Model") and sm:GetAttribute("_IsBoilingStar") == true then
						PlanetGenerator.HydrateClientStarModel(sm)
					end
				end
			end
		end
	end

	-- Smooth 60 FPS interpolation, client EditableMesh hydration & celestial orbit animation for ALL rival/bot PlayerPlanets
	local pFolder = Workspace:FindFirstChild("PlayerPlanets")
	if pFolder then
		for _, pm in ipairs(pFolder:GetChildren()) do
			if pm:IsA("Model") and pm:GetAttribute("OwnerUserId") ~= localPlayer.UserId then
				PlanetGenerator.HydrateClientPlanetModel(pm)
				if pm:GetAttribute("IsAIBot") == true then
					local tgtPos = pm:GetAttribute("BotTargetPos")
					local tgtSpin = pm:GetAttribute("BotSpinAngle")
					local tgtAim = pm:GetAttribute("BotAimPos")
					local bScale = (pm:GetAttribute("BotScale") :: number?) or 1.0
					if typeof(tgtPos) == "Vector3" then
						local curPos = pm:GetPivot().Position
						local smPos = ((tgtPos - curPos).Magnitude > 140) and tgtPos or curPos:Lerp(tgtPos, math.clamp(dt * 9, 0, 1))
						local spin = (type(tgtSpin) == "number") and tgtSpin or (os.clock() * 0.75)
						pm:PivotTo(CFrame.new(smPos) * CFrame.Angles(0, spin, math.rad(6)))
						if (smPos - localPlanetPos).Magnitude < 420 and diepHUD.AnimateCelestialOrbits then
							diepHUD.AnimateCelestialOrbits(pm, tNow)
						end

						for _, ch in ipairs(pm:GetChildren()) do
							if ch:IsA("Model") and string.sub(ch.Name, 1, 9) == "BotDrone_" then
								local dAngle = spin * 1.8
								local dOff = Vector3.new(math.cos(dAngle), 0.22, math.sin(dAngle)).Unit * (19 * bScale)
								local dPos = smPos + dOff
								local lookP = (typeof(tgtAim) == "Vector3") and tgtAim or (dPos + Vector3.new(math.cos(spin), 0, math.sin(spin)) * 40)
								ch:PivotTo(CFrame.lookAt(dPos, lookP))
								break
							end
						end
					end
				elseif (pm:GetPivot().Position - localPlanetPos).Magnitude < 420 and diepHUD.AnimateCelestialOrbits then
					diepHUD.AnimateCelestialOrbits(pm, tNow)
				end

				local rCloak = (pm:GetAttribute("IsCloaked") == true)
				if pm:GetAttribute("_ClientCloak") ~= rCloak then
					pm:SetAttribute("_ClientCloak", rCloak)
					for _, desc in ipairs(pm:GetDescendants()) do
						if desc:IsA("BasePart") then
							if desc:GetAttribute("_OrigTrans") == nil then
								desc:SetAttribute("_OrigTrans", desc.Transparency)
							end
							local orig = (desc:GetAttribute("_OrigTrans") :: number?) or 0
							if orig < 0.99 then
								desc.Transparency = rCloak and 0.94 or orig
							end
						end
					end
				end
			end
		end
	end

	-- Aim Drones toward Mouse Cursor, Support Far-Flying Long-Range Scouts, & Per-Drone Firing Cadence!
	local aimedTarget, aimWorldPos, cursorSideDir = getMouseAimData(camRot)
	targetLockCard.Visible = false

	camCtrl.OrbitClock += dt * 2.1
	local pScale = getLocalPlanetScaleFactor()
	local sideDist = 22 * pScale + 6
	local droneCount = #activeDroneModels
	local reloadLvl = (currentState.PlanetUpgrades and currentState.PlanetUpgrades.DroneReloadSpeed) or 0
	local aimDir = (aimWorldPos - localPlanetPos)
	local aimDirUnit = (aimDir.Magnitude > 0.5) and aimDir.Unit or lookForward

	for i, dInfo in ipairs(activeDroneModels) do
		if dInfo.Model and dInfo.Model.Parent then
			local bobY = math.sin(camCtrl.OrbitClock * 2.4 + i * 1.4) * 2.2
			local spreadAngle = (i - (droneCount + 1) * 0.5) * 0.30
			local droneDir = (CFrame.fromAxisAngle(lookForward, spreadAngle):VectorToWorldSpace(cursorSideDir)).Unit
			local dStats = dInfo.Stats or PlanetConfig.GetDroneStats(dInfo.DroneId, 1, false)
			local leash = dStats.LeashRange or 0

			local desiredPos: Vector3
			if leash > 0 and (aimedTarget ~= nil or camCtrl.LeftDown) then
				-- Long-Range Scout / Sniper / Ranger physically flies very far out toward target/cursor!
				local focusPoint = aimedTarget and aimedTarget:GetPivot().Position or aimWorldPos
				local offsetFromPlanet = focusPoint - localPlanetPos
				local distToFocus = offsetFromPlanet.Magnitude
				local scoutDist = math.clamp(distToFocus - 65, sideDist, leash)
				local scoutDir = (distToFocus > 0.5) and offsetFromPlanet.Unit or aimDirUnit
				local sideJog = CFrame.fromAxisAngle(lookForward, spreadAngle * 0.5):VectorToWorldSpace(scoutDir).Unit
				desiredPos = localPlanetPos + sideJog * scoutDist + Vector3.new(0, bobY + 4, 0)
			else
				desiredPos = localPlanetPos + droneDir * sideDist + Vector3.new(0, bobY + 2, 0)
			end

			dInfo.RecoilOffset = dInfo.RecoilOffset:Lerp(Vector3.zero, math.clamp(dt * 12, 0, 1))
			dInfo.CurrentPos = dInfo.CurrentPos:Lerp(desiredPos + dInfo.RecoilOffset, math.clamp(dt * 9.5, 0, 1))
			dInfo.Model:PivotTo(CFrame.lookAt(dInfo.CurrentPos, aimWorldPos) * CFrame.Angles(0, 0, math.sin(camCtrl.OrbitClock + i) * 0.10))

			local dCloak = (currentState.IsCloaked == true)
			if dInfo.Model:GetAttribute("_ClientCloak") ~= dCloak then
				dInfo.Model:SetAttribute("_ClientCloak", dCloak)
				for _, desc in ipairs(dInfo.Model:GetDescendants()) do
					if desc:IsA("BasePart") then
						if desc:GetAttribute("_OrigTrans") == nil then
							desc:SetAttribute("_OrigTrans", desc.Transparency)
						end
						local orig = (desc:GetAttribute("_OrigTrans") :: number?) or 0
						if orig < 0.99 then
							desc.Transparency = dCloak and math.max(orig, 0.84) or orig
						end
					end
				end
			end
		end
	end

	local isFiring = camCtrl.LeftDown or mobileControlsState.FireHeld or (diepHUD.AutoFireEnabled == true)
	local odRateMult = (currentState.OverdriveActive == true) and 1.45 or 1.0
	if isFiring and (#activeDroneModels > 0) and (not is2DMenuActive()) and (not modalFrame.Visible) then
		for _, dInfo in ipairs(activeDroneModels) do
			if dInfo.Model and dInfo.Model.Parent then
				local dStats = dInfo.Stats or PlanetConfig.GetDroneStats(dInfo.DroneId, 1, false)
				local effCd = math.max(0.05, (dStats.FireCooldown or 0.45) / ((1 + reloadLvl * 0.14) * odRateMult))
				dInfo.FireTimer += dt
				if dInfo.FireTimer >= effCd then
					dInfo.FireTimer = 0
					local maxR = dStats.Range or 260
					local style = dStats.ProjectileStyle or "Standard"
					local recoilMag = (style == "HeavySlug") and 4.2 or ((style == "RapidBolt") and 0.9 or 1.8)
					dInfo.RecoilOffset = -aimDirUnit * recoilMag

					-- Smooth damped horizontal recoil (no vertical drift or choppy localVelocity tug-of-war!)
					if not dStats.FullCircle360 then
						local flatAim = Vector3.new(aimDirUnit.X, 0, aimDirUnit.Z)
						if flatAim.Magnitude > 0.05 then
							flatAim = flatAim.Unit
							local baseImpulse = (style == "HeavySlug" and 6.5)
								or (style == "SniperBeam" and 2.8)
								or (style == "RapidBolt" and 0.4)
								or 1.1
							local scaledImpulse = baseImpulse / math.max(1, droneCount)
							local curRec: Vector3 = (typeof(diepHUD.RecoilVel) == "Vector3") and diepHUD.RecoilVel or Vector3.zero
							curRec -= flatAim * scaledImpulse
							if curRec.Magnitude > 28 then
								curRec = curRec.Unit * 28
							end
							diepHUD.RecoilVel = curRec
						end
					end

					local targetInRange = aimedTarget and ((aimedTarget:GetPivot().Position - localPlanetPos).Magnitude <= (maxR + 25))
					SetDroneTargetEvent:FireServer(targetInRange and aimedTarget or nil, aimWorldPos, dInfo.Uid, aimDirUnit)
				end
			end
		end
	else
		for _, dInfo in ipairs(activeDroneModels) do
			local dStats = dInfo.Stats or PlanetConfig.GetDroneStats(dInfo.DroneId, 1, false)
			local effCd = math.max(0.05, (dStats.FireCooldown or 0.45) / ((1 + reloadLvl * 0.14) * odRateMult))
			dInfo.FireTimer = effCd
		end
	end

	-- Keep attached Sticky Bombs glued to moving/rotating asteroids & blink their LEDs!
	local blinkOn = (os.clock() % 0.6) < 0.3
	for bId, bEntry in pairs(activeStickyBombs) do
		if bEntry.Model and bEntry.Model.Parent then
			if bEntry.TargetRoot and bEntry.TargetRoot.Parent then
				if bEntry.TargetRoot:GetAttribute("Available") == false then
					bEntry.Model:Destroy()
					activeStickyBombs[bId] = nil
				else
					local worldStick = bEntry.TargetRoot.CFrame:PointToWorldSpace(bEntry.LocalOffset)
					local curRot = bEntry.Model:GetPivot() - bEntry.Model:GetPivot().Position
					bEntry.Model:PivotTo(CFrame.new(worldStick) * curRot)
				end
			end
			if activeStickyBombs[bId] then
				local led = bEntry.Model:FindFirstChild("BombLED") :: BasePart?
				if led then
					led.Color = blinkOn and bEntry.Color or Color3.fromRGB(255, 235, 110)
				end
			end
		else
			activeStickyBombs[bId] = nil
		end
	end

	-- Update Proximity Prompt Y position cleanly above HPBar & Sticky Detonate button
	proximityPromptBtn.Position = detonateBombsBtn.Visible and UDim2.new(0.5, 0, 1, -196) or UDim2.new(0.5, 0, 1, -144)

	-- Authentic Low-Frequency Space Thruster Audio (Silent when stopped!)
	if isBoosting and not diepHUD.WasBoosting then
		if (os.clock() - (diepHUD.LastBoostSfx or 0)) > 0.6 then
			diepHUD.LastBoostSfx = os.clock()
			diepHUD.PlayAudio("BoostWhoosh", nil, 1.0)
		end
		if (not currentState.TutorialCompleted) and (currentState.TutorialStep or 1) == 2 and (not diepHUD.SentBoostTutorial) then
			diepHUD.SentBoostTutorial = true
			diepHUD.TutorialAction:FireServer("Boosted")
		end
	end
	diepHUD.WasBoosting = isBoosting
	local speedMag = localVelocity.Magnitude
	local speedRatio = math.clamp(speedMag / (baseSpeed * 2.1), 0, 1)
	if speedMag > 8 and userSettings.ThrusterHum > 0 and userSettings.SfxVolume > 0 then
		sfxThrusterLoop.Volume = speedRatio * 0.10 * userSettings.ThrusterHum * userSettings.SfxVolume
		sfxThrusterLoop.PlaybackSpeed = 0.42 + speedRatio * 0.24
	else
		sfxThrusterLoop.Volume = 0
	end

	if diepHUD.UpdateDynamicArenaOverlays then
		pcall(diepHUD.UpdateDynamicArenaOverlays)
	end

	-- Check Proximity to Hub Machines OR Deep-Space Outpost Stations
	local foundMachine: string? = nil
	local foundDist = math.huge
	for mId, mDef in pairs(PlanetConfig.HubMachines) do
		local d = (localPlanetPos - mDef.Position).Magnitude
		if d <= (mDef.InteractRadius + 25) and d < foundDist then
			foundDist = d
			foundMachine = mId
		end
	end
	nearestHubMachineId = foundMachine

	local foundStation: any = nil
	local foundStationDist = math.huge
	for _, st in ipairs(PlanetConfig.SpaceStations) do
		if st.Id ~= "Hub" then
			local d = (localPlanetPos - st.Position).Magnitude
			if d <= (st.DockRadius + 55) and d < foundStationDist then
				foundStationDist = d
				foundStation = st
			end
		end
	end
	nearestSpaceStationId = foundStation and foundStation.Id or nil

	if foundStation then
		local isUnl = currentState.UnlockedStations and currentState.UnlockedStations[foundStation.Id] == true
		proximityPromptBtn.Visible = true
		proxStroke.Color = foundStation.Color
		if isUnl then
			proximityPromptBtn.Text = string.format("[E] %s // OPEN WARP NETWORK", string.upper(foundStation.Name))
		else
			proximityPromptBtn.Text = string.format(
				"[E] UNLOCK %s WARP GATE (%s 💎)",
				string.upper(foundStation.Name),
				PlanetConfig.FormatNumber(foundStation.GemCost)
			)
		end
	elseif foundMachine then
		local mDef = PlanetConfig.HubMachines[foundMachine]
		proximityPromptBtn.Visible = true
		proximityPromptBtn.Text = string.format("[E] ACCESS %s", string.upper(mDef.Name))
		proxStroke.Color = mDef.ThemeColor
	else
		proximityPromptBtn.Visible = false
	end

	-- Update Directional Off-Screen Threat Indicator Chevrons
	local threats = diepHUD.Threats
	if threats then
		for i = #threats, 1, -1 do
			if tNow >= threats[i].ExpiresAt then
				table.remove(threats, i)
			end
		end
		for cIdx, chv in ipairs(threatChevrons) do
			local th = threats[cIdx]
			if th then
				local rel = camera.CFrame:PointToObjectSpace(th.WorldPos)
				local dx = rel.X
				local dy = -rel.Y
				local mag = math.sqrt(dx * dx + dy * dy)
				if mag < 0.01 then
					dx, dy = 0, -1
				else
					dx /= mag
					dy /= mag
				end
				local remFrac = math.clamp((th.ExpiresAt - tNow) / 1.85, 0, 1)
				chv.Visible = true
				chv.Position = UDim2.new(0.5, dx * 155, 0.5, dy * 155)
				chv.Rotation = math.deg(math.atan2(dy, dx)) + 90
				chv.TextTransparency = 1 - remFrac
			else
				chv.Visible = false
			end
		end
	end

	-- Smooth Camera FOV on Boost + Brief Kill-Impact FOV Kick
	local fovKick = tonumber(diepHUD.KillFovKick) or 0
	if fovKick > 0.02 then
		fovKick = fovKick * math.max(0, 1 - dt * 9)
	else
		fovKick = 0
	end
	diepHUD.KillFovKick = fovKick
	local targetFOV = (isBoosting and (userSettings.BaseFOV + 12) or userSettings.BaseFOV) + fovKick
	camera.FieldOfView = camera.FieldOfView + (targetFOV - camera.FieldOfView) * math.clamp(dt * 8, 0, 1)

	syncTimer += dt
	if syncTimer >= 0.065 then
		syncTimer = 0
		FlightSyncEvent:FireServer(localPlanetPos, spinAngle, currentBankRoll, currentBankPitch)
	end

	local shakeMag = tonumber(diepHUD.ShakeIntensity) or 0
	local shakeVec = Vector3.zero
	if shakeMag > 0.02 and userSettings.ScreenShake then
		shakeVec = Vector3.new(
			(math.random() - 0.5) * shakeMag,
			(math.random() - 0.5) * shakeMag,
			(math.random() - 0.5) * shakeMag * 0.5
		)
		diepHUD.ShakeIntensity = shakeMag * math.max(0, 1 - dt * 11)
	else
		diepHUD.ShakeIntensity = 0
	end

	local focusAlpha = 1 - math.exp(-dt * 8.0)
	if (camCtrl.FocusPos - localPlanetPos).Magnitude > 220 then
		camCtrl.FocusPos = localPlanetPos
	else
		camCtrl.FocusPos = camCtrl.FocusPos:Lerp(localPlanetPos, focusAlpha)
	end
	local camPos = camCtrl.FocusPos + (camRot * Vector3.new(0, 14, camCtrl.Dist)) + shakeVec
	local lookAtTarget = camCtrl.FocusPos + Vector3.new(0, 3, 0) + shakeVec * 0.4
	camera.CFrame = CFrame.lookAt(camPos, lookAtTarget)
end)
end)() -- End Section 11 scope

StateSyncEvent.OnClientEvent:Connect(function(newState: any)
	local wasSetup = currentState.HasCompletedSetup
	local wasInArena = (diepHUD.WasInSpaceArena == true)
	local nowInArena = (newState.InSpaceArena == true)
	currentState = newState
	diepHUD.WasInSpaceArena = nowInArena

	if nowInArena ~= wasInArena then
		lastDroneSignature = ""
		if diepHUD.ResetCameraAndControls then
			diepHUD.ResetCameraAndControls()
		end
	end

	if nowInArena and (not wasInArena) then
		-- Just launched into Space Arena from Walkable Hub!
		localPlanetPos = newState.PlanetPosition or Vector3.new(0, 48, 480)
		localVelocity = Vector3.zero
		diepHUD.RecoilVel = Vector3.zero
		diepHUD.PlayKenneySFX("doorOpen_000.ogg", 0.45, 1.0)
	elseif not nowInArena then
		-- Walkable Hub Observation Deck: keep Roblox native camera & uncaptured mouse
		localVelocity = Vector3.zero
		diepHUD.RecoilVel = Vector3.zero
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		if camera then
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = userSettings.BaseFOV
		end
	elseif newState.PlanetPosition and (not wasSetup or (newState.PlanetPosition - localPlanetPos).Magnitude > 85) then
		localPlanetPos = newState.PlanetPosition
	end

	-- Auto-open [Q] Diep.io 8-Stat Upgrade bar when earning Upgrade Points in Space Arena
	local upgPts = newState.UpgradePoints or 0
	if upgPts <= 0 then
		diepHUD.LastAutoOpenPts = 0
	elseif nowInArena and upgPts > (diepHUD.LastAutoOpenPts or 0) then
		diepHUD.LastAutoOpenPts = upgPts
		if toggleQUpgradePopup then
			toggleQUpgradePopup(true)
		end
	end

	refreshUI()
end)

-- ============================================================================
-- 12. EXCLUSIVE DEVELOPER ADMIN CONSOLE (Fintanfire & pizqwe ONLY)
-- ============================================================================
;(function()
	if not PlanetConfig.IsAdminPlayer(localPlayer) then
		return
	end

	local AdminCommandEvent = Remotes:WaitForChild("AdminCommand") :: RemoteEvent

	local adminToggleBtn = Instance.new("TextButton")
	adminToggleBtn.Name = "DevAdminToggleBtn"
	adminToggleBtn.Size = UDim2.new(0, 132, 0, 34)
	adminToggleBtn.AnchorPoint = Vector2.new(1, 1)
	adminToggleBtn.Position = UDim2.new(1, -14, 1, -58)
	adminToggleBtn.Text = ""
	adminToggleBtn.ZIndex = 12
	adminToggleBtn.Parent = inGameHUD
	local adminBtnStroke = UITheme.StyleBevelButton(adminToggleBtn, "Slate", 10)
	adminBtnStroke.Color = Color3.fromRGB(238, 198, 88)
	diepHUD.AdminToggleBtn = adminToggleBtn

	local keyIcon = Instance.new("ImageLabel")
	keyIcon.Size = UDim2.new(0, 16, 0, 16)
	keyIcon.Position = UDim2.new(0, 10, 0.5, -8)
	keyIcon.BackgroundTransparency = 1
	keyIcon.Image = CUSTOM_UI_ICONS.GearWhite
	keyIcon.ImageColor3 = Color3.fromRGB(245, 208, 96)
	keyIcon.ScaleType = Enum.ScaleType.Fit
	keyIcon.ZIndex = 14
	keyIcon.Parent = adminToggleBtn

	local adminBtnLbl = Instance.new("TextLabel")
	adminBtnLbl.Size = UDim2.new(1, -38, 1, -2)
	adminBtnLbl.Position = UDim2.new(0, 32, 0, 0)
	adminBtnLbl.BackgroundTransparency = 1
	adminBtnLbl.Text = "ADMIN [F2]"
	adminBtnLbl.TextColor3 = Color3.fromRGB(245, 224, 152)
	adminBtnLbl.Font = Enum.Font.GothamBlack
	adminBtnLbl.TextSize = 11
	adminBtnLbl.TextXAlignment = Enum.TextXAlignment.Left
	adminBtnLbl.ZIndex = 14
	adminBtnLbl.Parent = adminToggleBtn

	local adminFrame = Instance.new("TextButton")
	adminFrame.Name = "DevAdminConsoleFrame"
	adminFrame.Size = UDim2.new(0, 480, 0, 404)
	adminFrame.AnchorPoint = Vector2.new(1, 1)
	adminFrame.Position = UDim2.new(1, -14, 1, -110)
	adminFrame.Text = ""
	adminFrame.AutoButtonColor = false
	adminFrame.Active = true
	adminFrame.Visible = false
	adminFrame.ZIndex = 20
	adminFrame.Parent = inGameHUD
	UITheme.StyleSlatePanel(adminFrame, 16)

	UITheme.BuildBlueHeaderBar(adminFrame, "OWNER ADMIN CONSOLE", 38, function()
		playSFX(sfxClick, 0.25)
		adminFrame.Visible = false
	end)

	local adminScroll = Instance.new("ScrollingFrame")
	adminScroll.Size = UDim2.new(1, -20, 1, -48)
	adminScroll.Position = UDim2.new(0, 10, 0, 38)
	adminScroll.BackgroundTransparency = 1
	adminScroll.BorderSizePixel = 0
	adminScroll.ScrollBarThickness = 5
	adminScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	adminScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	adminScroll.ZIndex = 21
	adminScroll.Parent = adminFrame

	local sList = Instance.new("UIListLayout")
	sList.Padding = UDim.new(0, 8)
	sList.SortOrder = Enum.SortOrder.LayoutOrder
	sList.Parent = adminScroll

	local function addAdminSection(order: number, titleText: string, buttons: { { Label: string, Palette: string, Action: () -> () } })
		local hdr = Instance.new("TextLabel")
		hdr.LayoutOrder = order
		hdr.Size = UDim2.new(1, -8, 0, 18)
		hdr.BackgroundTransparency = 1
		hdr.Text = titleText
		hdr.TextColor3 = Color3.fromRGB(205, 232, 255)
		hdr.Font = Enum.Font.GothamBlack
		hdr.TextSize = 11
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.ZIndex = 22
		hdr.Parent = adminScroll
		addTextStroke(hdr, 1.4, UITheme.Outline)

		local gridHolder = Instance.new("Frame")
		gridHolder.LayoutOrder = order + 1
		gridHolder.Size = UDim2.new(1, -8, 0, 36)
		gridHolder.AutomaticSize = Enum.AutomaticSize.Y
		gridHolder.BackgroundTransparency = 1
		gridHolder.ZIndex = 21
		gridHolder.Parent = adminScroll

		local gl = Instance.new("UIGridLayout")
		gl.CellSize = UDim2.new(0, 144, 0, 36)
		gl.CellPadding = UDim2.new(0, 6, 0, 6)
		gl.HorizontalAlignment = Enum.HorizontalAlignment.Left
		gl.Parent = gridHolder

		for _, def in ipairs(buttons) do
			local b = Instance.new("TextButton")
			b.Text = def.Label
			b.Font = Enum.Font.GothamBlack
			b.TextSize = 10
			b.TextWrapped = true
			b.ZIndex = 22
			b.Parent = gridHolder
			UITheme.StyleBevelButton(b, def.Palette, 8)
			b.MouseButton1Click:Connect(function()
				playSFX(sfxUpgrade, 0.35)
				def.Action()
			end)
		end
	end

	addAdminSection(1, "1. SWITCH MAIN DRONE (ALL TIERS & ARCHETYPES)", {
		{ Label = "Basic Drone", Palette = "Ice", Action = function() AdminCommandEvent:FireServer("SetClass", "BasicDrone") end },
		{ Label = "T1 Rapid (Fast)", Palette = "Teal", Action = function() AdminCommandEvent:FireServer("SetClass", "RapidPulse") end },
		{ Label = "T1 Heavy (Big)", Palette = "Gold", Action = function() AdminCommandEvent:FireServer("SetClass", "HeavyCannon") end },
		{ Label = "T1 Long-Range", Palette = "Teal", Action = function() AdminCommandEvent:FireServer("SetClass", "LongRangeScout") end },
		{ Label = "T1 Spread (5x)", Palette = "Pink", Action = function() AdminCommandEvent:FireServer("SetClass", "SpreadShot") end },
		{ Label = "T1 Sticky Bomb", Palette = "Gold", Action = function() AdminCommandEvent:FireServer("SetClass", "StickyBomber") end },
		{ Label = "T3 Triplet", Palette = "Teal", Action = function() AdminCommandEvent:FireServer("SetClass", "TripletDrone") end },
		{ Label = "T3 Annihilator", Palette = "Gold", Action = function() AdminCommandEvent:FireServer("SetClass", "AnnihilatorDrone") end },
		{ Label = "T3 Hybrid", Palette = "Red", Action = function() AdminCommandEvent:FireServer("SetClass", "HybridDrone") end },
		{ Label = "T3 Stalker (Cloak)", Palette = "Slate", Action = function() AdminCommandEvent:FireServer("SetClass", "StalkerDrone") end },
		{ Label = "T3 Octo (360)", Palette = "Pink", Action = function() AdminCommandEvent:FireServer("SetClass", "OctoDrone") end },
		{ Label = "T3 Mega C4", Palette = "Gold", Action = function() AdminCommandEvent:FireServer("SetClass", "MegaC4Drone") end },
	})

	addAdminSection(3, "2. DIEP.IO LEVELS & FLEET PRESETS", {
		{ Label = "Lv.5 (Tier 1)", Palette = "Teal", Action = function() AdminCommandEvent:FireServer("SetLevel", 5) end },
		{ Label = "Lv.15 (Tier 2)", Palette = "Gold", Action = function() AdminCommandEvent:FireServer("SetLevel", 15) end },
		{ Label = "Lv.30 (Tier 3)", Palette = "Pink", Action = function() AdminCommandEvent:FireServer("SetLevel", 30) end },
		{ Label = "Lv.45 (33 Pts)", Palette = "Gold", Action = function() AdminCommandEvent:FireServer("SetLevel", 45) end },
		{ Label = "Equip All 5 T1", Palette = "Teal", Action = function() AdminCommandEvent:FireServer("EquipAll5Paths") end },
		{ Label = "Reset Lv.1 Basic", Palette = "Red", Action = function() AdminCommandEvent:FireServer("ResetAllLv1") end },
	})

	addAdminSection(5, "3. ARENA, SHAPES, STATS & ECONOMY", {
		{ Label = "Enter Space", Palette = "Teal", Action = function() AdminCommandEvent:FireServer("EnterSpace") end },
		{ Label = "Return Hub", Palette = "Ice", Action = function() AdminCommandEvent:FireServer("GoHub") end },
		{
			Label = "Spawn Shapes + Boss",
			Palette = "Gold",
			Action = function()
				local cam = Workspace.CurrentCamera
				local fwd = cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1)
				AdminCommandEvent:FireServer("SpawnRogueCore", Vector3.new(fwd.X, 0, fwd.Z))
			end,
		},
		{ Label = "Max 8 Stats (7/7)", Palette = "Pink", Action = function() AdminCommandEvent:FireServer("BoostCombatStats") end },
		{ Label = "Reset 8 Stats", Palette = "Slate", Action = function() AdminCommandEvent:FireServer("ResetCombatStats") end },
		{ Label = "+10K Ore & Gems", Palette = "Gold", Action = function() AdminCommandEvent:FireServer("GiveResources") end },
		{ Label = "Summon World Boss", Palette = "Red", Action = function() AdminCommandEvent:FireServer("SpawnWorldBoss") end },
		{
			Label = "Trigger Sky Event",
			Palette = "Teal",
			Action = function()
				local anchor = currentState.InSpaceArena and localPlanetPos or Vector3.new(0, 60000, 0)
				diepHUD.TriggerCosmicSkyEvent(anchor)
			end,
		},
		{ Label = "Clear Test Passes", Palette = "Slate", Action = function() AdminCommandEvent:FireServer("ClearOwnedGamepasses") end },
	})

	local function toggleAdmin()
		playSFX(sfxClick, 0.25)
		adminFrame.Visible = not adminFrame.Visible
	end

	adminToggleBtn.MouseButton1Click:Connect(toggleAdmin)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if (not gameProcessed) and input.KeyCode == Enum.KeyCode.F2 then
			toggleAdmin()
		end
	end)
end)()

refreshUI()
RequestInitialStateEvent:FireServer()
