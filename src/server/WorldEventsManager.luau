--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlanetConfig = require(Shared:WaitForChild("PlanetConfig"))

local WorldEventsManager = {}

export type BossTarget = {
	Model: Model,
	Root: BasePart,
	Id: string,
	Name: string,
	HP: number,
	MaxHP: number,
	Position: Vector3,
}

export type PylonEntry = {
	Index: number,
	Model: Model,
	Root: BasePart,
	Crystal: BasePart,
	HPFill: Frame,
	HP: number,
	MaxHP: number,
	BaseDir: Vector3,
	Alive: boolean,
}

type BossHooks = {
	SyncRemote: RemoteEvent,
	NotificationRemote: RemoteEvent,
	SoundCueRemote: RemoteEvent,
	DroneBeamFXRemote: RemoteEvent,
	BossTelegraphRemote: RemoteEvent,
	IsPlayerInArena: (Player) -> boolean,
	GetPlayerPlanetPos: (Player) -> Vector3?,
	GetPlayerPlanetModel: (Player) -> Model?,
	DamagePlayer: (Player, number, string) -> (),
	OnPlayerHitBoss: (Player, number) -> (),
	OnPylonDestroyed: (attacker: Player?, remainingPylons: number, pos: Vector3) -> (),
	OnBossDefeated: (killer: Player?, template: any, contributions: { [number]: number }, totalDmg: number) -> (),
}

local BOSS_COOLDOWN_SEC = 180
local INITIAL_WAIT_SEC = 65
local WARNING_SEC = 15
local ACTIVE_DURATION_SEC = 150
local CENTER_POS = Vector3.new(0, 48, 0)
local ORBIT_RADIUS = 178
local PYLON_MAX_HP = 850

local state = {
	Phase = "Cooldown" :: "Cooldown" | "Warning" | "Active",
	Countdown = INITIAL_WAIT_SEC,
	TemplateIdx = 1,
	Model = nil :: Model?,
	Root = nil :: BasePart?,
	CoreGlow = nil :: BasePart?,
	Rings = {} :: { Model },
	Pylons = {} :: { PylonEntry },
	BillboardHPFill = nil :: Frame?,
	BillboardHPLabel = nil :: TextLabel?,
	HP = 0,
	MaxHP = 1,
	Angle = 0,
	Position = CENTER_POS + Vector3.new(ORBIT_RADIUS, 0, 0),
	AttackCooldown = 3.5,
	AttackCycle = 0,
	DamageByPlayer = {} :: { [number]: number },
	LastSyncAt = 0,
}

local activeHooks: BossHooks? = nil

local function resolveColor(rgb: { number }, fallback: Color3): Color3
	if type(rgb) == "table" and #rgb >= 3 then
		return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end
	return fallback
end

local function makeBossPart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Massless = true
	p.Material = Enum.Material.Slate
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	return p
end

local function destroyBossModel()
	if state.Model and state.Model.Parent then
		state.Model:Destroy()
	end
	state.Model = nil
	state.Root = nil
	state.CoreGlow = nil
	state.Rings = {}
	state.Pylons = {}
	state.BillboardHPFill = nil
	state.BillboardHPLabel = nil
end

local function countAlivePylons(): number
	local alive = 0
	for _, p in ipairs(state.Pylons) do
		if p.Alive then
			alive += 1
		end
	end
	return alive
end

local function updateBossBillboard()
	local alive = countAlivePylons()
	if state.BillboardHPFill then
		state.BillboardHPFill.Size = UDim2.fromScale(math.clamp(state.HP / math.max(1, state.MaxHP), 0, 1), 1)
	end
	if state.BillboardHPLabel then
		local shieldTag = (alive > 0) and string.format("🛡️ %d/6", alive) or "🔥 BROKEN!"
		state.BillboardHPLabel.Text = string.format(
			"%s / %s HP  •  %s",
			PlanetConfig.FormatNumber(state.HP),
			PlanetConfig.FormatNumber(state.MaxHP),
			shieldTag
		)
	end
end

