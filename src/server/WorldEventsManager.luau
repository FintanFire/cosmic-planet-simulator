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

type BossHooks = {
	SyncRemote: RemoteEvent,
	NotificationRemote: RemoteEvent,
	SoundCueRemote: RemoteEvent,
	DroneBeamFXRemote: RemoteEvent,
	IsPlayerInArena: (Player) -> boolean,
	GetPlayerPlanetPos: (Player) -> Vector3?,
	GetPlayerPlanetModel: (Player) -> Model?,
	DamagePlayer: (Player, number, string) -> (),
	OnPlayerHitBoss: (Player, number) -> (),
	OnBossDefeated: (killer: Player?, template: any, contributions: { [number]: number }, totalDmg: number) -> (),
}

local BOSS_COOLDOWN_SEC = 180
local INITIAL_WAIT_SEC = 65
local WARNING_SEC = 15
local ACTIVE_DURATION_SEC = 150
local CENTER_POS = Vector3.new(0, 48, 0)
local ORBIT_RADIUS = 178

local state = {
	Phase = "Cooldown" :: "Cooldown" | "Warning" | "Active",
	Countdown = INITIAL_WAIT_SEC,
	TemplateIdx = 1,
	Model = nil :: Model?,
	Root = nil :: BasePart?,
	CoreGlow = nil :: BasePart?,
	Rings = {} :: { BasePart },
	BillboardHPFill = nil :: Frame?,
	BillboardHPLabel = nil :: TextLabel?,
	HP = 0,
	MaxHP = 1,
	Angle = 0,
	Position = CENTER_POS + Vector3.new(ORBIT_RADIUS, 0, 0),
	AttackCooldown = 3.5,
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
	state.BillboardHPFill = nil
	state.BillboardHPLabel = nil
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

	-- Armored Octahedron Pylons
	for _, dir in ipairs({
		Vector3.new(1, 0, 0),
		Vector3.new(-1, 0, 0),
		Vector3.new(0, 1, 0),
		Vector3.new(0, -1, 0),
		Vector3.new(0, 0, 1),
		Vector3.new(0, 0, -1),
	}) do
		makeBossPart({
			Name = "BossPylon",
			Size = Vector3.new(7, 7, 7),
			CFrame = CFrame.lookAt(startPos + dir * 13.5, startPos + dir * 24) * CFrame.Angles(math.rad(45), math.rad(45), 0),
			Color = coreCol:Lerp(Color3.fromRGB(30, 34, 48), 0.45),
			Material = Enum.Material.Basalt,
			Parent = m,
		})
	end

	-- Triple Counter-Rotating Plasma Halo Rings
	state.Rings = {}
	for rIdx = 1, 3 do
		local ringDiam = 34 + rIdx * 8
		local ringPart = makeBossPart({
			Name = "BossShieldRing_" .. rIdx,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.85, ringDiam, ringDiam),
			CFrame = CFrame.new(startPos) * CFrame.Angles(math.rad(rIdx * 32), math.rad(rIdx * 48), math.rad(90)),
			Color = (rIdx % 2 == 1) and ringCol or coreCol,
			Material = Enum.Material.Neon,
			Transparency = 0.58,
			Parent = m,
		})
		table.insert(state.Rings, ringPart)
	end

	-- World Boss Billboard Overhead Sign
	local bb = Instance.new("BillboardGui")
	bb.Name = "BossOverheadGui"
	bb.Size = UDim2.new(0, 280, 0, 62)
	bb.StudsOffset = Vector3.new(0, 26, 0)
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
	barTrack.Size = UDim2.new(1, -16, 0, 22)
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
	hpLbl.Text = string.format("%s / %s HP", PlanetConfig.FormatNumber(template.MaxHP), PlanetConfig.FormatNumber(template.MaxHP))
	hpLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	hpLbl.Font = Enum.Font.GothamBlack
	hpLbl.TextSize = 12
	hpLbl.ZIndex = 2
	hpLbl.Parent = barTrack
	state.BillboardHPLabel = hpLbl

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

function WorldEventsManager.ForceSpawnNextBoss()
	if state.Phase == "Active" then
		return
	end
	state.Phase = "Warning"
	state.Countdown = 4
	broadcastSync()
end

function WorldEventsManager.ApplyDamage(attacker: Player?, rawDmg: number): (number, boolean)
	if state.Phase ~= "Active" or not state.Model or state.HP <= 0 then
		return 0, false
	end
	local dmg = math.max(1, math.floor(rawDmg + 0.5))
	state.HP = math.max(0, state.HP - dmg)

	if attacker then
		state.DamageByPlayer[attacker.UserId] = (state.DamageByPlayer[attacker.UserId] or 0) + dmg
		if activeHooks and activeHooks.OnPlayerHitBoss then
			activeHooks.OnPlayerHitBoss(attacker, dmg)
		end
	end

	if state.BillboardHPFill then
		state.BillboardHPFill.Size = UDim2.fromScale(math.clamp(state.HP / math.max(1, state.MaxHP), 0, 1), 1)
	end
	if state.BillboardHPLabel then
		state.BillboardHPLabel.Text = string.format(
			"%s / %s HP",
			PlanetConfig.FormatNumber(state.HP),
			PlanetConfig.FormatNumber(state.MaxHP)
		)
	end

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
					string.format("🔥 WORLD BOSS ACTIVE: Defeat %s at Center Nest for massive XP & Gems!", tmpl.Name),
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

		-- Active Boss Phase: Orbit & Rotate Rings + Telegraphed Barrage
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
				-- Translate core parts and gently spin shield rings
				for _, child in ipairs(state.Model:GetChildren()) do
					if child:IsA("BasePart") then
						child.CFrame = child.CFrame + deltaMove
					end
				end
				for rIdx, ring in ipairs(state.Rings) do
					if ring and ring.Parent then
						ring.CFrame = CFrame.new(state.Position)
							* CFrame.Angles(state.Angle * (0.9 + rIdx * 0.35), state.Angle * (rIdx * 0.65), math.rad(90))
					end
				end
			end

			-- Boss Plasma Attack against nearby in-arena players every 4.2s
			state.AttackCooldown -= dt
			if state.AttackCooldown <= 0 then
				state.AttackCooldown = 4.2
				local tmpl = templates[state.TemplateIdx] or templates[1]
				local ringCol = resolveColor(tmpl.RingColor, Color3.fromRGB(255, 145, 58))
				local hitsSent = 0
				for _, plr in ipairs(Players:GetPlayers()) do
					if hooks.IsPlayerInArena(plr) then
						local pPos = hooks.GetPlayerPlanetPos(plr)
						if pPos and (pPos - state.Position).Magnitude <= 235 then
							hitsSent += 1
							local pModel = hooks.GetPlayerPlanetModel(plr)
							local shotDir = (pPos - state.Position)
							local dirUnit = (shotDir.Magnitude > 0.1) and shotDir.Unit or Vector3.new(0, 0, -1)
							hooks.DroneBeamFXRemote:FireAllClients(-999, pModel, tmpl.AttackDamage, false, pPos, {
								Style = "HeavySlug",
								DroneUid = "WorldBoss",
								BeamColor = ringCol,
								BulletRadius = 3.2,
								BulletSpeed = 165,
								OriginPos = state.Position,
								Bullets = {
									{
										Dir = dirUnit,
										HitPos = pPos,
										TargetModel = pModel,
									},
								},
							})
							hooks.DamagePlayer(plr, tmpl.AttackDamage, tmpl.Name)
							if hitsSent >= 2 then
								break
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
