--!strict
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlanetConfig = require(Shared:WaitForChild("PlanetConfig"))
local PlanetGenerator = require(Shared:WaitForChild("PlanetGenerator"))
local AssetManifest = require(Shared:WaitForChild("AssetManifest"))

local SpaceWorldBuilder = {}

SpaceWorldBuilder.HUB_ORIGIN = Vector3.new(0, 60000, 0)
SpaceWorldBuilder.HUB_LOBBY_SPAWN = Vector3.new(0, 60006, 52)
SpaceWorldBuilder.ARENA_LAUNCH_PAD_POS = Vector3.new(0, 60002.4, -72)
SpaceWorldBuilder.CENTER_NEST_POS = Vector3.new(0, 48, 0)

-- Optional Studio-imported 3D FBX world landmark helper (`ReplicatedStorage.CustomModels`)
local function tryPlaceCustomLandmark(
	modelName: string,
	targetCF: CFrame,
	targetMaxSize: number,
	parent: Instance,
	attrName: string?,
	attrValue: string?
): Model?
	local cloned = PlanetGenerator.TryCloneCustomModel(modelName, targetMaxSize, nil, 0, false)
	if not cloned then
		return nil
	end
	cloned.Name = "CustomLandmark_" .. modelName
	for _, desc in ipairs(cloned:GetDescendants()) do
		if desc:IsA("BasePart") and attrName and attrValue then
			desc:SetAttribute(attrName, attrValue)
		end
	end
	if cloned.PrimaryPart then
		cloned.PrimaryPart.Name = "LandmarkRoot"
		if attrName and attrValue then
			cloned.PrimaryPart:SetAttribute(attrName, attrValue)
		end
	end
	cloned:PivotTo(targetCF)
	cloned.Parent = parent
	return cloned
end

-- Every structural part defaults to matte Slate with 0 reflectance (NO plastic/metallic glare!)
local function makePart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Reflectance = 0
	p.Material = Enum.Material.Slate
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.LeftSurface = Enum.SurfaceType.Smooth
	p.RightSurface = Enum.SurfaceType.Smooth
	p.FrontSurface = Enum.SurfaceType.Smooth
	p.BackSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	if p.Material ~= Enum.Material.Neon then
		p.Reflectance = 0
	end
	return p
end

local function makeWedge(props: { [string]: any }): WedgePart
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.CanCollide = false
	w.CastShadow = false
	w.Reflectance = 0
	w.Material = Enum.Material.Slate
	w.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(w :: any)[k] = v
	end
	if w.Material ~= Enum.Material.Neon then
		w.Reflectance = 0
	end
	return w
end

local function makePersistentModel(name: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	pcall(function()
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	m.Parent = parent
	return m
end

local function makeMachineBillboard(adornee: BasePart, title: string, subtitle: string, color: Color3, offsetY: number, maxDist: number?)
	local bb = Instance.new("BillboardGui")
	bb.Name = "StylizedMachineCallout"
	bb.Size = UDim2.new(0, 260, 0, 56)
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = maxDist or 440
	bb.LightInfluence = 0
	bb.Adornee = adornee
	bb.Parent = adornee

	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, 0, 1, 0)
	bg.BackgroundColor3 = Color3.fromRGB(8, 12, 22)
	bg.BackgroundTransparency = 0.16
	bg.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 1.4
	stroke.Transparency = 0.25
	stroke.Parent = bg

	-- Sleek left vertical accent bar
	local leftBar = Instance.new("Frame")
	leftBar.Size = UDim2.new(0, 4, 1, -12)
	leftBar.Position = UDim2.new(0, 6, 0, 6)
	leftBar.BackgroundColor3 = color
	leftBar.BorderSizePixel = 0
	leftBar.Parent = bg
	local lbc = Instance.new("UICorner")
	lbc.CornerRadius = UDim.new(1, 0)
	lbc.Parent = leftBar

	-- Subtle top specular highlight line
	local topGlow = Instance.new("Frame")
	topGlow.Size = UDim2.new(1, -24, 0, 1)
	topGlow.Position = UDim2.new(0, 12, 0, 0)
	topGlow.BackgroundColor3 = color
	topGlow.BackgroundTransparency = 0.45
	topGlow.BorderSizePixel = 0
	topGlow.Parent = bg

	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, -24, 0, 22)
	t.Position = UDim2.new(0, 16, 0, 6)
	t.BackgroundTransparency = 1
	t.Text = string.upper(title)
	t.TextColor3 = Color3.fromRGB(242, 247, 255)
	t.Font = Enum.Font.GothamBlack
	t.TextSize = 13
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Parent = bg

	local s = Instance.new("TextLabel")
	s.Position = UDim2.new(0, 16, 0, 28)
	s.Size = UDim2.new(1, -24, 0, 22)
	s.BackgroundTransparency = 1
	s.Text = subtitle
	s.TextColor3 = color
	s.Font = Enum.Font.GothamMedium
	s.TextSize = 10
	s.TextWrapped = true
	s.TextXAlignment = Enum.TextXAlignment.Left
	s.Parent = bg
end

-- Attach a crisp PNG Starburst Sprite (`BillboardGui` + `ImageLabel`) for distant stars
local function attachStarPngSprite(parentPart: BasePart, color: Color3, studSize: number, maxDist: number?)
	local bb = Instance.new("BillboardGui")
	bb.Name = "StarPNGSprite"
	bb.Size = UDim2.new(studSize, 0, studSize, 0)
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.MaxDistance = maxDist or 18000
	bb.Adornee = parentPart
	bb.Parent = parentPart

	local img = Instance.new("ImageLabel")
	img.Size = UDim2.new(1, 0, 1, 0)
	img.BackgroundTransparency = 1
	img.Image = "rbxasset://textures/particles/sparkles_main.dds"
	img.ImageColor3 = color
	img.ImageTransparency = 0.12
	img.Parent = bb
end