local function spawnBossModel(template: any)
	destroyBossModel()

	local coreCol = resolveColor(template.CoreColor, Color3.fromRGB(255, 145, 38))
	local ringCol = resolveColor(template.RingColor, Color3.fromRGB(255, 222, 65))
	local darkArmor = coreCol:Lerp(Color3.fromRGB(16, 18, 28), 0.72)

	local m = Instance.new("Model")
	m.Name = "CosmicWorldBoss"
	m:SetAttribute("IsWorldBoss", true)
	m:SetAttribute("BossId", template.Id)
	m:SetAttribute("BossName", template.Name)
	pcall(function()
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)

	local startPos = CENTER_POS + Vector3.new(ORBIT_RADIUS, 0, 0)
	state.Position = startPos
	state.Angle = 0
	state.AttackCycle = 0

	local root = makeBossPart({
		Name = "BossRoot",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(26, 26, 26),
		CFrame = CFrame.new(startPos),
		Color = darkArmor,
		Material = Enum.Material.Basalt,
		Parent = m,
	})
	m.PrimaryPart = root
	state.Root = root

	local core = makeBossPart({
		Name = "BossReactorCore",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(20, 20, 20),
		CFrame = CFrame.new(startPos),
		Color = coreCol,
		Material = Enum.Material.Neon,
		Transparency = 0.12,
		Parent = m,
	})
	state.CoreGlow = core

	-- 6 Destructible Weakpoint Shield Pylons Orbiting Boss Core!
	state.Pylons = {}
	local pylonDirs = {
		Vector3.new(1, 0, 0),
		Vector3.new(-1, 0, 0),
		Vector3.new(0, 0, 1),
		Vector3.new(0, 0, -1),
		Vector3.new(0.7, 0.7, 0).Unit,
		Vector3.new(-0.7, -0.7, 0).Unit,
	}
	for idx, dir in ipairs(pylonDirs) do
		local pPos = startPos + dir * 22
		local pModel = Instance.new("Model")
		pModel.Name = "BossPylon_" .. idx
		pModel:SetAttribute("IsBossPylon", true)
		pModel:SetAttribute("PylonIndex", idx)
		pModel:SetAttribute("HP", PYLON_MAX_HP)
		pModel:SetAttribute("MaxHP", PYLON_MAX_HP)

		local pShell = makeBossPart({
			Name = "PylonArmor",
			Size = Vector3.new(8.5, 8.5, 8.5),
			CFrame = CFrame.lookAt(pPos, pPos + dir * 10) * CFrame.Angles(math.rad(45), math.rad(45), 0),
			Color = darkArmor,
			Material = Enum.Material.Basalt,
			Parent = pModel,
		})
		pModel.PrimaryPart = pShell

		local pCrystal = makeBossPart({
			Name = "PylonWeakCore",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(5.2, 5.2, 5.2),
			CFrame = CFrame.new(pPos + dir * 2.5),
			Color = Color3.fromRGB(56, 235, 255),
			Material = Enum.Material.Neon,
			Parent = pModel,
		})

		local pBB = Instance.new("BillboardGui")
		pBB.Name = "PylonHPGui"
		pBB.Size = UDim2.new(0, 96, 0, 22)
		pBB.StudsOffset = Vector3.new(0, 7.5, 0)
		pBB.AlwaysOnTop = false
		pBB.MaxDistance = 420
		pBB.Adornee = pShell
		pBB.Parent = pShell

		local pTrack = Instance.new("Frame")
		pTrack.Size = UDim2.fromScale(1, 0.52)
		pTrack.Position = UDim2.fromScale(0, 0.48)
		pTrack.BackgroundColor3 = Color3.fromRGB(16, 22, 38)
		pTrack.Parent = pBB
		local pc = Instance.new("UICorner")
		pc.CornerRadius = UDim.new(0, 4)
		pc.Parent = pTrack

		local pFill = Instance.new("Frame")
		pFill.Size = UDim2.fromScale(1, 1)
		pFill.BackgroundColor3 = Color3.fromRGB(56, 235, 255)
		pFill.Parent = pTrack
		local pfc = Instance.new("UICorner")
		pfc.CornerRadius = UDim.new(0, 4)
		pfc.Parent = pFill

		local pLbl = Instance.new("TextLabel")
		pLbl.Size = UDim2.fromScale(1, 0.48)
		pLbl.BackgroundTransparency = 1
		pLbl.Text = "PYLON"
		pLbl.TextColor3 = Color3.fromRGB(145, 242, 255)
		pLbl.Font = Enum.Font.GothamBlack
		pLbl.TextSize = 9
		pLbl.Parent = pBB

		pModel.Parent = m
		table.insert(state.Pylons, {
			Index = idx,
			Model = pModel,
			Root = pShell,
			Crystal = pCrystal,
			HPFill = pFill,
			HP = PYLON_MAX_HP,
			MaxHP = PYLON_MAX_HP,
			BaseDir = dir,
			Alive = true,
		})
	end

	-- 8 Dark-Basalt Radial Armor Fins framing the Dreadnought Core
	for fIdx = 1, 8 do
		local fAng = ((fIdx - 1) / 8) * math.pi * 2
		local fDir = Vector3.new(math.cos(fAng), (fIdx % 2 == 0) and 0.28 or -0.28, math.sin(fAng)).Unit
		makeBossPart({
			Name = "BossArmorFin_" .. fIdx,
			Size = Vector3.new(4.2, 6.8, 12.5),
			CFrame = CFrame.lookAt(startPos + fDir * 14.2, startPos + fDir * 24) * CFrame.Angles(math.rad(16), 0, 0),
			Color = darkArmor:Lerp(Color3.fromRGB(32, 36, 52), 0.35),
			Material = Enum.Material.Basalt,
			Parent = m,
		})
	end

	-- 2 Hollow Segmented Plasma Gyro-Rings (never flat pancake cylinders!)
	state.Rings = {}
	for rIdx, rSpec in ipairs({
		{ Radius = 24, Segs = 20, Thick = 1.8, Color = ringCol, Tilt = 24 },
		{ Radius = 30, Segs = 24, Thick = 1.4, Color = coreCol, Tilt = -28 },
	}) do
		local ringModel = Instance.new("Model")
		ringModel.Name = "BossGyroRing_" .. rIdx
		local pivot = makeBossPart({
			Name = "RingPivot",
			Size = Vector3.new(0.5, 0.5, 0.5),
			CFrame = CFrame.new(startPos),
			Transparency = 1,
			Parent = ringModel,
		})
		ringModel.PrimaryPart = pivot
		local segLen = ((2 * math.pi * rSpec.Radius) / rSpec.Segs) * 1.12
		for sIdx = 1, rSpec.Segs do
			local a = (sIdx / rSpec.Segs) * math.pi * 2
			makeBossPart({
				Name = "GyroSeg_" .. sIdx,
				Size = Vector3.new(rSpec.Thick, 0.55, segLen),
				CFrame = CFrame.new(startPos) * CFrame.Angles(0, a, 0) * CFrame.new(rSpec.Radius, 0, 0),
				Color = rSpec.Color,
				Material = Enum.Material.Neon,
				Transparency = 0.25,
				Parent = ringModel,
			})
		end
		ringModel:PivotTo(CFrame.new(startPos) * CFrame.Angles(math.rad(rSpec.Tilt), 0, 0))
		ringModel.Parent = m
		table.insert(state.Rings, ringModel)
	end

	-- World Boss Billboard Overhead Sign
	local bb = Instance.new("BillboardGui")
	bb.Name = "BossOverheadGui"
	bb.Size = UDim2.new(0, 300, 0, 64)
	bb.StudsOffset = Vector3.new(0, 28, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 1200
	bb.LightInfluence = 0
	bb.Adornee = root
	bb.Parent = root

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(14, 10, 22)
	bg.BackgroundTransparency = 0.12
	bg.Parent = bb
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 10)
	cr.Parent = bg
	local st = Instance.new("UIStroke")
	st.Color = ringCol
	st.Thickness = 2.4
	st.Parent = bg

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -12, 0, 24)
	titleLbl.Position = UDim2.new(0, 6, 0, 4)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = "☠️ " .. template.Name
	titleLbl.TextColor3 = ringCol
	titleLbl.Font = Enum.Font.GothamBlack
	titleLbl.TextSize = 15
	titleLbl.Parent = bg

	local barTrack = Instance.new("Frame")
	barTrack.Size = UDim2.new(1, -16, 0, 24)
	barTrack.Position = UDim2.new(0, 8, 0, 32)
	barTrack.BackgroundColor3 = Color3.fromRGB(30, 20, 36)
	barTrack.Parent = bg
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0, 6)
	bc.Parent = barTrack

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = coreCol
	barFill.Parent = barTrack
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0, 6)
	fc.Parent = barFill
	state.BillboardHPFill = barFill

	local hpLbl = Instance.new("TextLabel")
	hpLbl.Size = UDim2.fromScale(1, 1)
	hpLbl.BackgroundTransparency = 1
	hpLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	hpLbl.Font = Enum.Font.GothamBlack
	hpLbl.TextSize = 11
	hpLbl.ZIndex = 2
	hpLbl.Parent = barTrack
	state.BillboardHPLabel = hpLbl

	updateBossBillboard()
	m.Parent = Workspace
	state.Model = m
end

function WorldEventsManager.GetSyncPayload(): { [string]: any }
	local templates = PlanetConfig.WorldBossTemplates or {}
	local tmpl = templates[state.TemplateIdx] or templates[1]
	return {
		Phase = state.Phase,
		Countdown = math.max(0, math.ceil(state.Countdown)),
		BossId = tmpl and tmpl.Id or "SolarDreadnought",
		BossName = tmpl and tmpl.Name or "SOLAR DREADNOUGHT",
		BossTitle = tmpl and tmpl.Title or "Cosmic Titan",
		HP = math.max(0, math.floor(state.HP)),
		MaxHP = math.max(1, state.MaxHP),
		AlivePylons = countAlivePylons(),
		TotalPylons = 6,
		Position = state.Position,
		DamageByPlayer = state.DamageByPlayer,
	}
end

local function broadcastSync()
	if activeHooks and activeHooks.SyncRemote then
		activeHooks.SyncRemote:FireAllClients(WorldEventsManager.GetSyncPayload())
	end
end

function WorldEventsManager.GetActiveBoss(): BossTarget?
	if state.Phase ~= "Active" or not state.Model or not state.Model.Parent or not state.Root or state.HP <= 0 then
		return nil
	end
	local templates = PlanetConfig.WorldBossTemplates or {}
	local tmpl = templates[state.TemplateIdx] or templates[1]
	return {
		Model = state.Model,
		Root = state.Root,
		Id = tmpl and tmpl.Id or "SolarDreadnought",
		Name = tmpl and tmpl.Name or "SOLAR DREADNOUGHT",
		HP = state.HP,
		MaxHP = state.MaxHP,
		Position = state.Position,
	}