-- Helper to build a natural multi-part Wood + LeafyGrass tree for the Gaia Bio-Vat Sanctuary
local function buildNaturalTree(parent: Instance, basePos: Vector3, trunkH: number, canopyColor: Color3)
	makePart({
		Name = "TreeTrunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(trunkH, 2.8, 2.8),
		CFrame = CFrame.new(basePos + Vector3.new(0, trunkH * 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(102, 68, 38),
		Material = Enum.Material.Wood,
		Parent = parent,
	})
	makePart({
		Name = "TreeCanopyLow",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(12, 7.5, 12),
		CFrame = CFrame.new(basePos + Vector3.new(0, trunkH + 1.5, 0)),
		Color = canopyColor,
		Material = Enum.Material.LeafyGrass,
		Parent = parent,
	})
	makePart({
		Name = "TreeCanopyHigh",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(8.5, 6, 8.5),
		CFrame = CFrame.new(basePos + Vector3.new(0, trunkH + 5.5, 0)),
		Color = canopyColor:Lerp(Color3.fromRGB(185, 225, 130), 0.22),
		Material = Enum.Material.Grass,
		Parent = parent,
	})
end

local cosmosRoot: Model? = nil
local nodesContainer: Model? = nil
local activeChunks: { [string]: { Model: Model, LastTouched: number } } = {}

function SpaceWorldBuilder.BuildCosmos(): Model
	pcall(function()
		(Workspace :: any).StreamingEnabled = false
	end)

	-- Auto-harvest & normalize all Studio-imported FBX/OBJ models into ReplicatedStorage.CustomModels FIRST!
	PlanetGenerator.EnsureCustomModelsRegistry(true)

	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	local spawnLoc = Workspace:FindFirstChildOfClass("SpawnLocation")
	if spawnLoc then
		spawnLoc:Destroy()
	end

	-- ========================================================================
	-- 1. PITCH-BLACK OPEN SPACE SKY + NATURAL MATTE LIGHTING (NO SHINY GLARE!)
	-- ========================================================================
	for _, child in ipairs(Lighting:GetChildren()) do
		child:Destroy()
	end

	Lighting.ClockTime = 14.2
	Lighting.Ambient = Color3.fromRGB(44, 52, 74)
	Lighting.OutdoorAmbient = Color3.fromRGB(58, 70, 96)
	Lighting.Brightness = 1.35
	Lighting.GlobalShadows = true
	Lighting.EnvironmentSpecularScale = 0.08
	Lighting.EnvironmentDiffuseScale = 0.25
	Lighting.FogEnd = 100000
	Lighting.FogStart = 100000

	local sky = Instance.new("Sky")
	sky.Name = "DeepSpaceSkybox"
	sky.SkyboxBk = AssetManifest.Skybox.Bk
	sky.SkyboxDn = AssetManifest.Skybox.Dn
	sky.SkyboxFt = AssetManifest.Skybox.Ft
	sky.SkyboxLf = AssetManifest.Skybox.Lf
	sky.SkyboxRt = AssetManifest.Skybox.Rt
	sky.SkyboxUp = AssetManifest.Skybox.Up
	sky.CelestialBodiesShown = false
	sky.StarCount = 3000
	sky.Parent = Lighting

	-- Soft restrained bloom so only true Neon crystals, engines & stars glow without washing out planets
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.20
	bloom.Size = 18
	bloom.Threshold = 1.45
	bloom.Parent = Lighting

	local colorCorrection = Instance.new("ColorCorrectionEffect")
	colorCorrection.Brightness = 0.0
	colorCorrection.Contrast = 0.08
	colorCorrection.Saturation = 0.10
	colorCorrection.TintColor = Color3.fromRGB(248, 250, 255)
	colorCorrection.Parent = Lighting

	local existingCosmos = Workspace:FindFirstChild("CosmicEnvironment")
	if existingCosmos then
		existingCosmos:Destroy()
	end
	local cosmos = makePersistentModel("CosmicEnvironment", Workspace)
	cosmosRoot = cosmos

	-- ========================================================================
	-- 2. PROPERLY SCATTERED 360° DISTANT STARFIELD (Stars ARE Shiny/Glowing!)
	-- ========================================================================
	local starsModel = makePersistentModel("OpenSpaceStarfield", cosmos)
	local rng = Random.new(20261114)
	local starColors = {
		Color3.fromRGB(255, 252, 245), -- Pure Warm Starlight White
		Color3.fromRGB(210, 232, 255), -- Blue-White B-Type Star
		Color3.fromRGB(255, 232, 175), -- G-Type Solar Yellow
		Color3.fromRGB(255, 195, 135), -- K-Type Amber Star
		Color3.fromRGB(175, 215, 255), -- Sirius Cyan-White
		Color3.fromRGB(245, 195, 225), -- Faint Rose Binary
	}

	-- 650 Uniformly Scattered Stars across the full 3D Celestial Sphere (Tiny Pinpoints + Bright Stars)
	local goldenAngle = math.pi * (3 - math.sqrt(5))
	for i = 1, 650 do
		-- Golden-angle spherical Fibonacci + jitter ensures zero clumping and natural scattering
		local yBase = 1 - ((i - 0.5) / 650) * 2
		local y = math.clamp(yBase + rng:NextNumber(-0.04, 0.04), -0.99, 0.99)
		local rSlice = math.sqrt(math.max(0.001, 1 - y * y))
		local theta = i * goldenAngle + rng:NextNumber(-0.12, 0.12)
		local dir = Vector3.new(math.cos(theta) * rSlice, y, math.sin(theta) * rSlice).Unit

		local dist = rng:NextNumber(5600, 9200)
		local pos = dir * dist
		local sColor = starColors[rng:NextInteger(1, #starColors)]

		local roll = i % 16
		local coreSz = 2.5
		if roll == 0 then
			coreSz = rng:NextNumber(14, 24) -- Major distant star
		elseif roll <= 3 then
			coreSz = rng:NextNumber(6, 11) -- Medium star
		else
			coreSz = rng:NextNumber(2.0, 4.8) -- Tiny pinpoint star
		end

		local starPart: BasePart
		if roll == 0 then
			local customStar = PlanetGenerator.TryCloneCustomModel("Star_CrystalCluster", coreSz * 1.35, sColor, 0.35, false)
			if customStar and customStar.PrimaryPart then
				customStar.Name = "MajorStar_" .. i
				customStar:PivotTo(CFrame.new(pos) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0))
				customStar.Parent = starsModel
				starPart = customStar.PrimaryPart
			else
				if customStar then
					customStar:Destroy()
				end
				starPart = makePart({
					Name = "Star_" .. i,
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(coreSz, coreSz, coreSz),
					CFrame = CFrame.new(pos),
					Color = sColor,
					Material = Enum.Material.Neon,
					Parent = starsModel,
				})
			end
		else
			starPart = makePart({
				Name = "Star_" .. i,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(coreSz, coreSz, coreSz),
				CFrame = CFrame.new(pos),
				Color = sColor,
				Material = Enum.Material.Neon,
				Parent = starsModel,
			})
		end

		if roll == 0 then
			attachStarPngSprite(starPart, sColor, coreSz * 3.8, 22000)
		elseif roll <= 3 then
			attachStarPngSprite(starPart, sColor, coreSz * 2.5, 16000)
		end
	end

	-- Destructible Cosmic Stars are now spawned inside CosmicResourceNodes/SpaceChunk_CosmicStars by EnsureDestructibleStars()

	-- Soft Radial Cosmic Nebula Clouds (deep purple, midnight indigo & cyan washes like Grow a Planet)
	for nIdx, neb in ipairs({
		{ Pos = Vector3.new(3600, 620, -3400), Size = 2800, Col = Color3.fromRGB(64, 28, 132), Transp = 0.86 },
		{ Pos = Vector3.new(-3600, 380, 3300), Size = 3000, Col = Color3.fromRGB(18, 52, 128), Transp = 0.85 },
		{ Pos = Vector3.new(-3200, -540, -3200), Size = 2600, Col = Color3.fromRGB(98, 28, 118), Transp = 0.87 },
		{ Pos = Vector3.new(3300, -480, 3500), Size = 2900, Col = Color3.fromRGB(16, 78, 118), Transp = 0.86 },
	}) do
		local anchor = makePart({
			Name = "NebulaAnchor_" .. nIdx,
			Size = Vector3.new(1, 1, 1),
			CFrame = CFrame.new(neb.Pos),
			Transparency = 1,
			Parent = starsModel,
		})
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.new(neb.Size, 0, neb.Size * 0.78, 0)
		bb.AlwaysOnTop = false
		bb.MaxDistance = 40000
		bb.LightInfluence = 0
		bb.Adornee = anchor
		bb.Parent = anchor

		for layer = 1, 2 do
			local f = Instance.new("ImageLabel")
			local sc = (layer == 1) and 1.0 or 0.62
			f.Size = UDim2.fromScale(sc, sc)
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(0.5, 0.5)
			f.BackgroundTransparency = 1
			f.Image = "rbxasset://textures/particles/smoke_main.dds"
			f.ImageColor3 = (layer == 2) and neb.Col:Lerp(Color3.fromRGB(170, 145, 255), 0.35) or neb.Col
			f.ImageTransparency = (layer == 1) and 0.92 or 0.88
			f.Rotation = nIdx * 47 + layer * 83
			f.Parent = bb
		end
	end

	-- Destructible Ringed Gas Giants (Saturn/Neptune/Jupiter/Amethyst) are spawned inside CosmicResourceNodes/SpaceChunk_RoguePlanets by EnsureBreakablePlanets()

	-- ========================================================================
	-- 3A. CIRCULAR ORBITAL OBSERVATORY HUB DECK (Y = 60000, Isolated Safe Avatar Zone!)
	-- ========================================================================
	local BASALT_DARK = Color3.fromRGB(10, 15, 26)
	local SLATE_MID = Color3.fromRGB(16, 24, 38)
	local CONCRETE_LIGHT = Color3.fromRGB(24, 36, 56)
	local SANDSTONE_TRIM = Color3.fromRGB(185, 152, 76)

	local hubLobby = makePersistentModel("WalkableHubLobby", cosmos)
	local hubCenter = SpaceWorldBuilder.HUB_ORIGIN

	-- Multi-tiered Circular Brushed-Titanium Main Observatory Deck
	makePart({
		Name = "HubMainDeck",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(4, 190, 190),
		CFrame = CFrame.new(hubCenter) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = true,
		Color = SLATE_MID,
		Material = Enum.Material.SmoothPlastic,
		Parent = hubLobby,
	})
	makePart({
		Name = "HubOuterPromenadeRim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2.4, 202, 202),
		CFrame = CFrame.new(hubCenter + Vector3.new(0, -1.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = true,
		Color = CONCRETE_LIGHT,
		Material = Enum.Material.SmoothPlastic,
		Parent = hubLobby,
	})
	makePart({
		Name = "HubDeckUnderbelly",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(10, 146, 146),
		CFrame = CFrame.new(hubCenter + Vector3.new(0, -7, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = true,
		Color = BASALT_DARK,
		Material = Enum.Material.SmoothPlastic,
		Parent = hubLobby,
	})
	-- Warm Gold Compass Inlay Ring & Obsidian Medallion Centerpiece
	makePart({
		Name = "HubCompassGoldRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.42, 62, 62),
		CFrame = CFrame.new(hubCenter + Vector3.new(0, 2.04, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = true,
		Color = SANDSTONE_TRIM,
		Material = Enum.Material.SmoothPlastic,
		Parent = hubLobby,
	})
	makePart({
		Name = "HubCenterPlazaDisc",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.46, 54, 54),
		CFrame = CFrame.new(hubCenter + Vector3.new(0, 2.06, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = true,
		Color = BASALT_DARK,
		Material = Enum.Material.SmoothPlastic,
		Parent = hubLobby,
	})
	makePart({
		Name = "HubCenterGlowRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.48, 30, 30),
		CFrame = CFrame.new(hubCenter + Vector3.new(0, 2.08, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = false,
		Color = Color3.fromRGB(38, 68, 112),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.18,
		Parent = hubLobby,
	})
	-- Rotating Centerpiece Grow-a-Planet Showcase World hovering cleanly above Hub Plaza!
	local centerShowcase = PlanetGenerator.BuildPlanetModel(
		"Nexus Prime",
		{ Biome = "Terrestrial", RingStyle = "None", MoonStyle = "None" },
		nil,
		nil,
		0.58,
		true,
		4
	)
	centerShowcase.Name = "HubCenterShowcasePlanet"
	centerShowcase:PivotTo(CFrame.new(hubCenter + Vector3.new(0, 28, 0)))
	centerShowcase.Parent = hubLobby

	makePart({
		Name = "HubCentralWalkway",
		Size = Vector3.new(20, 0.4, 152),
		CFrame = CFrame.new(hubCenter + Vector3.new(0, 2.1, -6)),
		CanCollide = true,
		Color = CONCRETE_LIGHT,
		Material = Enum.Material.SmoothPlastic,
		Parent = hubLobby,
	})
	makePart({
		Name = "HubCrossWalkwayNorth",
		Size = Vector3.new(146, 0.38, 16),
		CFrame = CFrame.new(hubCenter + Vector3.new(0, 2.08, -26)),
		CanCollide = true,
		Color = CONCRETE_LIGHT,
		Material = Enum.Material.SmoothPlastic,
		Parent = hubLobby,
	})
	makePart({
		Name = "HubCrossWalkwaySouth",
		Size = Vector3.new(146, 0.38, 16),
		CFrame = CFrame.new(hubCenter + Vector3.new(0, 2.08, 26)),
		CanCollide = true,
		Color = CONCRETE_LIGHT,
		Material = Enum.Material.SmoothPlastic,
		Parent = hubLobby,
	})
	for _, xSide in ipairs({ -10.3, 10.3 }) do
		makePart({
			Name = "WalkwayGoldTrim_" .. tostring(xSide),
			Size = Vector3.new(0.32, 0.42, 148),
			CFrame = CFrame.new(hubCenter + Vector3.new(xSide, 2.14, -6)),
			CanCollide = false,
			Color = SANDSTONE_TRIM,
			Material = Enum.Material.SmoothPlastic,
			Parent = hubLobby,
		})
	end

	-- 16 Curved Panoramic Glass Observatory Panels + Dark Metallic Structural Ribs (360° Space Vista!)
	local domeRadius = 94
	local segs = 16
	local segWidth = (2 * math.pi * domeRadius) / segs * 1.03
	for sIdx = 1, segs do
		local a = (sIdx / segs) * math.pi * 2
		local panelPos = hubCenter + Vector3.new(math.cos(a) * domeRadius, 6.2, math.sin(a) * domeRadius)
		makePart({
			Name = "ObservatoryGlass_" .. sIdx,
			Size = Vector3.new(segWidth, 8.4, 0.8),
			CFrame = CFrame.lookAt(panelPos, Vector3.new(hubCenter.X, panelPos.Y, hubCenter.Z)),
			CanCollide = true,
			Color = Color3.fromRGB(130, 195, 240),
			Material = Enum.Material.Glass,
			Transparency = 0.72,
			Parent = hubLobby,
		})
		local ribAng = a + (math.pi / segs)
		local ribPos = hubCenter + Vector3.new(math.cos(ribAng) * domeRadius, 6.6, math.sin(ribAng) * domeRadius)
		makePart({
			Name = "ObservatoryRib_" .. sIdx,
			Size = Vector3.new(2.2, 9.6, 2.4),
			CFrame = CFrame.lookAt(ribPos, Vector3.new(hubCenter.X, ribPos.Y, hubCenter.Z)),
			CanCollide = true,
			Color = BASALT_DARK,
			Material = Enum.Material.Metal,
			Parent = hubLobby,
		})
		makePart({
			Name = "ObservatoryTopCap_" .. sIdx,
			Size = Vector3.new(segWidth, 0.65, 1.5),
			CFrame = CFrame.lookAt(panelPos + Vector3.new(0, 4.4, 0), Vector3.new(hubCenter.X, panelPos.Y + 4.4, hubCenter.Z)),
			CanCollide = true,
			Color = CONCRETE_LIGHT,
			Material = Enum.Material.Metal,
			Parent = hubLobby,
		})
	end

	-- Official Roblox SpawnLocation (Normal Roblox Avatars Spawn & Walk Freely!)
	local lobbySpawn = Instance.new("SpawnLocation")
	lobbySpawn.Name = "HubSpawnLocation"
	lobbySpawn.Anchored = true
	lobbySpawn.CanCollide = true
	lobbySpawn.Neutral = true
	lobbySpawn.Duration = 0
	lobbySpawn.Enabled = true
	lobbySpawn.Transparency = 1
	lobbySpawn.Size = Vector3.new(18, 1, 18)
	lobbySpawn.CFrame = CFrame.new(hubCenter + Vector3.new(0, 2.2, 52))
	lobbySpawn.Color = Color3.fromRGB(48, 130, 225)
	lobbySpawn.Material = Enum.Material.SmoothPlastic
	lobbySpawn.Parent = Workspace

	makePart({
		Name = "SpawnPlatformRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.45, 22, 22),
		CFrame = CFrame.new(hubCenter + Vector3.new(0, 2.18, 52)) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = false,
		Color = Color3.fromRGB(46, 84, 138),
		Material = Enum.Material.SmoothPlastic,
		Parent = hubLobby,
	})

	-- Promenade Holographic Showcase Pedestals (4 crisp cached miniature worlds + sleek drones!)
	for pIdx, showSpec in ipairs({
		{ Offset = Vector3.new(-28, 2.1, 24), Biome = "Terrestrial", DroneId = "TripletDrone", Glow = Color3.fromRGB(64, 176, 132) },
		{ Offset = Vector3.new(28, 2.1, 24), Biome = "Volcanic", DroneId = "RangerDrone", Glow = Color3.fromRGB(198, 108, 62) },
		{ Offset = Vector3.new(-28, 2.1, -24), Biome = "CryoGlacial", DroneId = "AnnihilatorDrone", Glow = Color3.fromRGB(132, 168, 212) },
		{ Offset = Vector3.new(28, 2.1, -24), Biome = "Bioluminescent", DroneId = "OctoDrone", Glow = Color3.fromRGB(64, 198, 168) },
	}) do
		local pedBase = hubCenter + showSpec.Offset
		makePart({
			Name = "HubShowcaseBase_" .. pIdx,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1.8, 10, 10),
			CFrame = CFrame.new(pedBase + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = true,
			Color = BASALT_DARK,
			Material = Enum.Material.Basalt,
			Parent = hubLobby,
		})
		makePart({
			Name = "HubShowcaseRing_" .. pIdx,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.4, 10.4, 10.4),
			CFrame = CFrame.new(pedBase + Vector3.new(0, 1.9, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			Color = showSpec.Glow,
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.2,
			Parent = hubLobby,
		})
		local holoPlanet = PlanetGenerator.BuildPlanetModel(showSpec.Biome, { Biome = showSpec.Biome, RingStyle = "None", MoonStyle = "None" }, nil, nil, 0.26, true, 2)
		holoPlanet:PivotTo(CFrame.new(pedBase + Vector3.new(0, 6.8, 0)))
		holoPlanet.Parent = hubLobby

		local holoDrone = PlanetGenerator.BuildCompanionDroneModel(showSpec.DroneId, false, 4)
		holoDrone:PivotTo(CFrame.new(pedBase + Vector3.new(0, 11.2, 0)) * CFrame.Angles(0, math.rad(pIdx * 45), 0))
		holoDrone.Parent = hubLobby
	end

	-- Corner & Mid-Plaza Lighting Pylons
	for _, offset in ipairs({
		Vector3.new(-82, 2, -82),
		Vector3.new(82, 2, -82),
		Vector3.new(-82, 2, 82),
		Vector3.new(82, 2, 82),
		Vector3.new(-42, 2, 0),
		Vector3.new(42, 2, 0),
	}) do
		local pylonPos = hubCenter + offset
		makePart({
			Name = "HubCornerPylon",
			Size = Vector3.new(3.2, 16, 3.2),
			CFrame = CFrame.new(pylonPos + Vector3.new(0, 8, 0)),
			CanCollide = true,
			Color = BASALT_DARK,
			Material = Enum.Material.Basalt,
			Parent = hubLobby,
		})
		local lamp = makePart({
			Name = "HubCornerLamp",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(4.2, 4.2, 4.2),
			CFrame = CFrame.new(pylonPos + Vector3.new(0, 17, 0)),
			CanCollide = false,
			Color = Color3.fromRGB(185, 232, 255),
			Material = Enum.Material.Neon,
			Parent = hubLobby,
		})
		local hubLight = Instance.new("PointLight")
		hubLight.Color = Color3.fromRGB(220, 240, 255)
		hubLight.Brightness = 1.4
		hubLight.Range = 110
		hubLight.Shadows = false
		hubLight.Parent = lamp
	end

	-- Scenic Outer Vista Around Hub (Imported Suns, Planets & Space Station overlooking the Plaza!)
	local hubSun = PlanetGenerator.BuildCelestialSunModel("Sun_SolarCorona", 150, Color3.fromRGB(255, 195, 65))
	hubSun:PivotTo(CFrame.new(hubCenter + Vector3.new(280, 115, -340)))
	hubSun.Parent = hubLobby

	local hubBlueSun = PlanetGenerator.BuildCelestialSunModel("Sun_BlueSupergiant", 120, Color3.fromRGB(115, 215, 255))
	hubBlueSun:PivotTo(CFrame.new(hubCenter + Vector3.new(-310, 95, -290)))
	hubBlueSun.Parent = hubLobby

	local vistaPlanets: { { Model: Model, BasePos: Vector3, Speed: number } } = {}
	for _, vpSpec in ipairs({
		{ Biome = "Terrestrial", Offset = Vector3.new(-195, 28, -175), Scale = 1.6, Speed = 0.25 },
		{ Biome = "GasGiant", Offset = Vector3.new(205, 36, -165), Scale = 1.85, Speed = -0.20 },
		{ Biome = "Volcanic", Offset = Vector3.new(-215, 18, 120), Scale = 1.35, Speed = 0.30 },
		{ Biome = "CryoGlacial", Offset = Vector3.new(210, 22, 130), Scale = 1.4, Speed = -0.28 },
	}) do
		local pm = PlanetGenerator.BuildPlanetModel("Vista_" .. vpSpec.Biome, { Biome = vpSpec.Biome }, nil, nil, vpSpec.Scale, true)
		local bPos = hubCenter + vpSpec.Offset
		pm:PivotTo(CFrame.new(bPos))
		pm.Parent = hubLobby
		table.insert(vistaPlanets, { Model = pm, BasePos = bPos, Speed = vpSpec.Speed })
	end
	tryPlaceCustomLandmark("SpaceStation", CFrame.new(hubCenter + Vector3.new(0, 75, -245)) * CFrame.Angles(0, math.rad(28), math.rad(8)), 135, hubLobby, nil, nil)

	-- ========================================================================
	-- HUB ZONE 1 (NORTH -72Z): SPACE ARENA LAUNCH GATE
	-- ========================================================================
	local launchPadPos = SpaceWorldBuilder.ARENA_LAUNCH_PAD_POS
	makePart({
		Name = "LaunchGatePedestal",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.5, 28, 28),
		CFrame = CFrame.new(launchPadPos + Vector3.new(0, -0.6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = true,
		Color = BASALT_DARK,
		Material = Enum.Material.Basalt,
		Parent = hubLobby,
	})
	local launchPad = makePart({
		Name = "SpaceArenaLaunchPad",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.9, 20, 20),
		CFrame = CFrame.new(launchPadPos + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = true,
		Color = Color3.fromRGB(56, 235, 195),
		Material = Enum.Material.Neon,
		Parent = hubLobby,
	})
	launchPad:SetAttribute("IsArenaLaunchPad", true)

	local launchPrompt = Instance.new("ProximityPrompt")
	launchPrompt.Name = "LaunchArenaPrompt"
	launchPrompt.ActionText = "LAUNCH INTO SPACE"
	launchPrompt.ObjectText = "Space Arena Warp Gate"
	launchPrompt.KeyboardKeyCode = Enum.KeyCode.E
	launchPrompt.HoldDuration = 0
	launchPrompt.MaxActivationDistance = 18
	launchPrompt.RequiresLineOfSight = false
	launchPrompt:SetAttribute("HubAction", "LaunchArena")
	launchPrompt.Parent = launchPad

	local portalDisc = makePart({
		Name = "LaunchPortalEnergyDisc",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.8, 22, 22),
		CFrame = CFrame.new(launchPadPos + Vector3.new(0, 12, 0)) * CFrame.Angles(0, math.rad(90), 0),
		CanCollide = false,
		Transparency = 0.52,
		Color = Color3.fromRGB(56, 245, 210),
		Material = Enum.Material.Neon,
		Parent = hubLobby,
	})
	local portalLight = Instance.new("PointLight")
	portalLight.Color = Color3.fromRGB(56, 245, 210)
	portalLight.Brightness = 1.6
	portalLight.Range = 55
	portalLight.Parent = portalDisc

	local customHubGate = tryPlaceCustomLandmark(
		"Hub_WarpGate",
		CFrame.new(launchPadPos + Vector3.new(0, 12, 0)),
		34,
		hubLobby,
		"IsArenaLaunchPad",
		"true"
	)
	if not customHubGate then
		local portalRadius = 13
		local pSegs = 20
		local pSegLen = (2 * math.pi * portalRadius) / pSegs * 1.12
		for ps = 1, pSegs do
			local a = (ps / pSegs) * math.pi * 2
			makePart({
				Name = "LaunchArchSeg_" .. ps,
				Size = Vector3.new(pSegLen, 2.8, 2.8),
				CFrame = CFrame.new(launchPadPos + Vector3.new(0, 12, 0)) * CFrame.Angles(0, 0, a) * CFrame.new(0, portalRadius, 0),
				CanCollide = false,
				Color = (ps % 2 == 0) and BASALT_DARK or Color3.fromRGB(56, 215, 255),
				Material = (ps % 2 == 0) and Enum.Material.Basalt or Enum.Material.Neon,
				Parent = hubLobby,
			})
		end
	end
	makeMachineBillboard(
		launchPad,
		"SPACE ARENA LAUNCH GATE",
		"WALK INTO PORTAL OR PRESS [E] TO PLAY!",
		Color3.fromRGB(56, 255, 195),
		22,
		220
	)

	-- Helper for Hub NPC Pad Rings
	local function buildHubPad(name: string, pos: Vector3, diam: number, color: Color3, actionKey: string): Part
		makePart({
			Name = name .. "_Base",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1.0, diam, diam),
			CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = true,
			Color = BASALT_DARK,
			Material = Enum.Material.Basalt,
			Parent = hubLobby,
		})
		local ring = makePart({
			Name = name .. "_Glow",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.45, diam + 2.5, diam + 2.5),
			CFrame = CFrame.new(pos + Vector3.new(0, -0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			Transparency = 0.35,
			Color = color,
			Material = Enum.Material.Neon,
			Parent = hubLobby,
		})
		ring:SetAttribute("HubAction", actionKey)
		return ring
	end

	local function spawnHubNPCAsync(def: PlanetGenerator.HubNPCDef)
		task.spawn(function()
			local npcModel = PlanetGenerator.BuildHubNPCRig(def)
			if npcModel and hubLobby.Parent then
				npcModel.Parent = hubLobby
			end
		end)
	end

	-- ========================================================================
	-- HUB ZONE 2 (EAST -26Z): ROLL DRONES FOUNDRY & ENGINEER AXEL NPC
	-- ========================================================================
	local rollPadPos = hubCenter + Vector3.new(62, 2.3, -26)
	buildHubPad("RollDronesPad", rollPadPos, 18, Color3.fromRGB(255, 195, 58), "RollDrones")
	tryPlaceCustomLandmark("Hub_DroneHangar", CFrame.new(rollPadPos + Vector3.new(12, 8, -4)) * CFrame.Angles(0, math.rad(-90), 0), 28, hubLobby, nil, nil)
	local podColors = {
		Color3.fromRGB(95, 205, 255),
		Color3.fromRGB(75, 235, 155),
		Color3.fromRGB(185, 105, 255),
		Color3.fromRGB(255, 195, 55),
	}
	for pIdx, pCol in ipairs(podColors) do
		local zOff = (pIdx - 2.5) * 4.4
		makePart({
			Name = "HubRollPod_" .. pIdx,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(3.2, 4.2, 3.2),
			CFrame = CFrame.new(rollPadPos + Vector3.new(7, 3.2, zOff)),
			CanCollide = true,
			Color = pCol,
			Material = Enum.Material.Neon,
			Transparency = 0.25,
			Parent = hubLobby,
		})
	end
	spawnHubNPCAsync({
		Id = "RollDrones",
		Name = "Engineer Axel",
		RoleTag = "🛸 ROLL DRONES",
		Subtitle = "Hatch & Upgrade Drones!",
		PromptActionText = "OPEN DRONE SHOP",
		ActionKey = "RollDrones",
		Position = rollPadPos + Vector3.new(-3, 0.5, 0),
		FacingPos = hubCenter + Vector3.new(0, 3, 0),
		ArmorColor = Color3.fromRGB(235, 152, 34),
		VisorColor = Color3.fromRGB(255, 215, 72),
		FaceAssetId = AssetManifest.NPCFaceIds.WinningSmile,
		SkinColor = Color3.fromRGB(246, 206, 170),
		PantsColor = Color3.fromRGB(48, 56, 76),
		ShirtId = AssetManifest.CatalogOutfits.Shirts.RobloxJacket,
		PantsId = AssetManifest.CatalogOutfits.Pants.BlackSneakers,
		HatAccessory = tostring(AssetManifest.CatalogOutfits.Hats.AstronautVisor),
		FaceAccessory = tostring(AssetManifest.CatalogOutfits.Face.BlueNeonVisor),
		BackAccessory = tostring(AssetManifest.CatalogOutfits.Back.CyberJetpackWings),
		ShouldersAccessory = tostring(AssetManifest.CatalogOutfits.Shoulders.SCPRightArmor) .. "," .. tostring(AssetManifest.CatalogOutfits.Shoulders.SCPLeftArmor),
	})

	-- ========================================================================
	-- HUB ZONE 3 (WEST -26Z): LUCKY SPIN WHEEL & LADY FORTUNA NPC
	-- ========================================================================
	local spinPadPos = hubCenter + Vector3.new(-62, 2.3, -26)
	buildHubPad("SpinWheelPad", spinPadPos, 18, Color3.fromRGB(247, 117, 214), "SpinWheel")
	-- Standing 3D 8-Slice Spin Wheel Prop
	local spinWheelModel = makePersistentModel("Hub3DSpinWheel", hubLobby)
	local wheelCenter = spinPadPos + Vector3.new(-7, 9.5, 0)
	local wheelPivot = makePart({
		Name = "WheelPivot",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.6, 2.8, 2.8),
		CFrame = CFrame.new(wheelCenter) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(255, 215, 75),
		Material = Enum.Material.Neon,
		Parent = spinWheelModel,
	})
	spinWheelModel.PrimaryPart = wheelPivot
	makePart({
		Name = "WheelStand",
		Size = Vector3.new(2.0, 9.5, 2.0),
		CFrame = CFrame.new(spinPadPos + Vector3.new(-7, 4.75, 0)),
		CanCollide = true,
		Color = BASALT_DARK,
		Material = Enum.Material.Basalt,
		Parent = hubLobby,
	})
	for sIdx, prize in ipairs(PlanetConfig.SpinWheelPrizes or {}) do
		local a = ((sIdx - 1) / 8) * math.pi * 2
		makePart({
			Name = "WheelSlice_" .. sIdx,
			Size = Vector3.new(0.8, 5.2, 2.6),
			CFrame = CFrame.new(wheelCenter) * CFrame.Angles(a, 0, 0) * CFrame.new(0, 3.4, 0),
			Color = prize.Color,
			Material = Enum.Material.Neon,
			Parent = spinWheelModel,
		})
	end
	spawnHubNPCAsync({
		Id = "SpinWheel",
		Name = "Lady Fortuna",
		RoleTag = "🎡 LUCKY SPIN",
		Subtitle = "Free Spin Every 5 Mins!",
		PromptActionText = "SPIN THE WHEEL",
		ActionKey = "SpinWheel",
		Position = spinPadPos + Vector3.new(3, 0.5, 0),
		FacingPos = hubCenter + Vector3.new(0, 3, 0),
		ArmorColor = Color3.fromRGB(186, 48, 168),
		VisorColor = Color3.fromRGB(255, 130, 228),
		FaceAssetId = AssetManifest.NPCFaceIds.Wink,
		SkinColor = Color3.fromRGB(252, 218, 196),
		PantsColor = Color3.fromRGB(42, 24, 58),
		ShirtId = AssetManifest.CatalogOutfits.Shirts.PastelStarburst,
		PantsId = AssetManifest.CatalogOutfits.Pants.CyberCargos,
		HatAccessory = tostring(AssetManifest.CatalogOutfits.Hats.WhiteRoseCrown),
		HairAccessory = tostring(AssetManifest.CatalogOutfits.Hair.GirlHair),
		FaceAccessory = tostring(AssetManifest.CatalogOutfits.Face.ColorShiftVisor),
		BackAccessory = tostring(AssetManifest.CatalogOutfits.Back.SeraphWing),
	})

	-- ========================================================================
	-- HUB ZONE 4 (WEST +26Z): CODES & FREE BOOSTS ("Commander Nova")
	-- ========================================================================
	local codesPadPos = hubCenter + Vector3.new(-62, 2.3, 26)
	buildHubPad("CodesPad", codesPadPos, 16, Color3.fromRGB(56, 215, 255), "Codes")
	makePart({
		Name = "CodesHoloPillar",
		Size = Vector3.new(3.2, 4.5, 3.2),
		CFrame = CFrame.new(codesPadPos + Vector3.new(-6, 2.25, 0)),
		CanCollide = true,
		Color = BASALT_DARK,
		Material = Enum.Material.Basalt,
		Parent = hubLobby,
	})
	makePart({
		Name = "CodesHoloScreen",
		Size = Vector3.new(0.4, 3.6, 5.4),
		CFrame = CFrame.new(codesPadPos + Vector3.new(-5.5, 6.2, 0)) * CFrame.Angles(0, math.rad(15), 0),
		Color = Color3.fromRGB(56, 225, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		Parent = hubLobby,
	})
	spawnHubNPCAsync({
		Id = "Codes",
		Name = "Commander Nova",
		RoleTag = "🎁 PROMO CODES",
		Subtitle = "Try Code: DIEPIO!",
		PromptActionText = "REDEEM CODES",
		ActionKey = "Codes",
		Position = codesPadPos + Vector3.new(3, 0.5, 0),
		FacingPos = hubCenter + Vector3.new(0, 3, 52),
		ArmorColor = Color3.fromRGB(36, 122, 212),
		VisorColor = Color3.fromRGB(85, 228, 255),
		FaceAssetId = AssetManifest.NPCFaceIds.Confident,
		SkinColor = Color3.fromRGB(240, 200, 168),
		PantsColor = Color3.fromRGB(26, 38, 66),
		ShirtId = AssetManifest.CatalogOutfits.Shirts.CyberBlackJacket,
		PantsId = AssetManifest.CatalogOutfits.Pants.BlackWhiteShoes,
		HatAccessory = tostring(AssetManifest.CatalogOutfits.Hats.CyberHeadphones),
		FaceAccessory = tostring(AssetManifest.CatalogOutfits.Face.GreenNeonVisor),
		ShouldersAccessory = tostring(AssetManifest.CatalogOutfits.Shoulders.SCPRightArmor) .. "," .. tostring(AssetManifest.CatalogOutfits.Shoulders.SCPLeftArmor),
	})

	-- ========================================================================
	-- HUB ZONE 5 (EAST +26Z): JOIN GROUP CHEST & PLAYTIME GIFTS ("Captain Orion")
	-- ========================================================================
	local groupPadPos = hubCenter + Vector3.new(62, 2.3, 26)
	buildHubPad("GroupChestPad", groupPadPos, 16, Color3.fromRGB(72, 235, 138), "GroupRewards")
	-- Golden Group Treasure Chest Prop
	makePart({
		Name = "GroupChestBase",
		Size = Vector3.new(4.8, 2.6, 3.4),
		CFrame = CFrame.new(groupPadPos + Vector3.new(6, 1.5, 0)),
		CanCollide = true,
		Color = Color3.fromRGB(255, 185, 38),
		Material = Enum.Material.SmoothPlastic,
		Parent = hubLobby,
	})
	makePart({
		Name = "GroupChestLid",
		Size = Vector3.new(5.0, 1.4, 3.6),
		CFrame = CFrame.new(groupPadPos + Vector3.new(6, 3.3, 0)),
		Color = Color3.fromRGB(48, 232, 138),
		Material = Enum.Material.Neon,
		Parent = hubLobby,
	})
	spawnHubNPCAsync({
		Id = "GroupRewards",
		Name = "Captain Orion",
		RoleTag = "⭐ GROUP & GIFTS",
		Subtitle = "+250 Gems & Free Spin!",
		PromptActionText = "CLAIM GROUP CHEST & GIFTS",
		ActionKey = "GroupRewards",
		Position = groupPadPos + Vector3.new(-3, 0.5, 0),
		FacingPos = hubCenter + Vector3.new(0, 3, 52),
		ArmorColor = Color3.fromRGB(28, 164, 102),
		VisorColor = Color3.fromRGB(88, 248, 165),
		FaceAssetId = AssetManifest.NPCFaceIds.EpicGrin,
		SkinColor = Color3.fromRGB(235, 192, 152),
		PantsColor = Color3.fromRGB(24, 52, 42),
		ShirtId = AssetManifest.CatalogOutfits.Shirts.CyberWhiteSleeve,
		PantsId = AssetManifest.CatalogOutfits.Pants.SkaterPants,
		HatAccessory = tostring(AssetManifest.CatalogOutfits.Hats.CyberSigilCrown),
		FaceAccessory = tostring(AssetManifest.CatalogOutfits.Face.StylishAviators),
		BackAccessory = tostring(AssetManifest.CatalogOutfits.Back.DivineWingArmor),
		ShouldersAccessory = tostring(AssetManifest.CatalogOutfits.Shoulders.PaladinRightArmor),
	})

	-- ========================================================================
	-- HUB ZONE 6 (NORTH-WEST -54Z): PLANET SKINS MERCHANT ("Astro Tailor")
	-- ========================================================================
	local skinPadPos = hubCenter + Vector3.new(-34, 2.3, -54)
	buildHubPad("PlanetSkinsPad", skinPadPos, 14, Color3.fromRGB(85, 175, 255), "PlanetSkins")
	local previewPlanet = PlanetGenerator.BuildPlanetModel("HubPreviewPlanet", { Biome = "Terrestrial" }, nil, nil, 0.36, true)
	previewPlanet:PivotTo(CFrame.new(skinPadPos + Vector3.new(-5, 9.5, 0)))
	previewPlanet.Parent = hubLobby
	spawnHubNPCAsync({
		Id = "PlanetSkins",
		Name = "Astro Tailor",
		RoleTag = "🪐 PLANET SKINS",
		Subtitle = "9 Imported Planet Worlds!",
		PromptActionText = "CHOOSE PLANET SKIN",
		ActionKey = "PlanetSkins",
		Position = skinPadPos + Vector3.new(2, 0.5, 2),
		FacingPos = hubCenter + Vector3.new(0, 3, 0),
		ArmorColor = Color3.fromRGB(64, 112, 215),
		VisorColor = Color3.fromRGB(115, 215, 255),
		FaceAssetId = AssetManifest.NPCFaceIds.CoolShades,
		SkinColor = Color3.fromRGB(245, 210, 178),
		PantsColor = Color3.fromRGB(32, 42, 68),
		ShirtId = AssetManifest.CatalogOutfits.Shirts.MotoBlue,
		PantsId = AssetManifest.CatalogOutfits.Pants.BlackSneakers,
		HatAccessory = tostring(AssetManifest.CatalogOutfits.Hats.AstronautHelmet),
		FaceAccessory = tostring(AssetManifest.CatalogOutfits.Face.OrangeShades),
		BackAccessory = tostring(AssetManifest.CatalogOutfits.Back.CursedFlames),
	})

	-- ========================================================================
	-- HUB ZONE 7 (NORTH-EAST -54Z): DIEP.IO DRONE CLASS TREE ("Master Diep")
	-- ========================================================================
	local classPadPos = hubCenter + Vector3.new(34, 2.3, -54)
	buildHubPad("ClassTreePad", classPadPos, 14, Color3.fromRGB(255, 105, 85), "DronePath")
	local previewDrone = PlanetGenerator.BuildCompanionDroneModel("OctoDrone", false, 6)
	previewDrone:PivotTo(CFrame.new(classPadPos + Vector3.new(5, 9.0, 0)))
	previewDrone.Parent = hubLobby
	spawnHubNPCAsync({
		Id = "DronePath",
		Name = "Master Diep",
		RoleTag = "🧬 DRONE TREE",
		Subtitle = "Lv.5 -> Lv.15 -> Lv.30 Paths",
		PromptActionText = "OPEN DRONE CLASS TREE",
		ActionKey = "DronePath",
		Position = classPadPos + Vector3.new(-2, 0.5, 2),
		FacingPos = hubCenter + Vector3.new(0, 3, 0),
		ArmorColor = Color3.fromRGB(142, 28, 36),
		VisorColor = Color3.fromRGB(255, 118, 92),
		FaceAssetId = AssetManifest.NPCFaceIds.Determined,
		SkinColor = Color3.fromRGB(242, 202, 166),
		PantsColor = Color3.fromRGB(48, 24, 30),
		ShirtId = AssetManifest.CatalogOutfits.Shirts.CyberVamp,
		PantsId = AssetManifest.CatalogOutfits.Pants.BlackWhiteShoes,
		HatAccessory = tostring(AssetManifest.CatalogOutfits.Hats.AbyssHorns),
		FaceAccessory = tostring(AssetManifest.CatalogOutfits.Face.SamuraiVisor),
		BackAccessory = tostring(AssetManifest.CatalogOutfits.Back.NetheriteSword),
		ShouldersAccessory = tostring(AssetManifest.CatalogOutfits.Shoulders.PaladinRightArmor),
	})

	-- ========================================================================
	-- HUB ZONE 7B (LEFT OF SPAWN): ACADEMY TUTORIAL GUIDE ("Cadet Guide")
	-- ========================================================================
	local guidePadPos = hubCenter + Vector3.new(-24, 2.3, 54)
	buildHubPad("AcademyGuidePad", guidePadPos, 13, Color3.fromRGB(56, 225, 255), "Tutorial")
	spawnHubNPCAsync({
		Id = "TutorialGuide",
		Name = "Cadet Guide",
		RoleTag = "📘 ACADEMY GUIDE",
		Subtitle = "7-Step Tutorial & Free Rewards!",
		PromptActionText = "START / REPLAY TUTORIAL",
		ActionKey = "Tutorial",
		Position = guidePadPos + Vector3.new(0, 0.5, 0),
		FacingPos = hubCenter + Vector3.new(0, 3, 52),
		ArmorColor = Color3.fromRGB(44, 152, 238),
		VisorColor = Color3.fromRGB(92, 235, 255),
		FaceAssetId = AssetManifest.NPCFaceIds.Smile,
		SkinColor = Color3.fromRGB(250, 214, 180),
		PantsColor = Color3.fromRGB(32, 46, 78),
		ShirtId = AssetManifest.CatalogOutfits.Shirts.BluePlaid,
		PantsId = AssetManifest.CatalogOutfits.Pants.SkaterPants,
		HatAccessory = tostring(AssetManifest.CatalogOutfits.Hats.PlumeraCrown),
		HairAccessory = tostring(AssetManifest.CatalogOutfits.Hair.BlondeSpiky),
		FaceAccessory = tostring(AssetManifest.CatalogOutfits.Face.BlueNeonVisor),
		BackAccessory = tostring(AssetManifest.CatalogOutfits.Back.LinkedSwordBack),
	})

	-- ========================================================================
	-- HUB ZONE 7C (NORTH APPROACH): BOUNTY MASTER ("Bounty Master Rex")
	-- ========================================================================
	local contractsPadPos = hubCenter + Vector3.new(19, 2.3, -42)
	buildHubPad("ContractsMasteryPad", contractsPadPos, 14, Color3.fromRGB(255, 188, 52), "Contracts")
	spawnHubNPCAsync({
		Id = "ContractsMaster",
		Name = "Bounty Master Rex",
		RoleTag = "🎯 CONTRACTS & MASTERY",
		Subtitle = "Galactic Bounties & Star Buffs!",
		PromptActionText = "OPEN CONTRACTS & MASTERY",
		ActionKey = "Contracts",
		Position = contractsPadPos + Vector3.new(0, 0.5, 0),
		FacingPos = hubCenter + Vector3.new(0, 3, 0),
		ArmorColor = Color3.fromRGB(214, 128, 34),
		VisorColor = Color3.fromRGB(255, 206, 68),
		FaceAssetId = AssetManifest.NPCFaceIds.Chill,
		SkinColor = Color3.fromRGB(224, 182, 144),
		PantsColor = Color3.fromRGB(44, 34, 28),
		ShirtId = AssetManifest.CatalogOutfits.Shirts.CyberBlackJacket,
		PantsId = AssetManifest.CatalogOutfits.Pants.DarkJeans,
		HatAccessory = tostring(AssetManifest.CatalogOutfits.Hats.WickedHorns),
		FaceAccessory = tostring(AssetManifest.CatalogOutfits.Face.BanditMask),
		BackAccessory = tostring(AssetManifest.CatalogOutfits.Back.CursedFlames),
		ShouldersAccessory = tostring(AssetManifest.CatalogOutfits.Shoulders.ScarfWrapArmor),
	})

	-- ========================================================================
	-- HUB ZONE 7D (WEST APPROACH): CHRONO KEEPER ("Daily Calendar & VIP Store")
	-- ========================================================================
	local dailyPadPos = hubCenter + Vector3.new(-19, 2.3, -42)
	buildHubPad("DailyCalendarPad", dailyPadPos, 14, Color3.fromRGB(92, 245, 175), "DailyRewards")
	spawnHubNPCAsync({
		Id = "DailyCalendar",
		Name = "Chrono Keeper",
		RoleTag = "📅 DAILY & STORE",
		Subtitle = "7-Day Login Rewards & VIP!",
		PromptActionText = "OPEN DAILY REWARDS & STORE",
		ActionKey = "DailyRewards",
		Position = dailyPadPos + Vector3.new(0, 0.5, 0),
		FacingPos = hubCenter + Vector3.new(0, 3, 0),
		ArmorColor = Color3.fromRGB(48, 188, 138),
		VisorColor = Color3.fromRGB(92, 255, 188),
		FaceAssetId = AssetManifest.NPCFaceIds.SillyFun,
		SkinColor = Color3.fromRGB(246, 212, 180),
		PantsColor = Color3.fromRGB(28, 42, 64),
		ShirtId = AssetManifest.CatalogOutfits.Shirts.DenimHoodie,
		PantsId = AssetManifest.CatalogOutfits.Pants.BlackSneakers,
		HatAccessory = tostring(AssetManifest.CatalogOutfits.Hats.OverseerWizard) .. "," .. tostring(AssetManifest.CatalogOutfits.Hats.MushroomWizard),
		FaceAccessory = tostring(AssetManifest.CatalogOutfits.Face.ColorShiftVisor),
		BackAccessory = tostring(AssetManifest.CatalogOutfits.Back.DivineWingArmor),
	})

	-- ========================================================================
	-- HUB ZONE 8: PHYSICAL TOP-10 LEADERBOARD MONUMENT (Live Arena - Right)
	-- ========================================================================
	local lbPos = hubCenter + Vector3.new(44, 2.3, 56)
	local lbBoard = makePart({
		Name = "HubLeaderboardBoard",
		Size = Vector3.new(16, 12, 1.5),
		CFrame = CFrame.lookAt(lbPos + Vector3.new(0, 7.2, 0), hubCenter + Vector3.new(0, 7.2, 52)),
		CanCollide = true,
		Color = BASALT_DARK,
		Material = Enum.Material.Basalt,
		Parent = hubLobby,
	})
	makePart({
		Name = "HubLeaderboardFrame",
		Size = Vector3.new(17.2, 13.2, 0.8),
		CFrame = lbBoard.CFrame * CFrame.new(0, 0, 0.15),
		Color = Color3.fromRGB(56, 205, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.55,
		Parent = hubLobby,
	})
	local lbSurf = Instance.new("SurfaceGui")
	lbSurf.Name = "HubLeaderboardSurfaceGui"
	lbSurf.Face = Enum.NormalId.Front
	lbSurf.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	lbSurf.PixelsPerStud = 36
	lbSurf.Parent = lbBoard
	local lbBg = Instance.new("Frame")
	lbBg.Size = UDim2.fromScale(1, 1)
	lbBg.BackgroundColor3 = Color3.fromRGB(12, 18, 34)
	lbBg.Parent = lbSurf
	local lbTitle = Instance.new("TextLabel")
	lbTitle.Name = "Top10Title"
	lbTitle.Size = UDim2.new(1, 0, 0, 44)
	lbTitle.BackgroundColor3 = Color3.fromRGB(42, 95, 165)
	lbTitle.Text = "🏆 TOP PLANETS (LIVE ARENA)"
	lbTitle.TextColor3 = Color3.fromRGB(255, 228, 92)
	lbTitle.Font = Enum.Font.GothamBlack
	lbTitle.TextSize = 24
	lbTitle.Parent = lbBg
	for r = 1, 8 do
		local rowLbl = Instance.new("TextLabel")
		rowLbl.Name = "Row_" .. r
		rowLbl.Size = UDim2.new(1, -24, 0, 38)
		rowLbl.Position = UDim2.new(0, 12, 0, 50 + (r - 1) * 44)
		rowLbl.BackgroundColor3 = Color3.fromRGB(22, 32, 56)
		rowLbl.Text = (r == 1) and "  Launch into Space to claim #1!" or ""
		rowLbl.TextColor3 = Color3.fromRGB(240, 246, 255)
		rowLbl.Font = Enum.Font.GothamBold
		rowLbl.TextSize = 18
		rowLbl.TextXAlignment = Enum.TextXAlignment.Left
		rowLbl.Visible = (r == 1)
		rowLbl.Parent = lbBg
	end

	-- ========================================================================
	-- HUB ZONE 9: HALL OF LEGENDS (ALL-TIME CROSS-SERVER LEADERBOARDS + #1 AVATARS)
	-- ========================================================================
	local hallModel = makePersistentModel("GlobalHallOfLegends", hubLobby)
	makePart({
		Name = "HallPlatformBase",
		Size = Vector3.new(82, 0.9, 26),
		CFrame = CFrame.new(hubCenter + Vector3.new(0, 2.25, 76)),
		CanCollide = true,
		Color = BASALT_DARK,
		Material = Enum.Material.Basalt,
		Parent = hallModel,
	})
	makePart({
		Name = "HallPlatformTrim",
		Size = Vector3.new(83, 0.35, 27),
		CFrame = CFrame.new(hubCenter + Vector3.new(0, 2.0, 76)),
		CanCollide = false,
		Color = Color3.fromRGB(255, 198, 58),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		Parent = hallModel,
	})

	local hallSpecs = {
		{
			Key = "MaxLevel",
			Title = "⭐ ALL-TIME HIGHEST LEVEL",
			TagTitle = "⭐ #1 HIGHEST LEVEL",
			Accent = Color3.fromRGB(56, 225, 255),
			Pos = hubCenter + Vector3.new(-28, 2.7, 81),
		},
		{
			Key = "TotalKills",
			Title = "⚔️ ALL-TIME MOST KILLS",
			TagTitle = "⚔️ #1 MOST KILLS",
			Accent = Color3.fromRGB(255, 92, 92),
			Pos = hubCenter + Vector3.new(0, 2.7, 83),
		},
		{
			Key = "BestScore",
			Title = "👑 ALL-TIME TOP SCORE",
			TagTitle = "👑 #1 TOP SCORE",
			Accent = Color3.fromRGB(255, 206, 68),
			Pos = hubCenter + Vector3.new(28, 2.7, 81),
		},
	}

	for _, hs in ipairs(hallSpecs) do
		local boardPos = hs.Pos + Vector3.new(0, 8.2, 0)
		local lookTarget = Vector3.new(hubCenter.X, boardPos.Y, hubCenter.Z + 52)
		local boardCF = CFrame.lookAt(boardPos, lookTarget)

		makePart({
			Name = "GlobalBoardPlinth_" .. hs.Key,
			Size = Vector3.new(16.5, 1.6, 2.4),
			CFrame = CFrame.new(hs.Pos.X, hs.Pos.Y + 0.8, hs.Pos.Z) * (boardCF - boardCF.Position),
			CanCollide = true,
			Color = BASALT_DARK,
			Material = Enum.Material.Basalt,
			Parent = hallModel,
		})

		local gBoard = makePart({
			Name = "GlobalBoard_" .. hs.Key,
			Size = Vector3.new(18, 13.5, 1.5),
			CFrame = boardCF,
			CanCollide = true,
			Color = BASALT_DARK,
			Material = Enum.Material.Basalt,
			Parent = hallModel,
		})
		makePart({
			Name = "GlobalBoardFrame_" .. hs.Key,
			Size = Vector3.new(19.2, 14.7, 0.8),
			CFrame = boardCF * CFrame.new(0, 0, 0.15),
			Color = hs.Accent,
			Material = Enum.Material.Neon,
			Transparency = 0.32,
			Parent = hallModel,
		})

		local gSurf = Instance.new("SurfaceGui")
		gSurf.Name = "GlobalBoardGui_" .. hs.Key
		gSurf.Face = Enum.NormalId.Front
		gSurf.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gSurf.PixelsPerStud = 36
		gSurf.Parent = gBoard

		local gBg = Instance.new("Frame")
		gBg.Size = UDim2.fromScale(1, 1)
		gBg.BackgroundColor3 = Color3.fromRGB(10, 15, 30)
		gBg.Parent = gSurf

		local gHdr = Instance.new("TextLabel")
		gHdr.Name = "Header"
		gHdr.Size = UDim2.new(1, 0, 0, 48)
		gHdr.BackgroundColor3 = hs.Accent:Lerp(Color3.fromRGB(18, 26, 48), 0.55)
		gHdr.Text = hs.Title
		gHdr.TextColor3 = Color3.fromRGB(255, 255, 255)
		gHdr.Font = Enum.Font.GothamBlack
		gHdr.TextSize = 23
		gHdr.Parent = gBg

		for r = 1, 10 do
			local rowLbl = Instance.new("TextLabel")
			rowLbl.Name = "Row_" .. r
			rowLbl.Size = UDim2.new(1, -24, 0, 39)
			rowLbl.Position = UDim2.new(0, 12, 0, 54 + (r - 1) * 42)
			rowLbl.BackgroundColor3 = (r == 1) and Color3.fromRGB(48, 40, 22) or Color3.fromRGB(20, 30, 52)
			rowLbl.Text = (r == 1) and "  Loading Global Records..." or ""
			rowLbl.TextColor3 = Color3.fromRGB(235, 245, 255)
			rowLbl.Font = (r <= 3) and Enum.Font.GothamBlack or Enum.Font.GothamBold
			rowLbl.TextSize = (r == 1) and 19 or 17
			rowLbl.TextXAlignment = Enum.TextXAlignment.Left
			rowLbl.TextTruncate = Enum.TextTruncate.AtEnd
			rowLbl.Visible = (r == 1)
			rowLbl.Parent = gBg
		end

		-- #1 Champion Podium Directly in Front of This Board (Statue Stands Here!)
		local frontDir = Vector3.new(boardCF.LookVector.X, 0, boardCF.LookVector.Z).Unit
		local podiumPos = Vector3.new(hs.Pos.X, hs.Pos.Y, hs.Pos.Z) + frontDir * 7.8
		makePart({
			Name = "PodiumBase_" .. hs.Key,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.9, 8.6, 8.6),
			CFrame = CFrame.new(podiumPos + Vector3.new(0, 0.45, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = true,
			Color = BASALT_DARK,
			Material = Enum.Material.Basalt,
			Parent = hallModel,
		})
		makePart({
			Name = "PodiumGlowRing_" .. hs.Key,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.9, 7.2, 7.2),
			CFrame = CFrame.new(podiumPos + Vector3.new(0, 1.35, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			Color = hs.Accent,
			Material = Enum.Material.Neon,
			Parent = hallModel,
		})
		local podiumTop = makePart({
			Name = "ChampionPodium_" .. hs.Key,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.8, 6.2, 6.2),
			CFrame = CFrame.new(podiumPos + Vector3.new(0, 2.0, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = true,
			Color = Color3.fromRGB(28, 38, 64),
			Material = Enum.Material.SmoothPlastic,
			Parent = hallModel,
		})
		local standPos = Vector3.new(podiumPos.X, podiumPos.Y + 2.4, podiumPos.Z)
		podiumTop:SetAttribute("StatueStandPos", standPos)
		podiumTop:SetAttribute("StatueFacingPos", standPos + frontDir * 24)

		local tagBB = Instance.new("BillboardGui")
		tagBB.Name = "ChampionTag_" .. hs.Key
		tagBB.Size = UDim2.new(0, 232, 0, 68)
		tagBB.StudsOffset = Vector3.new(0, 7.8, 0)
		tagBB.AlwaysOnTop = false
		tagBB.MaxDistance = 175
		tagBB.LightInfluence = 0
		tagBB.Adornee = podiumTop
		tagBB.Parent = podiumTop

		local tagCard = Instance.new("Frame")
		tagCard.Size = UDim2.fromScale(1, 1)
		tagCard.BackgroundColor3 = Color3.fromRGB(10, 14, 28)
		tagCard.BackgroundTransparency = 0.12
		tagCard.Parent = tagBB
		local tc = Instance.new("UICorner")
		tc.CornerRadius = UDim.new(0, 10)
		tc.Parent = tagCard
		local ts = Instance.new("UIStroke")
		ts.Color = hs.Accent
		ts.Thickness = 2.2
		ts.Parent = tagCard

		local tCat = Instance.new("TextLabel")
		tCat.Size = UDim2.new(1, -10, 0, 20)
		tCat.Position = UDim2.new(0, 5, 0, 4)
		tCat.BackgroundTransparency = 1
		tCat.Text = hs.TagTitle
		tCat.TextColor3 = hs.Accent
		tCat.Font = Enum.Font.GothamBlack
		tCat.TextSize = 11
		tCat.Parent = tagCard

		local tName = Instance.new("TextLabel")
		tName.Name = "ChampName"
		tName.Size = UDim2.new(1, -10, 0, 22)
		tName.Position = UDim2.new(0, 5, 0, 24)
		tName.BackgroundTransparency = 1
		tName.Text = "Loading..."
		tName.TextColor3 = Color3.fromRGB(255, 224, 82)
		tName.Font = Enum.Font.GothamBlack
		tName.TextSize = 14
		tName.TextTruncate = Enum.TextTruncate.AtEnd
		tName.Parent = tagCard

		local tVal = Instance.new("TextLabel")
		tVal.Name = "ChampVal"
		tVal.Size = UDim2.new(1, -10, 0, 18)
		tVal.Position = UDim2.new(0, 5, 0, 46)
		tVal.BackgroundTransparency = 1
		tVal.Text = "---"
		tVal.TextColor3 = Color3.fromRGB(235, 245, 255)
		tVal.Font = Enum.Font.GothamBold
		tVal.TextSize = 12
		tVal.Parent = tagCard
	end

	-- ========================================================================
	-- 3B. CENTER BLACK HOLE / ROGUE CORE NEST IN SPACE ARENA (At 0, 48, 0)
	-- ========================================================================
	local hubModel = makePersistentModel("CenterBlackHoleNest", cosmos)
	local hubRingRadius = 420
	local starPos = SpaceWorldBuilder.CENTER_NEST_POS

	local nexusCore = makePart({
		Name = "CenterBlackHoleCore",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(36, 36, 36),
		CFrame = CFrame.new(starPos),
		Color = Color3.fromRGB(4, 4, 8),
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0,
		Parent = hubModel,
	})
	-- Subtle warm-amber event horizon rim around the pitch-black singularity
	makePart({
		Name = "CenterEventHorizon",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(38.5, 38.5, 38.5),
		CFrame = CFrame.new(starPos),
		Color = Color3.fromRGB(255, 176, 76),
		Material = Enum.Material.Neon,
		Transparency = 0.72,
		Parent = hubModel,
	})
	local coreLight = Instance.new("PointLight")
	coreLight.Color = Color3.fromRGB(255, 190, 110)
	coreLight.Brightness = 0.85
	coreLight.Range = 180
	coreLight.Parent = nexusCore

	makeMachineBillboard(
		nexusCore,
		"CENTER BLACK HOLE NEST",
		"HIGH-XP ROGUE CORES & NEBULA GEODES • PVP DANGER ZONE!",
		Color3.fromRGB(245, 182, 78),
		34,
		260
	)

	-- 2 Sleek Thin Counter-Rotating Accretion Bands around the Center Black Hole Nest
	local function buildGyroRing(name: string, radius: number, mat: Enum.Material, col: Color3, transp: number): Model
		local rm = makePersistentModel(name, hubModel)
		local pRoot = makePart({
			Name = "RingPivot",
			Size = Vector3.new(1, 1, 1),
			CFrame = CFrame.new(starPos),
			Transparency = 1,
			Parent = rm,
		})
		rm.PrimaryPart = pRoot
		local segs = 28
		local segLen = (2 * math.pi * radius) / segs * 1.08
		for s = 1, segs do
			local a = (s / segs) * math.pi * 2
			makePart({
				Name = "GyroSeg_" .. s,
				Size = Vector3.new(4.2, 0.35, segLen),
				CFrame = CFrame.new(starPos) * CFrame.Angles(0, a, 0) * CFrame.new(radius, 0, 0),
				Color = col,
				Material = mat,
				Transparency = transp,
				Parent = rm,
			})
		end
		return rm
	end

	local gyroRing1 = buildGyroRing("BlackHoleAccretionOuter", 52, Enum.Material.SmoothPlastic, Color3.fromRGB(128, 92, 225), 0.45)
	local gyroRing2 = buildGyroRing("BlackHoleAccretionInner", 43, Enum.Material.Neon, Color3.fromRGB(245, 182, 78), 0.45)

	-- Clean Outer Arena Beacons at West (-420, 0, 0) & East (+420, 0, 0) so space center stays open for Diep.io flight
	local westPos = Vector3.new(-hubRingRadius, 0, 0)
	local warpBeacon = makePart({
		Name = "WarpEventHorizon",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(20, 20, 20),
		CFrame = CFrame.new(westPos + Vector3.new(0, 28, 0)),
		Color = Color3.fromRGB(155, 85, 235),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		Parent = hubModel,
	})
	warpBeacon:SetAttribute("HubMachineId", "WarpGate")
	makeMachineBillboard(
		warpBeacon,
		"DEEP SPACE WARP & RETURN BEACON",
		"PRESS [E] TO OPEN STATIONS / RETURN TO HUB",
		Color3.fromRGB(205, 135, 255),
		28,
		340
	)

	local eastPos = Vector3.new(hubRingRadius, 0, 0)
	local foundryBeacon = makePart({
		Name = "DroneFoundryCore",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(20, 20, 20),
		CFrame = CFrame.new(eastPos + Vector3.new(0, 28, 0)),
		Color = Color3.fromRGB(56, 215, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		Parent = hubModel,
	})
	foundryBeacon:SetAttribute("HubMachineId", "DroneBay")
	makeMachineBillboard(
		foundryBeacon,
		"DRONE CLASS TREE & HANGAR",
		"PRESS [E] TO EVOLVE OR EQUIP DRONES",
		Color3.fromRGB(56, 215, 255),
		28,
		340
	)

	-- Animate the Center Black Hole accretion rings, Hub 3D Spin Wheel & Vista Planets
	task.spawn(function()
		local t = 0
		while hubModel.Parent do
			local dt = RunService.Heartbeat:Wait()
			t += dt
			if gyroRing1.PrimaryPart then
				gyroRing1:PivotTo(CFrame.new(starPos) * CFrame.Angles(t * 0.45, t * 0.28, math.rad(32)))
			end
			if gyroRing2.PrimaryPart then
				gyroRing2:PivotTo(CFrame.new(starPos) * CFrame.Angles(-t * 0.58, -t * 0.36, math.rad(-48)))
			end
			nexusCore.CFrame = CFrame.new(starPos + Vector3.new(0, math.sin(t * 1.2) * 1.5, 0))
			if previewPlanet.PrimaryPart then
				previewPlanet:PivotTo(CFrame.new(skinPadPos + Vector3.new(-5, 9.5 + math.sin(t * 1.8) * 0.6, 0)) * CFrame.Angles(0, t * 0.7, 0))
			end
			if previewDrone.PrimaryPart then
				previewDrone:PivotTo(CFrame.new(classPadPos + Vector3.new(5, 9.0 + math.cos(t * 2.0) * 0.6, 0)) * CFrame.Angles(0, -t * 0.9, 0))
			end
			if spinWheelModel.PrimaryPart then
				spinWheelModel:PivotTo(CFrame.new(wheelCenter) * CFrame.Angles(t * 0.85, math.rad(90), 0))
			end
			for _, vp in ipairs(vistaPlanets) do
				if vp.Model.PrimaryPart then
					vp.Model:PivotTo(CFrame.new(vp.BasePos + Vector3.new(0, math.sin(t * 0.6 + vp.Speed * 4) * 2.0, 0)) * CFrame.Angles(0, t * vp.Speed, 0))
				end
			end
		end
	end)

	-- ========================================================================
	-- 4. SCATTERED DEEP-SPACE OUTPOST STATIONS WITH GEM-UNLOCKABLE WARP GATES!
	-- ========================================================================
	local stationsModel = makePersistentModel("DeepSpaceStations", cosmos)
	for _, stDef in ipairs(PlanetConfig.SpaceStations) do
		if stDef.Id ~= "Hub" then
			local stRoot = makePersistentModel("SpaceStation_" .. stDef.Id, stationsModel)
			local center = stDef.Position
			local stColor = stDef.Color

			-- 1. Lower Keel & Multi-Tiered Matte Basalt/Slate Command Deck
			makePart({
				Name = "StationLowerKeel",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(36, 68, 68),
				CFrame = CFrame.new(center + Vector3.new(0, -24, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Color = BASALT_DARK,
				Material = Enum.Material.Basalt,
				Parent = stRoot,
			})
			makePart({
				Name = "StationOuterHullRing",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(12, 156, 156),
				CFrame = CFrame.new(center + Vector3.new(0, -8, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Color = BASALT_DARK,
				Material = Enum.Material.Basalt,
				Parent = stRoot,
			})
			makePart({
				Name = "StationMainDeck",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(6, 142, 142),
				CFrame = CFrame.new(center + Vector3.new(0, -2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Color = SLATE_MID,
				Material = Enum.Material.Slate,
				Parent = stRoot,
			})
			makePart({
				Name = "StationLandingPad",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(2.5, 118, 118),
				CFrame = CFrame.new(center + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Color = CONCRETE_LIGHT,
				Material = Enum.Material.Cobblestone,
				Parent = stRoot,
			})

			-- 2. 4 Radial Solar / Radiator Wings & 8 Docking Pylons
			for w = 1, 8 do
				local a = (w / 8) * math.pi * 2
				local rimCF = CFrame.new(center) * CFrame.Angles(0, a, 0) * CFrame.new(0, 8, -68)
				makePart({
					Name = "DockingPylon_" .. w,
					Size = Vector3.new(10, 24, 12),
					CFrame = rimCF,
					Color = BASALT_DARK,
					Material = Enum.Material.Basalt,
					Parent = stRoot,
				})
				makePart({
					Name = "DockingBeacon_" .. w,
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(6, 6, 6),
					CFrame = rimCF * CFrame.new(0, 14, 0),
					Color = stColor,
					Material = Enum.Material.Neon,
					Parent = stRoot,
				})

				if w % 2 == 1 then
					local wingCF = CFrame.new(center) * CFrame.Angles(0, a, 0) * CFrame.new(0, -4, -108)
					makePart({
						Name = "SolarArrayStrut_" .. w,
						Size = Vector3.new(6, 4, 68),
						CFrame = wingCF,
						Color = CONCRETE_LIGHT,
						Material = Enum.Material.DiamondPlate,
						Parent = stRoot,
					})
					makePart({
						Name = "SolarArrayPanel_" .. w,
						Size = Vector3.new(28, 1.5, 58),
						CFrame = wingCF * CFrame.new(0, 1.5, 0),
						Color = Color3.fromRGB(32, 48, 82):Lerp(stColor, 0.25),
						Material = Enum.Material.Slate,
						Parent = stRoot,
					})
				end
			end

			-- 3. Station Command Citadel / Imported ISS Space Station Model (Rear of Deck)
			local towerPos = center + Vector3.new(0, 22, -36)
			local customStation = tryPlaceCustomLandmark(
				"SpaceStation",
				CFrame.new(center + Vector3.new(0, 34, -26)) * CFrame.Angles(0, math.rad(25), 0),
				120,
				stRoot,
				nil,
				nil
			)
			if not customStation then
				makePart({
					Name = "StationCommandTower",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(42, 34, 34),
					CFrame = CFrame.new(towerPos) * CFrame.Angles(0, 0, math.rad(90)),
					Color = SLATE_MID,
					Material = Enum.Material.Concrete,
					Parent = stRoot,
				})
				makePart({
					Name = "StationCommandDome",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(32, 22, 32),
					CFrame = CFrame.new(towerPos + Vector3.new(0, 20, 0)),
					Color = SANDSTONE_TRIM,
					Material = Enum.Material.Sandstone,
					Parent = stRoot,
				})
				makePart({
					Name = "StationBeaconSpire",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(48, 3.5, 3.5),
					CFrame = CFrame.new(towerPos + Vector3.new(0, 48, 0)) * CFrame.Angles(0, 0, math.rad(90)),
					Color = BASALT_DARK,
					Material = Enum.Material.Basalt,
					Parent = stRoot,
				})
			end
			local beaconOrb = makePart({
				Name = "StationBeaconTop",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(12, 12, 12),
				CFrame = CFrame.new(towerPos + Vector3.new(0, 74, 0)),
				Color = stColor,
				Material = Enum.Material.Neon,
				Parent = stRoot,
			})
			attachStarPngSprite(beaconOrb, stColor, 42, 30000)

			-- 4. THE SPACE STATION WARP GATE STARGATE RING (Center-Front of Deck)
			local stGateCenter = center + Vector3.new(0, 36, 18)
			local stGateRadius = 32
			local stGateSegs = 24
			local stSegLen = (2 * math.pi * stGateRadius) / stGateSegs * 1.08
			for s = 1, stGateSegs do
				local a = (s / stGateSegs) * math.pi * 2
				local segCF = CFrame.new(stGateCenter) * CFrame.Angles(0, 0, a) * CFrame.new(0, stGateRadius, 0)
				makePart({
					Name = "StationGateArch_" .. s,
					Size = Vector3.new(8, stSegLen, 8),
					CFrame = segCF,
					Color = (s % 2 == 0) and BASALT_DARK or SANDSTONE_TRIM,
					Material = (s % 2 == 0) and Enum.Material.Basalt or Enum.Material.Sandstone,
					Parent = stRoot,
				})
			end
			local stPortal = makePart({
				Name = "StationWarpPortal_" .. stDef.Id,
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(2.5, 58, 58),
				CFrame = CFrame.new(stGateCenter) * CFrame.Angles(0, math.rad(90), 0),
				Color = stColor,
				Material = Enum.Material.Neon,
				Transparency = 0.42,
				Parent = stRoot,
			})
			stRoot.PrimaryPart = stPortal

			makeMachineBillboard(
				stPortal,
				string.format("%s (%s💎 TO UNLOCK)", string.upper(stDef.Name), PlanetConfig.FormatNumber(stDef.GemCost)),
				string.format("FLY NEAR & PRESS [E] TO UNLOCK WARP GATE • %s", stDef.StationUnlockPerk),
				stColor,
				42
			)
		end
	end

	-- ========================================================================
	-- 5. INFINITE PROCEDURAL SPACE SHAPES & CENTER NEST CONTAINER
	-- ========================================================================
	local nodesModel = makePersistentModel("CosmicResourceNodes", cosmos)
	nodesContainer = nodesModel

	-- Seed Center Nest & starter arena chunks
	SpaceWorldBuilder.EnsureCenterNest()
	SpaceWorldBuilder.UpdateProceduralChunks({ Vector3.new(0, 48, 480), Vector3.new(480, 48, 0) })

	return cosmos
end

-- ============================================================================
-- 6. DISTANCE-TIERED DIEP.IO SPACE SHAPES & CENTER NEST SPAWNER
-- ============================================================================
local CHUNK_SIZE = 550
local COLLECTIBLE_COLORS: { [string]: Color3 } = {
	Meteorite = Color3.fromRGB(255, 206, 68),
	CrystalComet = Color3.fromRGB(255, 76, 86),
	NebulaGeode = Color3.fromRGB(118, 128, 255),
	RogueCore = Color3.fromRGB(255, 65, 195),
	Aluminum = Color3.fromRGB(190, 202, 218),
	Iron = Color3.fromRGB(185, 118, 82),
	Copper = Color3.fromRGB(232, 132, 68),
	Silver = Color3.fromRGB(220, 234, 250),
	Gold = Color3.fromRGB(255, 205, 45),
	Platinum = Color3.fromRGB(115, 235, 255),
	Titanium = Color3.fromRGB(190, 115, 255),
	Diamond = Color3.fromRGB(85, 255, 225),
}

local CHUNK_STAR_COLORS = {
	Color3.fromRGB(255, 252, 245),
	Color3.fromRGB(205, 230, 255),
	Color3.fromRGB(255, 230, 175),
	Color3.fromRGB(255, 195, 140),
}

local function getChunkKey(cx: number, cy: number, cz: number): string
	return string.format("%d_%d_%d", cx, cy, cz)
end

local function getCelestialClearRadius(m: Model): number
	local attrR = tonumber(m:GetAttribute("StarRadius")) or tonumber(m:GetAttribute("CelestialRadius"))
	if attrR then
		return attrR
	end
	local pp = m.PrimaryPart
	if not pp then
		return 24
	end
	if m:GetAttribute("IsRingedGasGiant") == true then
		return pp.Size.X * 0.9
	end
	return pp.Size.X * 0.5
end

local spawnPosRng = Random.new()

function SpaceWorldBuilder.FindSafeRandomCelestialPos(
	myRadius: number,
	minDistFromCenter: number,
	maxDistFromCenter: number,
	yHalfRange: number,
	excludeModel: Model?
): Vector3
	local minR = math.max(95, minDistFromCenter)
	local maxR = math.max(minR + 50, maxDistFromCenter)
	local minSq = minR * minR
	local maxSq = maxR * maxR
	local centerClear = (minDistFromCenter < 350) and (95 + myRadius) or (380 + myRadius)

	-- Gather active celestial obstacles once for fast clearance testing
	local obstacles: { { Pos: Vector3, ReqDist: number } } = {}
	if nodesContainer then
		local starsChunk = nodesContainer:FindFirstChild("SpaceChunk_CosmicStars")
		if starsChunk then
			for _, m in ipairs(starsChunk:GetChildren()) do
				if m:IsA("Model") and m ~= excludeModel and m:GetAttribute("Available") ~= false and m.PrimaryPart then
					table.insert(obstacles, {
						Pos = m.PrimaryPart.Position,
						ReqDist = myRadius + getCelestialClearRadius(m) + 180,
					})
				end
			end
		end
		local planetsChunk = nodesContainer:FindFirstChild("SpaceChunk_RoguePlanets")
		if planetsChunk then
			for _, m in ipairs(planetsChunk:GetChildren()) do
				if m:IsA("Model") and m ~= excludeModel and m:GetAttribute("Available") ~= false and m.PrimaryPart then
					table.insert(obstacles, {
						Pos = m.PrimaryPart.Position,
						ReqDist = myRadius + getCelestialClearRadius(m) + 160,
					})
				end
			end
		end
		if myRadius <= 35 then
			for _, chunk in ipairs(nodesContainer:GetChildren()) do
				if chunk:IsA("Model") and chunk.Name ~= "SpaceChunk_CosmicStars" and chunk.Name ~= "SpaceChunk_RoguePlanets" then
					for _, m in ipairs(chunk:GetChildren()) do
						if m:IsA("Model") and m ~= excludeModel and m:GetAttribute("Available") ~= false and m.PrimaryPart then
							table.insert(obstacles, {
								Pos = m.PrimaryPart.Position,
								ReqDist = myRadius + (m.PrimaryPart.Size.X * 0.5) + 45,
							})
						end
					end
				end
			end
		end
	end

	local playerPlanets = Workspace:FindFirstChild("PlayerPlanets")
	if playerPlanets then
		for _, pm in ipairs(playerPlanets:GetChildren()) do
			if pm:IsA("Model") and pm ~= excludeModel and pm.PrimaryPart then
				table.insert(obstacles, {
					Pos = pm.PrimaryPart.Position,
					ReqDist = myRadius + 140,
				})
			end
		end
	end

	local bestPos = Vector3.new(minR, 48, 0)
	local bestMargin = -math.huge

	for _ = 1, 90 do
		local ang = spawnPosRng:NextNumber(0, math.pi * 2)
		local r = math.sqrt(spawnPosRng:NextNumber(minSq, maxSq))
		local y = 48 + spawnPosRng:NextNumber(-yHalfRange, yHalfRange)
		local cand = Vector3.new(math.cos(ang) * r, y, math.sin(ang) * r)

		local minMargin = (cand - SpaceWorldBuilder.CENTER_NEST_POS).Magnitude - centerClear
		minMargin = math.min(minMargin, (cand - SpaceWorldBuilder.HUB_ORIGIN).Magnitude - (700 + myRadius))

		if minMargin >= 0 then
			for _, st in ipairs(PlanetConfig.SpaceStations) do
				if st.Id ~= "Hub" then
					minMargin = math.min(minMargin, (cand - st.Position).Magnitude - (260 + myRadius))
					if minMargin < 0 then
						break
					end
				end
			end
		end

		if minMargin >= 0 then
			for _, obs in ipairs(obstacles) do
				minMargin = math.min(minMargin, (cand - obs.Pos).Magnitude - obs.ReqDist)
				if minMargin < 0 then
					break
				end
			end
		end

		if minMargin >= 0 then
			return cand
		end
		if minMargin > bestMargin then
			bestMargin = minMargin
			bestPos = cand
		end
	end

	return bestPos
end

local function isTooCloseToHubOrStation(pos: Vector3): boolean
	-- Keep Center Black Hole core (r < 72) and Deep Space Stations clear
	local flatDist = Vector2.new(pos.X, pos.Z).Magnitude
	if flatDist < 72 and math.abs(pos.Y - 48) < 75 then
		return true
	end
	if (pos - SpaceWorldBuilder.HUB_ORIGIN).Magnitude < 500 then
		return true
	end
	for _, st in ipairs(PlanetConfig.SpaceStations) do
		if st.Id ~= "Hub" and (pos - st.Position).Magnitude < 145 then
			return true
		end
	end
	if nodesContainer then
		for _, chunkName in ipairs({ "SpaceChunk_CosmicStars", "SpaceChunk_RoguePlanets" }) do
			local ch = nodesContainer:FindFirstChild(chunkName)
			if ch then
				for _, m in ipairs(ch:GetChildren()) do
					if m:IsA("Model") and m.PrimaryPart and m:GetAttribute("Available") ~= false then
						local otherRad = getCelestialClearRadius(m)
						if (pos - m.PrimaryPart.Position).Magnitude < (otherRad + 65) then
							return true
						end
					end
				end
			end
		end
	end
	return false
end

local function pickRareTier(resType: string, rng: Random): (string?, any?)
	if resType == "RogueCore" then
		return nil, nil
	end
	local roll = rng:NextNumber()
	local tiers = PlanetConfig.RareShapeTiers
	if not tiers then
		return nil, nil
	end
	local pChance = (tiers.Prismatic and tiers.Prismatic.Chance) or 0.0035
	local gChance = (tiers.Golden and tiers.Golden.Chance) or 0.01
	local eChance = (tiers.Emerald and tiers.Emerald.Chance) or 0.03
	if roll <= pChance then
		return "Prismatic", tiers.Prismatic
	elseif roll <= (pChance + gChance) then
		return "Golden", tiers.Golden
	elseif roll <= (pChance + gChance + eChance) then
		return "Emerald", tiers.Emerald
	end
	return nil, nil
end

local function applyRareVisuals(colModel: Model, rareTierKey: string?, tierDef: any?)
	if not rareTierKey or not tierDef then
		return
	end
	local col = tierDef.Color
	for _, desc in ipairs(colModel:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Color = col
			desc.Material = Enum.Material.Neon
		elseif desc:IsA("PointLight") then
			desc.Color = col
			desc.Brightness = (rareTierKey == "Prismatic") and 2.6 or ((rareTierKey == "Golden") and 2.2 or 1.8)
			desc.Range = 48
		end
	end
	local rootPart = colModel.PrimaryPart
	if rootPart then
		local existingLight = rootPart:FindFirstChildOfClass("PointLight")
		if not existingLight then
			local lgt = Instance.new("PointLight")
			lgt.Color = col
			lgt.Brightness = (rareTierKey == "Prismatic") and 2.6 or 2.0
			lgt.Range = 48
			lgt.Shadows = false
			lgt.Parent = rootPart
		end
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "RareShapeSparkle"
		emitter.Color = ColorSequence.new(col, Color3.fromRGB(255, 255, 255))
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.4),
			NumberSequenceKeypoint.new(0.6, 2.2),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Speed = NumberRange.new(4, 10)
		emitter.Lifetime = NumberRange.new(0.6, 1.1)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Rate = (rareTierKey == "Prismatic") and 14 or 9
		emitter.LightEmission = 1
		emitter.Parent = rootPart
	end
end

local function attachNodeAttributes(colModel: Model, resType: string, zoneDef: any, rng: Random, rareArg: (string | boolean)?)
	local matDef = (PlanetConfig.MaterialNodes and PlanetConfig.MaterialNodes[resType])
		or (PlanetConfig.MaterialNodes and PlanetConfig.MaterialNodes.Meteorite)
		or PlanetConfig.MaterialNodes.Iron
	local drillMult = matDef.DrillReqMult or 1.0
	local valMult = matDef.ValueMult or 1.0

	local rareTierKey: string? = nil
	if type(rareArg) == "string" and rareArg ~= "" then
		rareTierKey = rareArg
	elseif rareArg == true then
		rareTierKey = "Emerald"
	end
	local tierDef = (rareTierKey and PlanetConfig.RareShapeTiers and PlanetConfig.RareShapeTiers[rareTierKey]) or nil
	local isRare = (tierDef ~= nil)
	local rareXPMult = (tierDef and tierDef.XPMult) or 1
	local rareGemMult = (tierDef and tierDef.GemMult) or 1

	local baseHP = matDef.BaseHP or zoneDef.BaseHP or 35
	local rareHpBoost = (rareTierKey == "Prismatic" and 1.85) or ((rareTierKey == "Golden" and 1.55) or (isRare and 1.35 or 1.0))
	local maxHP = math.max(15, math.floor(baseHP * (zoneDef.ScaleMod or 1.0) * rareHpBoost * rng:NextNumber(0.92, 1.12) + 0.5))
	local reqDrill = math.max(1, math.floor((zoneDef.ReqDrill or 1) * drillMult + 0.5))
	local nodeTitle = (tierDef and (tierDef.Name .. " ") or "") .. (matDef.BaseTitle or (resType .. " Shape"))
	local xpMult = (1 + (math.max(1, zoneDef.Tier or 1) - 1) * 0.15) * rareXPMult
	local xpReward = math.max(8, math.floor((matDef.BaseXP or 10) * xpMult + 0.5))

	colModel:SetAttribute("IsSpaceCollectible", true)
	colModel:SetAttribute("NodeType", resType)
	colModel:SetAttribute("ResourceType", resType)
	colModel:SetAttribute("IsRadiantGreen", isRare)
	colModel:SetAttribute("RareTier", rareTierKey or "")
	colModel:SetAttribute("RareXPMult", rareXPMult)
	colModel:SetAttribute("RareGemMult", rareGemMult)
	colModel:SetAttribute("NodeTitle", nodeTitle)
	colModel:SetAttribute("ZoneTier", zoneDef.Tier)
	colModel:SetAttribute("XPReward", xpReward)
	colModel:SetAttribute("MaxHP", maxHP)
	colModel:SetAttribute("HP", maxHP)
	colModel:SetAttribute("ReqDrill", reqDrill)
	colModel:SetAttribute("Available", true)

	local rootPart = colModel.PrimaryPart
	if rootPart then
		rootPart:SetAttribute("IsSpaceCollectible", true)
		rootPart:SetAttribute("NodeType", resType)
		rootPart:SetAttribute("ResourceType", resType)
		rootPart:SetAttribute("IsRadiantGreen", isRare)
		rootPart:SetAttribute("RareTier", rareTierKey or "")
		rootPart:SetAttribute("RareXPMult", rareXPMult)
		rootPart:SetAttribute("RareGemMult", rareGemMult)
		rootPart:SetAttribute("NodeTitle", nodeTitle)
		rootPart:SetAttribute("ZoneTier", zoneDef.Tier)
		rootPart:SetAttribute("XPReward", xpReward)
		rootPart:SetAttribute("MaxHP", maxHP)
		rootPart:SetAttribute("HP", maxHP)
		rootPart:SetAttribute("ReqDrill", reqDrill)
		rootPart:SetAttribute("BaseNodeValue", math.floor((zoneDef.BaseNodeValue or 18) * valMult))
		rootPart:SetAttribute("BaseResourceYield", math.floor((zoneDef.BaseResourceYield or 14) * valMult * (isRare and 4 or 1)))
		rootPart:SetAttribute("YieldMultiplier", zoneDef.YieldMultiplier or 1.0)
		local gMin = tierDef and tierDef.MinGems or math.max(1, math.floor(zoneDef.GemRange[1] * (matDef.GemMult or 1.0)))
		local gMax = tierDef and tierDef.MaxGems or math.max(2, math.floor(zoneDef.GemRange[2] * (matDef.GemMult or 1.0)))
		rootPart:SetAttribute("GemMin", gMin)
		rootPart:SetAttribute("GemMax", gMax)
		rootPart:SetAttribute("Available", true)
	end
end

local function pickMineralTypeForZone(zoneTier: number, rng: Random): string
	local roll = rng:NextInteger(1, 100)
	if zoneTier <= 1 then
		if roll <= 56 then
			return "Meteorite"
		elseif roll <= 88 then
			return "CrystalComet"
		else
			return "NebulaGeode"
		end
	elseif zoneTier <= 3 then
		if roll <= 35 then
			return "Meteorite"
		elseif roll <= 74 then
			return "CrystalComet"
		elseif roll <= 96 then
			return "NebulaGeode"
		else
			return "RogueCore"
		end
	else
		if roll <= 20 then
			return "Meteorite"
		elseif roll <= 52 then
			return "CrystalComet"
		elseif roll <= 88 then
			return "NebulaGeode"
		else
			return "RogueCore"
		end
	end
end

function SpaceWorldBuilder.EnsureBreakablePlanets()
	if not nodesContainer then
		return
	end
	if nodesContainer:FindFirstChild("SpaceChunk_RoguePlanets") then
		return
	end
	local rogueFolder = makePersistentModel("SpaceChunk_RoguePlanets", nodesContainer)
	local specs: { { Name: string, Biome: string, Scale: number, IsGasGiant: boolean?, Tint: Color3?, RingCol: Color3?, AtmoCol: Color3? } } = {
		-- 10 Sculpted Biome Rogue Planets
		{ Name = "Ignis", Biome = "Volcanic", Scale = 1.95 },
		{ Name = "Borealis", Biome = "CryoGlacial", Scale = 2.15 },
		{ Name = "Amethyst", Biome = "Crystalline", Scale = 2.35 },
		{ Name = "Mycelia", Biome = "Bioluminescent", Scale = 1.85 },
		{ Name = "Aegis", Biome = "CyberForge", Scale = 2.55 },
		{ Name = "Pelagia", Biome = "Oceanic", Scale = 2.10 },
		{ Name = "Chronos", Biome = "GasGiant", Scale = 2.60 },
		{ Name = "Umbra", Biome = "BlackHole", Scale = 2.40 },
		{ Name = "Veridian", Biome = "Terrestrial", Scale = 1.75 },
		{ Name = "Hyperion", Biome = "Volcanic", Scale = 2.45 },
		-- 4 Majestic Destructible Ringed Saturn/Gas Giants (shared GasGiant EditableMesh + sleek 48-seg SmoothPlastic rings!)
		{
			Name = "Saturnia",
			Biome = "GasGiant",
			Scale = 3.9,
			IsGasGiant = true,
			Tint = Color3.fromRGB(255, 248, 232),
			RingCol = Color3.fromRGB(232, 212, 168),
			AtmoCol = Color3.fromRGB(246, 232, 198),
		},
		{
			Name = "Neptunus",
			Biome = "GasGiant",
			Scale = 3.5,
			IsGasGiant = true,
			Tint = Color3.fromRGB(142, 206, 255),
			RingCol = Color3.fromRGB(168, 224, 255),
			AtmoCol = Color3.fromRGB(112, 188, 255),
		},
		{
			Name = "Jovian",
			Biome = "GasGiant",
			Scale = 3.7,
			IsGasGiant = true,
			Tint = Color3.fromRGB(255, 205, 174),
			RingCol = Color3.fromRGB(214, 164, 122),
			AtmoCol = Color3.fromRGB(242, 178, 132),
		},
		{
			Name = "Aetheris",
			Biome = "GasGiant",
			Scale = 3.1,
			IsGasGiant = true,
			Tint = Color3.fromRGB(238, 198, 255),
			RingCol = Color3.fromRGB(230, 214, 248),
			AtmoCol = Color3.fromRGB(206, 158, 248),
		},
	}
	for _, spec in ipairs(specs) do
		local pt = PlanetConfig.PlanetTypes[spec.Biome] or PlanetConfig.PlanetTypes.Terrestrial
		local colors = pt and pt.DefaultColors or {}
		local isRingedGiant = (spec.IsGasGiant == true)
		local look = {
			Biome = spec.Biome,
			PlanetType = spec.Biome,
			CoreShape = "RoundSphere",
			RingStyle = "None",
			MoonStyle = "None",
			WaterColor = colors.WaterColor or { 35, 95, 200 },
			LandColor = colors.LandColor or { 68, 178, 88 },
			TreeColor = colors.TreeColor or { 34, 136, 54 },
			RockColor = colors.RockColor or { 118, 124, 136 },
			AtmosphereColor = spec.AtmoCol or colors.AtmosphereColor or { 115, 195, 255 },
			RingColor = spec.RingCol or colors.RingColor or { 215, 185, 130 },
		}
		local evoTier = isRingedGiant and 4 or ((spec.Scale >= 2.35) and 4 or 3)
		local myRadius = isRingedGiant and ((18 * spec.Scale) * 1.85) or (18 * spec.Scale * 1.25)
		local safePos = SpaceWorldBuilder.FindSafeRandomCelestialPos(myRadius, 650, 3850, 300, nil)

		local pm = PlanetGenerator.BuildPlanetModel(spec.Name, look, nil, nil, spec.Scale, true, evoTier)
		pm.Name = (isRingedGiant and "GasGiant_" or "RoguePlanet_") .. spec.Name
		pm:PivotTo(CFrame.new(safePos))

		local maxHP = isRingedGiant and math.floor(3800 + spec.Scale * 950) or math.floor(1800 + spec.Scale * 1100)
		local xpReward = isRingedGiant and math.floor(1800 + spec.Scale * 620) or math.floor(1100 + spec.Scale * 550)
		local yieldReward = isRingedGiant and math.floor(1500 + spec.Scale * 720) or math.floor(900 + spec.Scale * 650)
		local respawnTime = isRingedGiant and 95 or 75
		local displayTitle = isRingedGiant and ("Ringed " .. spec.Name) or ("Rogue " .. spec.Biome)
		local diam = 36 * spec.Scale
		local primaryCol = spec.Tint or (pt and pt.ThemeColor) or Color3.fromRGB(245, 182, 78)

		if spec.Tint then
			pm:SetAttribute("_SculptTintColor", spec.Tint)
		end
		pm:SetAttribute("IsSpaceCollectible", true)
		pm:SetAttribute("IsBreakablePlanet", true)
		pm:SetAttribute("IsRingedGasGiant", isRingedGiant)
		pm:SetAttribute("CelestialRadius", myRadius)
		pm:SetAttribute("NodeType", isRingedGiant and "GasGiant" or "RoguePlanet")
		pm:SetAttribute("NodeTitle", displayTitle)
		pm:SetAttribute("PrimaryColor", primaryCol)
		pm:SetAttribute("Available", true)
		pm:SetAttribute("ReqDrill", 1)
		pm:SetAttribute("RespawnTime", respawnTime)
		pm:SetAttribute("MaxHP", maxHP)
		pm:SetAttribute("HP", maxHP)
		pm:SetAttribute("XPReward", xpReward)
		pm:SetAttribute("ZoneTier", isRingedGiant and 4 or 3)

		local pRoot = pm.PrimaryPart
		if pRoot then
			pRoot:SetAttribute("IsSpaceCollectible", true)
			pRoot:SetAttribute("IsBreakablePlanet", true)
			pRoot:SetAttribute("IsRingedGasGiant", isRingedGiant)
			pRoot:SetAttribute("CelestialRadius", myRadius)
			pRoot:SetAttribute("NodeType", isRingedGiant and "GasGiant" or "RoguePlanet")
			pRoot:SetAttribute("ResourceType", "RogueCore")
			pRoot:SetAttribute("NodeTitle", displayTitle)
			pRoot:SetAttribute("PrimaryColor", primaryCol)
			pRoot:SetAttribute("Available", true)
			pRoot:SetAttribute("ReqDrill", 1)
			pRoot:SetAttribute("RespawnTime", respawnTime)
			pRoot:SetAttribute("MaxHP", maxHP)
			pRoot:SetAttribute("HP", maxHP)
			pRoot:SetAttribute("XPReward", xpReward)
			pRoot:SetAttribute("BaseNodeValue", yieldReward)
			pRoot:SetAttribute("BaseResourceYield", yieldReward)
			pRoot:SetAttribute("YieldMultiplier", 1.0)
			pRoot:SetAttribute("GemMin", isRingedGiant and 75 or 45)
			pRoot:SetAttribute("GemMax", isRingedGiant and 165 or 110)
			pRoot:SetAttribute("ZoneTier", isRingedGiant and 4 or 3)

			local bb = Instance.new("BillboardGui")
			bb.Name = "RoguePlanetHPGui"
			bb.Size = UDim2.new(0, 168, 0, 34)
			bb.StudsOffset = Vector3.new(0, diam * 0.62, 0)
			bb.MaxDistance = isRingedGiant and 380 or 260
			bb.AlwaysOnTop = false
			bb.LightInfluence = 0
			bb.Adornee = pRoot
			bb.Parent = pRoot

			local card = Instance.new("Frame")
			card.Size = UDim2.fromScale(1, 1)
			card.BackgroundColor3 = Color3.fromRGB(10, 15, 28)
			card.BackgroundTransparency = 0.2
			card.Parent = bb
			local cr = Instance.new("UICorner")
			cr.CornerRadius = UDim.new(0, 7)
			cr.Parent = card
			local st = Instance.new("UIStroke")
			st.Color = isRingedGiant and primaryCol or Color3.fromRGB(245, 182, 78)
			st.Thickness = 1.2
			st.Parent = card

			local tLbl = Instance.new("TextLabel")
			tLbl.Size = UDim2.new(1, -10, 0, 14)
			tLbl.Position = UDim2.new(0, 5, 0, 2)
			tLbl.BackgroundTransparency = 1
			tLbl.Text = string.upper(isRingedGiant and string.format("🪐 %s GIANT • HARD", spec.Name) or string.format("🪐 ROGUE %s • HARD", spec.Biome))
			tLbl.TextColor3 = isRingedGiant and primaryCol:Lerp(Color3.fromRGB(255, 252, 245), 0.35) or Color3.fromRGB(255, 224, 138)
			tLbl.Font = Enum.Font.GothamBlack
			tLbl.TextSize = 9
			tLbl.TextTruncate = Enum.TextTruncate.AtEnd
			tLbl.Parent = card

			local track = Instance.new("Frame")
			track.Size = UDim2.new(1, -12, 0, 10)
			track.Position = UDim2.new(0, 6, 0, 18)
			track.BackgroundColor3 = Color3.fromRGB(24, 30, 48)
			track.BorderSizePixel = 0
			track.Parent = card
			local tcr = Instance.new("UICorner")
			tcr.CornerRadius = UDim.new(1, 0)
			tcr.Parent = track

			local fill = Instance.new("Frame")
			fill.Size = UDim2.fromScale(1, 1)
			fill.BackgroundColor3 = Color3.fromRGB(102, 242, 118)
			fill.BorderSizePixel = 0
			fill.Parent = track
			local fcr = Instance.new("UICorner")
			fcr.CornerRadius = UDim.new(1, 0)
			fcr.Parent = fill

			local subLbl = Instance.new("TextLabel")
			subLbl.Size = UDim2.fromScale(1, 1)
			subLbl.BackgroundTransparency = 1
			subLbl.Text = string.format("+%s XP • 💎", PlanetConfig.FormatNumber(xpReward))
			subLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
			subLbl.Font = Enum.Font.GothamBlack
			subLbl.TextSize = 8
			subLbl.ZIndex = 2
			subLbl.Parent = track

			local function refreshRogueHP()
				local chp = tonumber(pm:GetAttribute("HP")) or maxHP
				local ratio = math.clamp(chp / math.max(1, maxHP), 0, 1)
				fill.Size = UDim2.fromScale(ratio, 1)
				if ratio > 0.55 then
					fill.BackgroundColor3 = Color3.fromRGB(102, 242, 118)
				elseif ratio > 0.25 then
					fill.BackgroundColor3 = Color3.fromRGB(255, 206, 58)
				else
					fill.BackgroundColor3 = Color3.fromRGB(255, 85, 85)
				end
				subLbl.Text = (ratio < 1)
					and string.format("%s / %s HP", PlanetConfig.FormatNumber(chp), PlanetConfig.FormatNumber(maxHP))
					or string.format("+%s XP • 💎", PlanetConfig.FormatNumber(xpReward))
			end
			pm:GetAttributeChangedSignal("HP"):Connect(refreshRogueHP)
		end

		pm.Parent = rogueFolder
	end
end

function SpaceWorldBuilder.EnsureDestructibleStars()
	if not nodesContainer then
		return
	end
	if nodesContainer:FindFirstChild("SpaceChunk_CosmicStars") then
		return
	end
	local starFolder = makePersistentModel("SpaceChunk_CosmicStars", nodesContainer)
	local starSpecs = {
		-- M-Type Red Supergiants (360–440)
		{ Name = "Hyperion Red Supergiant", Variant = "M_RedSupergiant_1", Size = 440, Color = Color3.fromRGB(255, 92, 42) },
		{ Name = "Betelgeuse Crimson Star", Variant = "M_RedSupergiant_2", Size = 365, Color = Color3.fromRGB(255, 102, 48) },
		-- O/B-Type Blue Hypergiants (330–400)
		{ Name = "Rigel Blue Hypergiant", Variant = "OB_BlueHypergiant_1", Size = 400, Color = Color3.fromRGB(98, 188, 255) },
		{ Name = "Vega Blue Giant", Variant = "OB_BlueHypergiant_2", Size = 335, Color = Color3.fromRGB(112, 202, 255) },
		-- G-Type Yellow Solar Stars (like reference boiling plasma star!)
		{ Name = "Solis G-Type Star", Variant = "G_YellowSolar_1", Size = 320, Color = Color3.fromRGB(255, 218, 108) },
		{ Name = "Capella Solar Star", Variant = "G_YellowSolar_2", Size = 265, Color = Color3.fromRGB(255, 224, 118) },
		-- K-Type Amber Giants (250–295)
		{ Name = "Arcturus Amber Star", Variant = "K_AmberGiant_1", Size = 295, Color = Color3.fromRGB(255, 152, 62) },
		{ Name = "Aldebaran Amber Giant", Variant = "K_AmberGiant_2", Size = 250, Color = Color3.fromRGB(255, 144, 58) },
		-- Exotic Cyan/Violet Magnetar Stars (215–265)
		{ Name = "Cygnus Violet Magnetar", Variant = "X_VioletMagnetar_1", Size = 265, Color = Color3.fromRGB(165, 138, 255) },
		{ Name = "Lyra Pulse Magnetar", Variant = "X_VioletMagnetar_2", Size = 215, Color = Color3.fromRGB(148, 128, 255) },
		-- A-Type White Dwarfs / Diamond Stars (185–230)
		{ Name = "Sirius White Dwarf", Variant = "A_WhiteDwarf_1", Size = 230, Color = Color3.fromRGB(232, 244, 255) },
		{ Name = "Procyon Diamond Star", Variant = "A_WhiteDwarf_2", Size = 185, Color = Color3.fromRGB(224, 240, 255) },
	}
	for _, spec in ipairs(starSpecs) do
		local starRadius = spec.Size * 0.5
		local safePos = SpaceWorldBuilder.FindSafeRandomCelestialPos(starRadius, 950, 4100, 420, nil)

		local sm = PlanetGenerator.BuildCelestialSunModel(spec.Variant, spec.Size, spec.Color)
		sm.Name = "CosmicStar_" .. string.gsub(spec.Name, "%s+", "")
		sm:PivotTo(CFrame.new(safePos))

		local maxHP = math.floor(6500 + spec.Size * 55)
		local xpReward = math.floor(2400 + spec.Size * 16)
		local yieldReward = math.floor(2400 + spec.Size * 18)

		sm:SetAttribute("IsSpaceCollectible", true)
		sm:SetAttribute("IsDestructibleStar", true)
		sm:SetAttribute("NodeType", "CosmicStar")
		sm:SetAttribute("NodeTitle", spec.Name)
		sm:SetAttribute("StarRadius", starRadius)
		sm:SetAttribute("StarColor", spec.Color)
		sm:SetAttribute("Available", true)
		sm:SetAttribute("ReqDrill", 1)
		sm:SetAttribute("RespawnTime", 120)
		sm:SetAttribute("MaxHP", maxHP)
		sm:SetAttribute("HP", maxHP)
		sm:SetAttribute("XPReward", xpReward)
		sm:SetAttribute("ZoneTier", 5)

		local sRoot = sm.PrimaryPart
		if sRoot then
			sRoot:SetAttribute("IsSpaceCollectible", true)
			sRoot:SetAttribute("IsDestructibleStar", true)
			sRoot:SetAttribute("NodeType", "CosmicStar")
			sRoot:SetAttribute("ResourceType", "RogueCore")
			sRoot:SetAttribute("NodeTitle", spec.Name)
			sRoot:SetAttribute("StarRadius", starRadius)
			sRoot:SetAttribute("StarColor", spec.Color)
			sRoot:SetAttribute("Available", true)
			sRoot:SetAttribute("ReqDrill", 1)
			sRoot:SetAttribute("RespawnTime", 120)
			sRoot:SetAttribute("MaxHP", maxHP)
			sRoot:SetAttribute("HP", maxHP)
			sRoot:SetAttribute("XPReward", xpReward)
			sRoot:SetAttribute("BaseNodeValue", yieldReward)
			sRoot:SetAttribute("BaseResourceYield", yieldReward)
			sRoot:SetAttribute("YieldMultiplier", 1.0)
			sRoot:SetAttribute("GemMin", 110)
			sRoot:SetAttribute("GemMax", 290)
			sRoot:SetAttribute("ZoneTier", 5)

			local bb = Instance.new("BillboardGui")
			bb.Name = "CosmicStarHPGui"
			bb.Size = UDim2.new(0, 180, 0, 36)
			bb.StudsOffset = Vector3.new(0, starRadius * 1.15, 0)
			bb.MaxDistance = 440
			bb.AlwaysOnTop = false
			bb.LightInfluence = 0
			bb.Adornee = sRoot
			bb.Parent = sRoot

			local card = Instance.new("Frame")
			card.Size = UDim2.fromScale(1, 1)
			card.BackgroundColor3 = Color3.fromRGB(16, 12, 22)
			card.BackgroundTransparency = 0.2
			card.Parent = bb
			local cr = Instance.new("UICorner")
			cr.CornerRadius = UDim.new(0, 7)
			cr.Parent = card
			local st = Instance.new("UIStroke")
			st.Color = spec.Color
			st.Thickness = 1.4
			st.Parent = card

			local tLbl = Instance.new("TextLabel")
			tLbl.Size = UDim2.new(1, -10, 0, 14)
			tLbl.Position = UDim2.new(0, 5, 0, 2)
			tLbl.BackgroundTransparency = 1
			tLbl.Text = string.upper("☀ " .. spec.Name)
			tLbl.TextColor3 = spec.Color:Lerp(Color3.fromRGB(255, 250, 232), 0.45)
			tLbl.Font = Enum.Font.GothamBlack
			tLbl.TextSize = 9
			tLbl.TextTruncate = Enum.TextTruncate.AtEnd
			tLbl.Parent = card

			local track = Instance.new("Frame")
			track.Size = UDim2.new(1, -12, 0, 10)
			track.Position = UDim2.new(0, 6, 0, 19)
			track.BackgroundColor3 = Color3.fromRGB(28, 22, 34)
			track.BorderSizePixel = 0
			track.Parent = card
			local tcr = Instance.new("UICorner")
			tcr.CornerRadius = UDim.new(1, 0)
			tcr.Parent = track

			local fill = Instance.new("Frame")
			fill.Size = UDim2.fromScale(1, 1)
			fill.BackgroundColor3 = spec.Color
			fill.BorderSizePixel = 0
			fill.Parent = track
			local fcr = Instance.new("UICorner")
			fcr.CornerRadius = UDim.new(1, 0)
			fcr.Parent = fill

			local subLbl = Instance.new("TextLabel")
			subLbl.Size = UDim2.fromScale(1, 1)
			subLbl.BackgroundTransparency = 1
			subLbl.Text = string.format("+%s XP • 🔥 BURNS", PlanetConfig.FormatNumber(xpReward))
			subLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
			subLbl.Font = Enum.Font.GothamBlack
			subLbl.TextSize = 8
			subLbl.ZIndex = 2
			subLbl.Parent = track

			local function refreshStarHP()
				local chp = tonumber(sm:GetAttribute("HP")) or maxHP
				local ratio = math.clamp(chp / math.max(1, maxHP), 0, 1)
				fill.Size = UDim2.fromScale(ratio, 1)
				subLbl.Text = (ratio < 1)
					and string.format("%s / %s HP", PlanetConfig.FormatNumber(chp), PlanetConfig.FormatNumber(maxHP))
					or string.format("+%s XP • 🔥 BURNS", PlanetConfig.FormatNumber(xpReward))
			end
			sm:GetAttributeChangedSignal("HP"):Connect(refreshStarHP)
		end

		sm.Parent = starFolder
	end
end

function SpaceWorldBuilder.EnsureCenterNest()
	if not nodesContainer then
		return
	end
	SpaceWorldBuilder.EnsureDestructibleStars()
	SpaceWorldBuilder.EnsureBreakablePlanets()
	local existing = nodesContainer:FindFirstChild("SpaceChunk_CenterNest")
	local availableCount = 0
	if existing then
		for _, ch in ipairs(existing:GetChildren()) do
			if ch:IsA("Model") and ch:GetAttribute("Available") ~= false then
				availableCount += 1
			end
		end
		if availableCount >= 8 then
			return
		end
		existing:Destroy()
	end

	local nestModel = makePersistentModel("SpaceChunk_CenterNest", nodesContainer)
	local rng = Random.new(os.clock() * 1000)
	local zNest = PlanetConfig.DeepSpaceZones[4] or PlanetConfig.DeepSpaceZones[2] or PlanetConfig.DeepSpaceZones[1]

	-- 4 Giant Rogue Cores widely spread around the Center Black Hole Nest
	for i = 1, 4 do
		local ang = (i / 4) * math.pi * 2 + 0.35
		local rDist = 175
		local pos = Vector3.new(math.cos(ang) * rDist, 48 + ((i % 2 == 0) and 18 or -18), math.sin(ang) * rDist)
		local matDef = PlanetConfig.MaterialNodes.RogueCore
		local baseCol = COLLECTIBLE_COLORS.RogueCore
		local colModel = PlanetGenerator.BuildSpaceCollectibleModel("RogueCore", pos, matDef.BaseTitle, baseCol, zNest.Tier)
		attachNodeAttributes(colModel, "RogueCore", zNest, rng)
		colModel.Parent = nestModel
	end

	-- 8 Nebula Geodes guarding the Center Nest Perimeter (spread cleanly)
	for i = 1, 8 do
		local ang = (i / 8) * math.pi * 2 + 0.18
		local rDist = 265 + (i % 3) * 32
		local pos = Vector3.new(math.cos(ang) * rDist, 48 + rng:NextNumber(-24, 24), math.sin(ang) * rDist)
		local matDef = PlanetConfig.MaterialNodes.NebulaGeode
		local baseCol = COLLECTIBLE_COLORS.NebulaGeode
		local colModel = PlanetGenerator.BuildSpaceCollectibleModel("NebulaGeode", pos, matDef.BaseTitle, baseCol, 2)
		attachNodeAttributes(colModel, "NebulaGeode", PlanetConfig.DeepSpaceZones[2] or zNest, rng)
		colModel.Parent = nestModel
	end
end

local function spawnProceduralChunk(cx: number, cy: number, cz: number)
	if not nodesContainer then
		return
	end
	local key = getChunkKey(cx, cy, cz)
	if activeChunks[key] then
		activeChunks[key].LastTouched = os.clock()
		return
	end

	local chunkModel = makePersistentModel("SpaceChunk_" .. key, nodesContainer)
	local seed = cx * 73856093 + cy * 19349663 + cz * 83492791
	local rng = Random.new(seed)

	local chunkOrigin = Vector3.new(cx * CHUNK_SIZE, cy * 320, cz * CHUNK_SIZE)

	-- Starter perimeter ring of Meteorites & Crystal Comets right outside the Center Nest!
	if cx == 0 and cy == 0 and cz == 0 then
		local z1 = PlanetConfig.DeepSpaceZones[1]
		local starterTypes = {
			"Meteorite", "CrystalComet", "Meteorite", "CrystalComet", "Meteorite",
			"NebulaGeode", "Meteorite", "CrystalComet", "Meteorite", "CrystalComet",
		}
		for idx, sType in ipairs(starterTypes) do
			local angle = (idx / #starterTypes) * math.pi * 2 + 0.25
			local rDist = 420 + (idx % 3) * 75
			local sPos = Vector3.new(math.cos(angle) * rDist, 42 + ((idx % 2 == 0) and 22 or -22), math.sin(angle) * rDist)
			if not isTooCloseToHubOrStation(sPos) then
				local baseCol = COLLECTIBLE_COLORS[sType] or z1.ThemeColor
				local matDef = PlanetConfig.MaterialNodes[sType] or PlanetConfig.MaterialNodes.Meteorite
				local nodeTitle = matDef.BaseTitle or sType
				local colModel = PlanetGenerator.BuildSpaceCollectibleModel(sType, sPos, nodeTitle, baseCol, 1)
				attachNodeAttributes(colModel, sType, z1, rng)
				colModel.Parent = chunkModel
			end
		end
	end

	-- 3D Layered Space Shapes: denser main orbital band (cy == 0) + lighter upper/lower strata (cy == ±1)
	local itemCount = (cy == 0) and rng:NextInteger(7, 9) or rng:NextInteger(3, 4)
	for _ = 1, itemCount do
		local yOff = (cy == 0)
			and ((rng:NextNumber(-1, 1) + rng:NextNumber(-1, 1)) * 65 + 48)
			or rng:NextNumber(-95, 95)
		local pos = chunkOrigin + Vector3.new(
			rng:NextNumber(-CHUNK_SIZE * 0.45, CHUNK_SIZE * 0.45),
			yOff,
			rng:NextNumber(-CHUNK_SIZE * 0.45, CHUNK_SIZE * 0.45)
		)

		if not isTooCloseToHubOrStation(pos) then
			local dist = pos.Magnitude
			local zoneDef = PlanetConfig.GetZoneForDistance(dist)

			local resType = pickMineralTypeForZone(zoneDef.Tier, rng)
			local rareTierKey, tierDef = pickRareTier(resType, rng)
			local matDef = PlanetConfig.MaterialNodes[resType] or PlanetConfig.MaterialNodes.Meteorite
			local nodeTitle = matDef.BaseTitle or resType
			local baseCol = COLLECTIBLE_COLORS[resType] or zoneDef.ThemeColor

			local colModel = PlanetGenerator.BuildSpaceCollectibleModel(
				resType,
				pos,
				nodeTitle,
				baseCol,
				zoneDef.Tier,
				rareTierKey ~= nil
			)
			applyRareVisuals(colModel, rareTierKey, tierDef)
			attachNodeAttributes(colModel, resType, zoneDef, rng, rareTierKey)
			colModel.Parent = chunkModel
		end
	end

	activeChunks[key] = {
		Model = chunkModel,
		LastTouched = os.clock(),
	}
end

function SpaceWorldBuilder.UpdateProceduralChunks(playerPositions: { Vector3 })
	local now = os.clock()
	SpaceWorldBuilder.EnsureCenterNest()
	for _, pos in ipairs(playerPositions) do
		local cx = math.floor((pos.X + CHUNK_SIZE * 0.5) / CHUNK_SIZE)
		local cz = math.floor((pos.Z + CHUNK_SIZE * 0.5) / CHUNK_SIZE)
		local cy = math.clamp(math.floor((pos.Y + 160) / 320), -1, 1)

		for dx = -1, 1 do
			for dz = -1, 1 do
				spawnProceduralChunk(cx + dx, 0, cz + dz)
			end
		end
		-- Spawn lighter upper & lower 3D asteroid strata in player's column
		spawnProceduralChunk(cx, -1, cz)
		spawnProceduralChunk(cx, 1, cz)
		if cy ~= 0 then
			spawnProceduralChunk(cx, cy, cz)
		end
	end

	for key, info in pairs(activeChunks) do
		if (now - info.LastTouched) > 45 then
			if info.Model and info.Model.Parent then
				info.Model:Destroy()
			end
			activeChunks[key] = nil
		end
	end
end

function SpaceWorldBuilder.SpawnAdminTestAsteroids(originPos: Vector3, forwardDir: Vector3?): number
	if not nodesContainer then
		return 0
	end
	local oldChunk = nodesContainer:FindFirstChild("SpaceChunk_AdminTest")
	if oldChunk then
		oldChunk:Destroy()
	end

	local chunkModel = makePersistentModel("SpaceChunk_AdminTest", nodesContainer)
	local rng = Random.new(os.clock() * 1000)
	local rawFwd = (typeof(forwardDir) == "Vector3") and Vector3.new(forwardDir.X, 0, forwardDir.Z) or Vector3.new(0, 0, -1)
	local fwd = (rawFwd.Magnitude > 0.05) and rawFwd.Unit or Vector3.new(0, 0, -1)
	local right = fwd:Cross(Vector3.yAxis)
	if right.Magnitude < 0.01 then
		right = Vector3.xAxis
	else
		right = right.Unit
	end

	local z1 = PlanetConfig.DeepSpaceZones[1]
	local targets = {
		{ Type = "Meteorite", Fwd = 85, Right = -28, Up = 0 },
		{ Type = "Meteorite", Fwd = 85, Right = 0, Up = 0 },
		{ Type = "CrystalComet", Fwd = 85, Right = 28, Up = 0 },
		{ Type = "CrystalComet", Fwd = 165, Right = -16, Up = 0 },
		{ Type = "NebulaGeode", Fwd = 165, Right = 0, Up = 0 },
		{ Type = "NebulaGeode", Fwd = 165, Right = 16, Up = 0 },
		{ Type = "RogueCore", Fwd = 340, Right = 0, Up = 0 },
	}

	for _, t in ipairs(targets) do
		local pos = originPos + fwd * t.Fwd + right * t.Right + Vector3.new(0, t.Up, 0)
		local matDef = PlanetConfig.MaterialNodes[t.Type] or PlanetConfig.MaterialNodes.Meteorite
		local baseCol = COLLECTIBLE_COLORS[t.Type] or z1.ThemeColor
		local colModel = PlanetGenerator.BuildSpaceCollectibleModel(t.Type, pos, matDef.BaseTitle or t.Type, baseCol, 1)
		attachNodeAttributes(colModel, t.Type, z1, rng)
		colModel.Parent = chunkModel
	end

	return #targets
end

return SpaceWorldBuilder