end

function WorldEventsManager.GetActivePylons(): { PylonEntry }
	if state.Phase ~= "Active" or not state.Model or not state.Model.Parent then
		return {}
	end
	local list: { PylonEntry } = {}
	for _, p in ipairs(state.Pylons) do
		if p.Alive and p.Model and p.Model.Parent then
			table.insert(list, p)
		end
	end
	return list
end

function WorldEventsManager.ForceSpawnNextBoss()
	if state.Phase == "Active" then
		return
	end
	state.Phase = "Warning"
	state.Countdown = 4
	broadcastSync()
end

function WorldEventsManager.ApplyPylonDamage(attacker: Player?, pylonModel: Model, rawDmg: number): (number, boolean)
	if state.Phase ~= "Active" or not state.Model then
		return 0, false
	end
	local entry: PylonEntry? = nil
	for _, p in ipairs(state.Pylons) do
		if p.Model == pylonModel and p.Alive then
			entry = p
			break
		end
	end
	if not entry then
		return 0, false
	end

	local dmg = math.max(1, math.floor(rawDmg + 0.5))
	entry.HP = math.max(0, entry.HP - dmg)
	entry.Model:SetAttribute("HP", entry.HP)
	entry.HPFill.Size = UDim2.fromScale(math.clamp(entry.HP / math.max(1, entry.MaxHP), 0, 1), 1)

	if attacker then
		state.DamageByPlayer[attacker.UserId] = (state.DamageByPlayer[attacker.UserId] or 0) + dmg
		if activeHooks and activeHooks.OnPlayerHitBoss then
			activeHooks.OnPlayerHitBoss(attacker, dmg)
		end
	end

	local shattered = (entry.HP <= 0)
	if shattered then
		entry.Alive = false
		local shatteredPos = entry.Root.Position
		if entry.Model and entry.Model.Parent then
			entry.Model:Destroy()
		end
		updateBossBillboard()
		if activeHooks and activeHooks.OnPylonDestroyed then
			activeHooks.OnPylonDestroyed(attacker, countAlivePylons(), shatteredPos)
		end
		broadcastSync()
	end

	return dmg, shattered
end

function WorldEventsManager.ApplyDamage(attacker: Player?, rawDmg: number): (number, boolean)
	if state.Phase ~= "Active" or not state.Model or state.HP <= 0 then
		return 0, false
	end
	local alivePylons = countAlivePylons()
	local shieldFactor = math.clamp(1.35 - alivePylons * 0.116, 0.65, 1.35)
	local dmg = math.max(1, math.floor(rawDmg * shieldFactor + 0.5))
	state.HP = math.max(0, state.HP - dmg)

	if attacker then
		state.DamageByPlayer[attacker.UserId] = (state.DamageByPlayer[attacker.UserId] or 0) + dmg
		if activeHooks and activeHooks.OnPlayerHitBoss then
			activeHooks.OnPlayerHitBoss(attacker, dmg)
		end
	end

	updateBossBillboard()

	if state.HP <= 0 then
		local templates = PlanetConfig.WorldBossTemplates or {}
		local tmpl = templates[state.TemplateIdx] or templates[1]
		local totalDmg = 0
		for _, d in pairs(state.DamageByPlayer) do
			totalDmg += d
		end
		local contribCopy = table.clone(state.DamageByPlayer)
		destroyBossModel()
		state.Phase = "Cooldown"
		state.Countdown = BOSS_COOLDOWN_SEC
		state.TemplateIdx = (state.TemplateIdx % math.max(1, #templates)) + 1
		state.DamageByPlayer = {}
		if activeHooks and activeHooks.OnBossDefeated then
			activeHooks.OnBossDefeated(attacker, tmpl, contribCopy, math.max(1, totalDmg))
		end
		broadcastSync()
		return dmg, true
	end

	return dmg, false
end

function WorldEventsManager.Start(hooks: BossHooks)
	activeHooks = hooks
	local templates = PlanetConfig.WorldBossTemplates or {}
	local elapsedAcc = 0

	RunService.Heartbeat:Connect(function(dt: number)
		state.Countdown -= dt
		elapsedAcc += dt

		if state.Phase == "Cooldown" then
			if state.Countdown <= 0 then
				state.Phase = "Warning"
				state.Countdown = WARNING_SEC
				local tmpl = templates[state.TemplateIdx] or templates[1]
				hooks.NotificationRemote:FireAllClients(
					string.format("☠️ %s arriving near Center Nest in %ds!", tmpl.Name, WARNING_SEC),
					Color3.fromRGB(255, 165, 58)
				)
				hooks.SoundCueRemote:FireAllClients("BossWarning", 1.0)
				broadcastSync()
			elseif elapsedAcc >= 1.0 then
				elapsedAcc = 0
				broadcastSync()
			end
			return
		end

		if state.Phase == "Warning" then
			if state.Countdown <= 0 then
				local tmpl = templates[state.TemplateIdx] or templates[1]
				state.Phase = "Active"
				state.Countdown = ACTIVE_DURATION_SEC
				state.HP = tmpl.MaxHP
				state.MaxHP = tmpl.MaxHP
				state.DamageByPlayer = {}
				state.AttackCooldown = 3.0
				spawnBossModel(tmpl)
				hooks.NotificationRemote:FireAllClients(
					string.format("🔥 WORLD BOSS ACTIVE: Shatter 6 Shield Pylons & defeat %s!", tmpl.Name),
					Color3.fromRGB(255, 92, 92)
				)
				hooks.SoundCueRemote:FireAllClients("BossWarning", 1.1)
				broadcastSync()
			elseif elapsedAcc >= 1.0 then
				elapsedAcc = 0
				broadcastSync()
			end
			return
		end

		-- Active Boss Phase: Orbit & Rotate Rings + Dodgable Telegraphed Barrage
		if state.Phase == "Active" then
			if state.Countdown <= 0 then
				destroyBossModel()
				state.Phase = "Cooldown"
				state.Countdown = BOSS_COOLDOWN_SEC
				state.TemplateIdx = (state.TemplateIdx % math.max(1, #templates)) + 1
				state.DamageByPlayer = {}
				hooks.NotificationRemote:FireAllClients(
					"☄️ The Cosmic World Boss warped back into hyperspace!",
					Color3.fromRGB(165, 185, 225)
				)
				broadcastSync()
				return
			end

			state.Angle += dt * 0.24
			local targetPos = CENTER_POS + Vector3.new(
				math.cos(state.Angle) * ORBIT_RADIUS,
				math.sin(state.Angle * 2.2) * 14,
				math.sin(state.Angle) * ORBIT_RADIUS
			)
			local deltaMove = targetPos - state.Position
			state.Position = targetPos

			if state.Model and state.Root then
				for _, child in ipairs(state.Model:GetChildren()) do
					if child:IsA("BasePart") then
						child.CFrame = child.CFrame + deltaMove
					end
				end
				for _, p in ipairs(state.Pylons) do
					if p.Alive and p.Model and p.Model.Parent then
						local spinCF = CFrame.Angles(0, state.Angle * 1.4, 0)
						local dirWorld = spinCF:VectorToWorldSpace(p.BaseDir)
						local pPos = state.Position + dirWorld * 22
						p.Root.CFrame = CFrame.lookAt(pPos, pPos + dirWorld * 10) * CFrame.Angles(math.rad(45), math.rad(45), 0)
						p.Crystal.CFrame = CFrame.new(pPos + dirWorld * 2.5)
					end
				end
				for rIdx, ring in ipairs(state.Rings) do
					if ring and ring.Parent then
						ring:PivotTo(
							CFrame.new(state.Position)
								* CFrame.Angles(state.Angle * (0.65 + rIdx * 0.30), state.Angle * (0.45 * rIdx), math.rad(rIdx == 1 and 24 or -28))
						)
					end
				end
			end

			-- Telegraphed Dodgable Boss Strikes every 4.5s (1.6s dodge window!)
			state.AttackCooldown -= dt
			if state.AttackCooldown <= 0 then
				state.AttackCooldown = 4.5
				state.AttackCycle += 1
				local tmpl = templates[state.TemplateIdx] or templates[1]
				local coreCol = resolveColor(tmpl.CoreColor, Color3.fromRGB(255, 145, 38))
				local ringCol = resolveColor(tmpl.RingColor, Color3.fromRGB(255, 145, 58))

				if state.AttackCycle % 3 == 0 then
					-- Nova Shockwave Telegraph (1.8s warning ring around Boss!)
					local novaRadius = 135
					hooks.BossTelegraphRemote:FireAllClients({
						Kind = "NovaRing",
						Pos = state.Position,
						Radius = novaRadius,
						Duration = 1.8,
						Color = coreCol,
					})
					task.delay(1.8, function()
						if state.Phase ~= "Active" then
							return
						end
						local blastOrigin = state.Position
						for _, plr in ipairs(Players:GetPlayers()) do
							if hooks.IsPlayerInArena(plr) then
								local curPos = hooks.GetPlayerPlanetPos(plr)
								if curPos and (curPos - blastOrigin).Magnitude <= novaRadius then
									hooks.DamagePlayer(plr, math.floor(tmpl.AttackDamage * 1.35), tmpl.Name)
								end
							end
						end
					end)
				else
					-- Targeted Plasma Strikes (1.6s red danger zone players can Shift-boost out of!)
					local hitsSent = 0
					for _, plr in ipairs(Players:GetPlayers()) do
						if hooks.IsPlayerInArena(plr) then
							local pPos = hooks.GetPlayerPlanetPos(plr)
							if pPos and (pPos - state.Position).Magnitude <= 265 then
								hitsSent += 1
								local snapPos = pPos
								local strikeRadius = 44
								hooks.BossTelegraphRemote:FireAllClients({
									Kind = "PlasmaStrike",
									Pos = snapPos,
									Radius = strikeRadius,
									Duration = 1.6,
									Color = ringCol,
								})
								task.delay(1.6, function()
									if state.Phase ~= "Active" then
										return
									end
									local pModel = hooks.GetPlayerPlanetModel(plr)
									local shotDir = (snapPos - state.Position)
									local dirUnit = (shotDir.Magnitude > 0.1) and shotDir.Unit or Vector3.new(0, 0, -1)
									hooks.DroneBeamFXRemote:FireAllClients(-999, nil, 0, false, snapPos, {
										Style = "HeavySlug",
										DroneUid = "WorldBoss",
										BeamColor = ringCol,
										BulletRadius = 3.6,
										BulletSpeed = 240,
										OriginPos = state.Position,
										Bullets = {
											{
												Dir = dirUnit,
												HitPos = snapPos,
												TargetModel = nil,
											},
										},
									})
									if hooks.IsPlayerInArena(plr) then
										local curPos = hooks.GetPlayerPlanetPos(plr)
										if curPos and (curPos - snapPos).Magnitude <= strikeRadius then
											hooks.DamagePlayer(plr, tmpl.AttackDamage, tmpl.Name)
										end
									end
									_ = pModel
								end)
								if hitsSent >= 2 then
									break
								end
							end
						end
					end
				end
			end

			if elapsedAcc >= 0.35 then
				elapsedAcc = 0
				broadcastSync()
			end
		end
	end)
end

return WorldEventsManager
