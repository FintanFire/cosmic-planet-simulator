--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local PlanetConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlanetConfig"))

local PlanetGenerator = {}

-- Realistic Material Map (Matte, natural materials that match what the object actually is)
local MATERIAL_MAP: { [string]: Enum.Material } = {
	Grass = Enum.Material.Grass,
	LeafyGrass = Enum.Material.LeafyGrass,
	Ground = Enum.Material.Ground,
	Sand = Enum.Material.Sand,
	Rock = Enum.Material.Rock,
	Slate = Enum.Material.Slate,
	Basalt = Enum.Material.Basalt,
	Limestone = Enum.Material.Limestone,
	Sandstone = Enum.Material.Sandstone,
	Snow = Enum.Material.Snow,
	Glacier = Enum.Material.Glacier,
	Mud = Enum.Material.Mud,
	CrackedLava = Enum.Material.CrackedLava,
	Concrete = Enum.Material.Concrete,
	Wood = Enum.Material.Wood,
	WoodPlanks = Enum.Material.WoodPlanks,
	Fabric = Enum.Material.Fabric,
	Cobblestone = Enum.Material.Cobblestone,
	Granite = Enum.Material.Granite,
	DiamondPlate = Enum.Material.DiamondPlate,
	Neon = Enum.Material.Neon,
	-- Legacy fallbacks mapped to non-shiny natural equivalents
	Plastic = Enum.Material.Grass,
	SmoothPlastic = Enum.Material.Slate,
	Glass = Enum.Material.Glacier,
	Ice = Enum.Material.Glacier,
	Metal = Enum.Material.Concrete,
	Foil = Enum.Material.Limestone,
	Marble = Enum.Material.Sandstone,
	ForceField = Enum.Material.Neon,
}

local function resolveMaterial(matName: string?, fallback: Enum.Material): Enum.Material
	if matName and MATERIAL_MAP[matName] then
		return MATERIAL_MAP[matName]
	end
	return fallback
end

local function resolveColor(rgb: { number }?, fallback: Color3): Color3
	if type(rgb) == "table" and #rgb >= 3 then
		return Color3.fromRGB(
			math.clamp(tonumber(rgb[1]) or 255, 0, 255),
			math.clamp(tonumber(rgb[2]) or 255, 0, 255),
			math.clamp(tonumber(rgb[3]) or 255, 0, 255)
		)
	end
	return fallback
end

-- ============================================================================
-- 0. SMART CUSTOM MODELS AUTO-DISCOVERY & LOADER (`ReplicatedStorage.CustomModels`)
-- ============================================================================
local function normalizeAssetKey(raw: string): string
	local s = raw
	s = s:gsub("^.*/", "")
	s = s:gsub("^.*\\", "")
	s = s:gsub("%.[fFoOgG][bBlLjJ][xXbB]$", "")
	s = s:gsub("_[fFoOgG][bBlLjJ][xXbB]$", "")
	s = s:gsub("_[mM][eE][sS][hH]$", "")
	s = s:gsub("^Custom_", "")
	s = s:gsub("^CustomLandmark_", "")
	s = s:gsub("%s*%([%d]+%)%s*$", "")
	s = s:gsub("[_%s]+%d+$", function(suf)
		local n = suf:gsub("[^%d]", "")
		-- Preserve Planet_1..Planet_10 / SpaceShip_2..4 numbering if it's a single digit? Wait: handle both cleanly!
		return n
	end)
	s = string.lower(s)
	s = s:gsub("fbx$", "")
	s = s:gsub("[^%w]", "")
	return s
end

local STUDIO_IMPORT_ALIASES: { [string]: string } = {
	planet1 = "Planet_Terrestrial",
	planetterrestrial = "Planet_Terrestrial",
	planet2 = "Planet_Oceanic",
	planoceanic = "Planet_Oceanic",
	planetoceanic = "Planet_Oceanic",
	planet3 = "Planet_Crystalline",
	planetcrystalline = "Planet_Crystalline",
	planet4 = "Planet_Volcanic",
	planetvolcanic = "Planet_Volcanic",
	planet5 = "Planet_Bioluminescent",
	planetbioluminescent = "Planet_Bioluminescent",
	planet6 = "Planet_CyberForge",
	planetcyberforge = "Planet_CyberForge",
	planet7 = "Planet_GasGiant",
	planetgasgiant = "Planet_GasGiant",
	planet10 = "Planet_CryoGlacial",
	planetcryoglacial = "Planet_CryoGlacial",
	blackhole = "Planet_BlackHole",
	planetblackhole = "Planet_BlackHole",
	meteor = "Shape_Meteorite",
	asteroidstandard = "Shape_Meteorite",
	shapemeteorite = "Shape_Meteorite",
	meteordetailed = "Shape_CrystalComet",
	asteroidcrystal = "Shape_CrystalComet",
	shapecrystalcomet = "Shape_CrystalComet",
	rockcrystalslargea = "Shape_NebulaGeode",
	shapenebulageode = "Shape_NebulaGeode",
	shaperoguecore = "Shape_RogueCore",
	sunsolarcorona = "Sun_SolarCorona",
	sunredgiant = "Sun_RedGiant",
	sunbluesupergiant = "Sun_BlueSupergiant",
	starcrystalcluster = "Star_CrystalCluster",
	internationalspacestation = "SpaceStation",
	spacestation = "SpaceStation",
	gatecomplex = "Hub_WarpGate",
	hubwarpgate = "Hub_WarpGate",
	hangarroundglass = "Hub_DroneHangar",
	hubdronehangar = "Hub_DroneHangar",
	stickybomb = "StickyBomb",
	craftminer = "BasicDrone",
	basicdrone = "BasicDrone",
	craftracer = "RapidPulse",
	rapidpulse = "RapidPulse",
	craftspeederb = "TwinDrone",
	twindrone = "TwinDrone",
	spaceship2 = "TripletDrone",
	tripletdrone = "TripletDrone",
	streamlinerdron = "StreamlinerDrone",
	streamlinerdrone = "StreamlinerDrone",
	craftcargoa = "HeavyCannon",
	heavycannon = "HeavyCannon",
	craftcargob = "DestroyerDrone",
	destroyerdrone = "DestroyerDrone",
	annihilatordrone = "AnnihilatorDrone",
	hybriddrone = "HybridDrone",
	craftspeedera = "LongRangeScout",
	longrangescout = "LongRangeScout",
	lopolyspaceship01bylizreddington = "SniperDrone",
	sniperdrone = "SniperDrone",
	spaceship3 = "RangerDrone",
	rangerdrone = "RangerDrone",
	stalkerdrone = "StalkerDrone",
	craftspeederd = "SpreadShot",
	spreadshot = "SpreadShot",
	craftspeederc = "FlankDrone",
	flankdrone = "FlankDrone",
	spaceship4 = "PentaShotDrone",
	pentashotdrone = "PentaShotDrone",
	octodrone = "OctoDrone",
	stickybbomber = "StickyBomber",
	stickybomber = "StickyBomber",
	trapperdrone = "TrapperDrone",
	megac4drone = "MegaC4Drone",
	clustersapperdrone = "ClusterSapperDrone",
}

local function canonicalizeImportedName(rawName: string): string?
	local key = normalizeAssetKey(rawName)
	return STUDIO_IMPORT_ALIASES[key]
end

-- Harvests any Studio-imported FBX/OBJ/MeshParts placed in Workspace or CustomModels folders
-- into ReplicatedStorage.CustomModels so clients + server share one clean registry.
function PlanetGenerator.EnsureCustomModelsRegistry(harvestWorkspace: boolean?): Folder
	local customFolder = ReplicatedStorage:FindFirstChild("CustomModels")
	if not (customFolder and customFolder:IsA("Folder")) then
		local f = Instance.new("Folder")
		f.Name = "CustomModels"
		f.Parent = ReplicatedStorage
		customFolder = f
	end

	-- Canonicalize names already inside ReplicatedStorage.CustomModels if user dropped raw names (e.g. Planet_1, meteor)
	for _, ch in ipairs((customFolder :: Folder):GetChildren()) do
		if ch:IsA("Model") or ch:IsA("BasePart") then
			local canon = canonicalizeImportedName(ch.Name)
			if canon and ch.Name ~= canon and not (customFolder :: Folder):FindFirstChild(canon) then
				ch.Name = canon
			end
		end
	end

	if harvestWorkspace then
		local protectedNames = {
			Terrain = true,
			Camera = true,
			CosmicEnvironment = true,
			PlayerPlanets = true,
			ClientActivePlanet = true,
			ClientInfiniteStarfield = true,
			ClientDroneBeamFX = true,
			ClientStickyBombs = true,
			Shared = true,
			PlanetRemotes = true,
		}
		local importFolderKeys = {
			custommodels = true,
			importedmodels = true,
			models = true,
			studioimport = true,
			assets = true,
			imports = true,
		}

		local function tryHarvestContainer(container: Instance, forceMoveAll: boolean)
			for _, child in ipairs(container:GetChildren()) do
				if child:IsA("Folder") then
					if not protectedNames[child.Name] and child ~= customFolder then
						local folderForce = forceMoveAll or (importFolderKeys[normalizeAssetKey(child.Name)] == true)
						tryHarvestContainer(child, folderForce)
						if folderForce and #child:GetChildren() == 0 then
							child:Destroy()
						end
					end
				elseif not protectedNames[child.Name] and (child:IsA("Model") or child:IsA("BasePart")) then
					if child:FindFirstChildOfClass("Humanoid") then
						continue
					end
					local canon = canonicalizeImportedName(child.Name)
					if canon or forceMoveAll then
						local finalName = canon or child.Name
						if not (customFolder :: Folder):FindFirstChild(finalName) then
							child.Name = finalName
							child.Parent = customFolder
						else
							child:Destroy()
						end
					end
				end
			end
		end

		tryHarvestContainer(Workspace, false)
		tryHarvestContainer(ReplicatedStorage, false)

		if RunService:IsServer() then
			local okSS, serverStorage = pcall(function()
				return game:GetService("ServerStorage")
			end)
			if okSS and serverStorage then
				tryHarvestContainer(serverStorage, false)
			end
			local loadedNames = {}
			for _, ch in ipairs((customFolder :: Folder):GetChildren()) do
				if ch:IsA("Model") or ch:IsA("BasePart") then
					table.insert(loadedNames, ch.Name)
				end
			end
			table.sort(loadedNames)
			print(string.format("[CustomModels] Loaded %d imported 3D models: %s", #loadedNames, table.concat(loadedNames, ", ")))
		end
	end

	return customFolder :: Folder
end

local function findCustomTemplate(folder: Instance, modelName: string): Instance?
	local exact = folder:FindFirstChild(modelName)
	if exact and (exact:IsA("Model") or exact:IsA("BasePart")) then
		return exact
	end
	local wantKey = normalizeAssetKey(modelName)
	for _, ch in ipairs(folder:GetChildren()) do
		if ch:IsA("Model") or ch:IsA("BasePart") then
			local chKey = normalizeAssetKey(ch.Name)
			if chKey == wantKey or STUDIO_IMPORT_ALIASES[chKey] == modelName then
				return ch
			end
		end
	end
	for _, desc in ipairs(folder:GetDescendants()) do
		if desc:IsA("Model") or desc:IsA("MeshPart") then
			local dKey = normalizeAssetKey(desc.Name)
			if dKey == wantKey or STUDIO_IMPORT_ALIASES[dKey] == modelName then
				return desc
			end
		end
	end
	return nil
end

-- Auto-loader for Studio-imported 3D FBX models placed under `ReplicatedStorage.CustomModels`
function PlanetGenerator.TryCloneCustomModel(
	modelName: string,
	targetMaxSize: number,
	tintColor: Color3?,
	tintAlpha: number?,
	isGolden: boolean?
): Model?
	local customFolder = ReplicatedStorage:FindFirstChild("CustomModels")
	if not customFolder then
		return nil
	end
	local template = findCustomTemplate(customFolder, modelName)
	if not template then
		return nil
	end

	local clonedModel: Model
	if template:IsA("Model") then
		clonedModel = template:Clone()
	elseif template:IsA("BasePart") then
		clonedModel = Instance.new("Model")
		local partClone = template:Clone()
		partClone.Parent = clonedModel
	else
		return nil
	end

	clonedModel.Name = "Custom_" .. modelName
	for _, desc in ipairs(clonedModel:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.Massless = true
			desc.CastShadow = false
			if isGolden then
				desc.Color = desc.Color:Lerp(Color3.fromRGB(255, 208, 48), 0.55)
			elseif tintColor and (tintAlpha or 0) > 0.001 then
				desc.Color = desc.Color:Lerp(tintColor, tintAlpha :: number)
			end
		end
	end

	local boxCF, boxSize = clonedModel:GetBoundingBox()
	local pivotPart = Instance.new("Part")
	pivotPart.Name = "CustomModelRoot"
	pivotPart.Anchored = true
	pivotPart.CanCollide = false
	pivotPart.Massless = true
	pivotPart.CastShadow = false
	pivotPart.Transparency = 1
	pivotPart.Size = Vector3.new(
		math.max(0.5, boxSize.X),
		math.max(0.5, boxSize.Y),
		math.max(0.5, boxSize.Z)
	)
	pivotPart.CFrame = CFrame.new(boxCF.Position)
	pivotPart.Parent = clonedModel
	clonedModel.PrimaryPart = pivotPart

	local maxDim = math.max(boxSize.X, boxSize.Y, boxSize.Z)
	if maxDim > 0.01 then
		pcall(function()
			clonedModel:ScaleTo(targetMaxSize / maxDim)
		end)
	end
	clonedModel:PivotTo(CFrame.new(Vector3.zero))

	return clonedModel
end

local tryCloneCustomModel = PlanetGenerator.TryCloneCustomModel

local function createPart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.Massless = true
	p.Reflectance = 0
	p.CastShadow = false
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

local function createWedge(props: { [string]: any }): WedgePart
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.CanCollide = false
	w.Massless = true
	w.Reflectance = 0
	w.CastShadow = false
	w.Material = Enum.Material.Rock
	w.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(w :: any)[k] = v
	end
	if w.Material ~= Enum.Material.Neon then
		w.Reflectance = 0
	end
	return w
end

-- Safe orthonormal CFrame where local +Y points along outward radial normal `n`
local function radialCFrame(originPos: Vector3, normal: Vector3, dist: number, twistAngle: number?): CFrame
	local n = normal.Unit
	local refUp = (math.abs(n.Y) < 0.92) and Vector3.new(0, 1, 0) or Vector3.new(1, 0, 0)
	local right = n:Cross(refUp).Unit
	local back = right:Cross(n).Unit
	local pos = originPos + n * dist
	local cf = CFrame.fromMatrix(pos, right, n, back)
	if twistAngle then
		cf = cf * CFrame.Angles(0, twistAngle, 0)
	end
	return cf
end

-- Precompute 28 Fibonacci Sphere points for organic, expansive planetary continent & island placement
local FIBONACCI_POINTS: { { Normal: Vector3, Twist: number, RankRatio: number } } = {}
do
	local count = 28
	local goldenAngle = math.pi * (3 - math.sqrt(5))
	local validIdx = 0
	for i = 0, count - 1 do
		local y = 1 - (i / (count - 1)) * 2
		local radiusAtY = math.sqrt(math.max(0, 1 - y * y))
		local theta = goldenAngle * i
		local x = math.cos(theta) * radiusAtY
		local z = math.sin(theta) * radiusAtY
		if math.abs(y) < 0.86 then
			validIdx += 1
			table.insert(FIBONACCI_POINTS, {
				Normal = Vector3.new(x, y, z).Unit,
				Twist = (i * 1.47) % (math.pi * 2),
				RankRatio = ((validIdx * 7) % 20) / 20,
			})
		end
	end
end

-- ============================================================================
-- 1. WALKABLE HUB SIMULATOR NPC RIG & CELESTIAL SUN / STAR BUILDERS
-- ============================================================================
export type HubNPCDef = {
	Id: string,
	Name: string,
	RoleTag: string,
	Subtitle: string,
	PromptActionText: string,
	ActionKey: string,
	Position: Vector3,
	FacingPos: Vector3?,
	ArmorColor: Color3,
	VisorColor: Color3,
	HasCrown: boolean?,
	HasTopHat: boolean?,
	Scale: number?,
}

function PlanetGenerator.BuildHubNPCRig(def: HubNPCDef): Model
	local s = def.Scale or 1.18
	local m = Instance.new("Model")
	m.Name = "HubNPC_" .. def.Id
	pcall(function()
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)

	local basePos = def.Position
	local lookAt = def.FacingPos or Vector3.new(basePos.X, basePos.Y, basePos.Z + 12)
	local yawCF = CFrame.lookAt(basePos, Vector3.new(lookAt.X, basePos.Y, lookAt.Z))
	local darkTrim = def.ArmorColor:Lerp(Color3.fromRGB(22, 26, 38), 0.58)
	local skinCol = Color3.fromRGB(238, 206, 178)

	local hrp = createPart({
		Name = "HumanoidRootPart",
		Size = Vector3.new(2 * s, 2 * s, 1 * s),
		CFrame = yawCF * CFrame.new(0, 3.0 * s, 0),
		Transparency = 1,
		Parent = m,
	})
	m.PrimaryPart = hrp

	local torso = createPart({
		Name = "Torso",
		Size = Vector3.new(2.05 * s, 2.0 * s, 1.08 * s),
		CFrame = hrp.CFrame,
		Color = def.ArmorColor,
		Material = Enum.Material.SmoothPlastic,
		Parent = m,
	})

	createPart({
		Name = "ChestPlate",
		Size = Vector3.new(1.42 * s, 1.15 * s, 0.22 * s),
		CFrame = torso.CFrame * CFrame.new(0, 0.16 * s, -0.52 * s),
		Color = darkTrim,
		Material = Enum.Material.Slate,
		Parent = m,
	})

	createPart({
		Name = "ChestCoreEmblem",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.55 * s, 0.55 * s, 0.25 * s),
		CFrame = torso.CFrame * CFrame.new(0, 0.16 * s, -0.60 * s),
		Color = def.VisorColor,
		Material = Enum.Material.Neon,
		Parent = m,
	})

	createPart({
		Name = "UtilityBelt",
		Size = Vector3.new(2.12 * s, 0.34 * s, 1.14 * s),
		CFrame = torso.CFrame * CFrame.new(0, -0.82 * s, 0),
		Color = darkTrim,
		Material = Enum.Material.Concrete,
		Parent = m,
	})

	local head = createPart({
		Name = "Head",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.38 * s, 1.38 * s, 1.38 * s),
		CFrame = torso.CFrame * CFrame.new(0, 1.78 * s, 0),
		Color = def.HasTopHat and Color3.fromRGB(245, 225, 195) or skinCol,
		Material = Enum.Material.SmoothPlastic,
		Parent = m,
	})

	-- Sci-Fi Visor & Helmet Crest
	createPart({
		Name = "HelmetVisor",
		Size = Vector3.new(1.16 * s, 0.44 * s, 0.28 * s),
		CFrame = head.CFrame * CFrame.new(0, 0.08 * s, -0.62 * s),
		Color = def.VisorColor,
		Material = Enum.Material.Neon,
		Parent = m,
	})
	createPart({
		Name = "HelmetRim",
		Size = Vector3.new(1.48 * s, 0.48 * s, 1.44 * s),
		CFrame = head.CFrame * CFrame.new(0, 0.38 * s, 0.04 * s),
		Color = def.ArmorColor,
		Material = Enum.Material.SmoothPlastic,
		Parent = m,
	})

	if def.HasCrown then
		createPart({
			Name = "GoldCrownRing",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.45 * s, 1.35 * s, 1.35 * s),
			CFrame = head.CFrame * CFrame.new(0, 0.78 * s, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 212, 55),
			Material = Enum.Material.Neon,
			Parent = m,
		})
	end

	for _, side in ipairs({ -1, 1 }) do
		createPart({
			Name = "ShoulderPad_" .. side,
			Size = Vector3.new(1.14 * s, 0.56 * s, 1.18 * s),
			CFrame = torso.CFrame * CFrame.new(side * 1.50 * s, 0.78 * s, 0),
			Color = def.VisorColor,
			Material = Enum.Material.SmoothPlastic,
			Parent = m,
		})
		createPart({
			Name = "Arm_" .. side,
			Size = Vector3.new(0.92 * s, 1.78 * s, 0.92 * s),
			CFrame = torso.CFrame * CFrame.new(side * 1.50 * s, -0.08 * s, -0.08 * s) * CFrame.Angles(math.rad((side == 1) and 14 or -6), 0, 0),
			Color = def.ArmorColor,
			Material = Enum.Material.SmoothPlastic,
			Parent = m,
		})
		createPart({
			Name = "Leg_" .. side,
			Size = Vector3.new(0.92 * s, 1.92 * s, 0.95 * s),
			CFrame = torso.CFrame * CFrame.new(side * 0.52 * s, -1.96 * s, 0),
			Color = darkTrim,
			Material = Enum.Material.Slate,
			Parent = m,
		})
		createPart({
			Name = "Boot_" .. side,
			Size = Vector3.new(1.00 * s, 0.48 * s, 1.18 * s),
			CFrame = torso.CFrame * CFrame.new(side * 0.52 * s, -2.76 * s, -0.10 * s),
			Color = def.ArmorColor,
			Material = Enum.Material.Concrete,
			Parent = m,
		})
	end

	-- Native Roblox ProximityPrompt on NPC Torso
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HubNPCPrompt"
	prompt.ActionText = def.PromptActionText
	prompt.ObjectText = def.Name
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("HubAction", def.ActionKey)
	prompt.Parent = torso

	-- Overhead Simulator NPC Callout Sign
	local bb = Instance.new("BillboardGui")
	bb.Name = "NPCSignGui"
	bb.Size = UDim2.new(0, 220, 0, 58)
	bb.StudsOffset = Vector3.new(0, 4.4 * s, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 160
	bb.LightInfluence = 0
	bb.Adornee = head
	bb.Parent = head

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(10, 14, 26)
	card.BackgroundTransparency = 0.14
	card.Parent = bb
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 9)
	cr.Parent = card
	local st = Instance.new("UIStroke")
	st.Color = def.VisorColor
	st.Thickness = 2.0
	st.Parent = card

	local roleLbl = Instance.new("TextLabel")
	roleLbl.Size = UDim2.new(1, -12, 0, 22)
	roleLbl.Position = UDim2.new(0, 6, 0, 5)
	roleLbl.BackgroundTransparency = 1
	roleLbl.Text = string.upper(def.RoleTag)
	roleLbl.TextColor3 = def.VisorColor
	roleLbl.Font = Enum.Font.GothamBlack
	roleLbl.TextSize = 14
	roleLbl.Parent = card

	local subLbl = Instance.new("TextLabel")
	subLbl.Size = UDim2.new(1, -12, 0, 22)
	subLbl.Position = UDim2.new(0, 6, 0, 29)
	subLbl.BackgroundTransparency = 1
	subLbl.Text = string.format("%s • %s", def.Name, def.Subtitle)
	subLbl.TextColor3 = Color3.fromRGB(242, 247, 255)
	subLbl.Font = Enum.Font.GothamBold
	subLbl.TextSize = 10
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd
	subLbl.Parent = card

	return m
end

-- ============================================================================
-- 1B. CELESTIAL 3D SUNS & CRYSTALLINE STARS (Imported CustomModels + Fallback)
-- ============================================================================
function PlanetGenerator.BuildCelestialSunModel(sunVariant: string, diameter: number, primaryColor: Color3): Model
	local customSun = tryCloneCustomModel(sunVariant, diameter, nil, 0, false)
	if customSun then
		customSun.Name = "Celestial_" .. sunVariant
		local cRoot = customSun.PrimaryPart
		if cRoot then
			local l = Instance.new("PointLight")
			l.Color = primaryColor
			l.Brightness = 1.6
			l.Range = math.min(60, diameter * 0.4)
			l.Shadows = false
			l.Parent = cRoot
		end
		return customSun
	end

	local m = Instance.new("Model")
	m.Name = "Celestial_" .. sunVariant
	local core = createPart({
		Name = "SunCore",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(diameter * 0.65, diameter * 0.65, diameter * 0.65),
		CFrame = CFrame.identity,
		Color = primaryColor,
		Material = Enum.Material.Neon,
		Parent = m,
	})
	m.PrimaryPart = core

	local l = Instance.new("PointLight")
	l.Color = primaryColor
	l.Brightness = 1.6
	l.Range = math.min(60, diameter * 0.4)
	l.Shadows = false
	l.Parent = core

	-- Procedural Corona Flare Rings
	for rIdx, tilt in ipairs({
		CFrame.Angles(math.rad(28), math.rad(16), 0),
		CFrame.Angles(math.rad(-34), math.rad(24), math.rad(20)),
	}) do
		local ringR = diameter * (0.46 - rIdx * 0.04)
		local segs = 16
		local segLen = (2 * math.pi * ringR) / segs * 1.12
		for s = 1, segs do
			local a = (s / segs) * math.pi * 2
			createPart({
				Name = string.format("CoronaSeg_%d_%d", rIdx, s),
				Size = Vector3.new(diameter * 0.045, diameter * 0.025, segLen),
				CFrame = tilt * CFrame.Angles(0, a, 0) * CFrame.new(ringR, 0, 0),
				Color = primaryColor:Lerp(Color3.fromRGB(255, 250, 220), 0.25),
				Material = Enum.Material.Neon,
				Transparency = 0.25,
				Parent = m,
			})
		end
	end

	return m
end

-- ============================================================================
-- 2. DIEP.IO SPACE SHAPE MODELS (Imported CustomModels + Diep Green HP Bar!)
-- ============================================================================
function PlanetGenerator.BuildSpaceCollectibleModel(
	collectibleType: string,
	pos: Vector3,
	_title: string,
	accentColor: Color3,
	zoneTier: number?,
	isRadiantGreen: boolean?
): Model
	local tier = math.clamp(zoneTier or 1, 1, 6)
	local zDef = PlanetConfig.DeepSpaceZones[tier] or PlanetConfig.DeepSpaceZones[1]
	local matNode = (PlanetConfig.MaterialNodes and PlanetConfig.MaterialNodes[collectibleType])
		or (PlanetConfig.MaterialNodes and PlanetConfig.MaterialNodes.Meteorite)
		or PlanetConfig.MaterialNodes.Iron
	local s = (zDef.ScaleMod or 1.0) * math.clamp(0.92 + (matNode.HPMult or 1.0) * 0.08, 0.9, 1.85)
	local zoneRockMat = resolveMaterial(matNode.RockMaterial or zDef.RockMat, Enum.Material.Rock)
	local veinMat = resolveMaterial(matNode.VeinMaterial or zDef.AccentMat, Enum.Material.Slate)
	local nodeColor = isRadiantGreen and Color3.fromRGB(58, 255, 118) or (matNode.Color or accentColor or zDef.ThemeColor)

	local model = Instance.new("Model")
	model.Name = string.format("SpaceAsteroid_T%d_%s%s", tier, collectibleType, isRadiantGreen and "_Green" or "")
	model:SetAttribute("NodeType", collectibleType)
	model:SetAttribute("IsRadiantGreen", isRadiantGreen == true)
	pcall(function()
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)

	local originCF = CFrame.new(pos)
	local customShapeMap: { [string]: { ModelName: string, FallbackName: string?, Size: number } } = {
		Meteorite = { ModelName = "Shape_Meteorite", FallbackName = "Asteroid_Standard", Size = 15.5 * s },
		CrystalComet = { ModelName = "Shape_CrystalComet", FallbackName = "Asteroid_Crystal", Size = 18.5 * s },
		NebulaGeode = { ModelName = "Shape_NebulaGeode", FallbackName = nil, Size = 22.0 * s },
		RogueCore = { ModelName = "Shape_RogueCore", FallbackName = nil, Size = 36.0 * s },
		Gold = { ModelName = "Shape_CrystalComet", FallbackName = "Asteroid_Crystal", Size = 18.0 * s },
		Platinum = { ModelName = "Shape_NebulaGeode", FallbackName = nil, Size = 20.0 * s },
		Titanium = { ModelName = "Shape_NebulaGeode", FallbackName = nil, Size = 21.0 * s },
		Diamond = { ModelName = "Shape_RogueCore", FallbackName = nil, Size = 28.0 * s },
	}
	local customSpec = customShapeMap[collectibleType]
	local shapeModelName = customSpec and customSpec.ModelName or "Shape_Meteorite"
	local customShapeSize = customSpec and customSpec.Size or (16.5 * s)
	local tintCol = isRadiantGreen and Color3.fromRGB(58, 255, 118) or nil
	local tintAmt = isRadiantGreen and 0.78 or 0
	local customAsteroid = tryCloneCustomModel(shapeModelName, customShapeSize, tintCol, tintAmt, false)
	if not customAsteroid and customSpec and customSpec.FallbackName then
		customAsteroid = tryCloneCustomModel(customSpec.FallbackName, customShapeSize, tintCol, tintAmt, false)
	end
	local core: Part

	if customAsteroid then
		for _, ch in ipairs(customAsteroid:GetChildren()) do
			ch.Parent = model
		end
		customAsteroid:Destroy()
		local pRoot = model:FindFirstChild("CustomModelRoot") :: Part
		pRoot.Name = "CollectibleRoot"
		model.PrimaryPart = pRoot
		model:PivotTo(originCF)
		core = pRoot
		if isRadiantGreen then
			local gLight = Instance.new("PointLight")
			gLight.Color = Color3.fromRGB(68, 255, 128)
			gLight.Brightness = 1.6
			gLight.Range = 36 * s
			gLight.Shadows = false
			gLight.Parent = core
		end
	elseif collectibleType == "CrystalComet" then
		-- Red/Crimson Triangular Diep Crystal Comet Prism
		core = createPart({
			Name = "CollectibleRoot",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(13.5 * s, 12.5 * s, 13.5 * s),
			CFrame = originCF,
			Color = nodeColor,
			Material = Enum.Material.Neon,
			Transparency = 0.12,
			Parent = model,
		})
		model.PrimaryPart = core
		local cometLight = Instance.new("PointLight")
		cometLight.Color = nodeColor
		cometLight.Brightness = 0.65
		cometLight.Range = 28 * s
		cometLight.Shadows = false
		cometLight.Parent = core
		for k = 1, 3 do
			local ang = (k / 3) * math.pi * 2
			createWedge({
				Name = "CometShard_" .. k,
				Size = Vector3.new(6.8 * s, 15.0 * s, 9.2 * s),
				CFrame = originCF * CFrame.Angles(0, ang, math.rad(16)) * CFrame.new(0, 0, -4.5 * s),
				Color = nodeColor:Lerp(Color3.fromRGB(255, 195, 165), 0.22),
				Material = Enum.Material.Glass,
				Parent = model,
			})
		end
	elseif collectibleType == "NebulaGeode" or collectibleType == "RogueCore" then
		-- Royal Indigo Pentagonal Geode OR Colossal Center-Nest Rogue Core Boss
		local isBoss = (collectibleType == "RogueCore")
		local coreRadius = isBoss and (24.0 * s) or (14.5 * s)
		core = createPart({
			Name = "CollectibleRoot",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(coreRadius, coreRadius, coreRadius),
			CFrame = originCF,
			Color = isBoss and Color3.fromRGB(36, 22, 66) or Color3.fromRGB(58, 66, 152),
			Material = isBoss and Enum.Material.Basalt or Enum.Material.Slate,
			Parent = model,
		})
		model.PrimaryPart = core
		local shapeLight = Instance.new("PointLight")
		shapeLight.Color = nodeColor
		shapeLight.Brightness = isBoss and 1.1 or 0.65
		shapeLight.Range = isBoss and (48 * s) or (28 * s)
		shapeLight.Shadows = false
		shapeLight.Parent = core
		local prongs = 5
		for p = 1, prongs do
			local ang = (p / prongs) * math.pi * 2
			local prongLen = isBoss and (18.5 * s) or (10.5 * s)
			local prongW = isBoss and (12.0 * s) or (7.2 * s)
			createWedge({
				Name = "PentagonFacet_" .. p,
				Size = Vector3.new(prongW, prongLen, prongW * 1.1),
				CFrame = originCF * CFrame.Angles(0, ang, math.rad(90)) * CFrame.new(0, coreRadius * 0.42, 0),
				Color = nodeColor,
				Material = isBoss and Enum.Material.Neon or Enum.Material.Slate,
				Parent = model,
			})
		end
		if isBoss then
			-- Twin glowing Rogue Core orbital containment rings + glowing molten plasma center
			createPart({
				Name = "BossPlasmaCore",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(15.0 * s, 15.0 * s, 15.0 * s),
				CFrame = originCF,
				Color = Color3.fromRGB(255, 70, 125),
				Material = Enum.Material.Neon,
				Parent = model,
			})
			for rIdx, tiltDeg in ipairs({ 24, -24 }) do
				local ringSegs = 12
				local ringRad = coreRadius * 0.92
				for seg = 1, ringSegs do
					local a = (seg / ringSegs) * math.pi * 2
					createPart({
						Name = string.format("BossRing_%d_%d", rIdx, seg),
						Shape = Enum.PartType.Block,
						Size = Vector3.new(2.2 * s, 1.4 * s, ringRad * 0.56),
						CFrame = originCF * CFrame.Angles(math.rad(tiltDeg), a, 0) * CFrame.new(ringRad, 0, 0),
						Color = Color3.fromRGB(255, 95, 195),
						Material = Enum.Material.Neon,
						Parent = model,
					})
				end
			end
		end
	else
		-- Bright Golden-Amber Cube-Style Diep Meteorite (and legacy asteroid ores)
		local isCubeMeteorite = (collectibleType == "Meteorite")
		core = createPart({
			Name = "CollectibleRoot",
			Shape = isCubeMeteorite and Enum.PartType.Block or Enum.PartType.Ball,
			Size = isCubeMeteorite and Vector3.new(13.5 * s, 13.5 * s, 13.5 * s) or Vector3.new(18 * s, 14.5 * s, 16.5 * s),
			CFrame = originCF * (isCubeMeteorite and CFrame.Angles(math.rad(14), math.rad(22), math.rad(10)) or CFrame.identity),
			Color = isCubeMeteorite and nodeColor:Lerp(Color3.fromRGB(95, 72, 32), 0.30) or Color3.fromRGB(78, 76, 82):Lerp(nodeColor, 0.35),
			Material = zoneRockMat,
			Parent = model,
		})
		model.PrimaryPart = core

		local veinCount = isCubeMeteorite and 4 or 6
		for v = 1, veinCount do
			local a = (v / veinCount) * math.pi * 2
			local tilt = CFrame.Angles(math.rad(22 + (v % 3) * 14), a, math.rad(-18))
			createWedge({
				Name = "MineralVein_" .. v,
				Size = Vector3.new(3.6 * s, 7.8 * s, 3.6 * s),
				CFrame = originCF * tilt * CFrame.new(0, 5.2 * s, 0),
				Color = nodeColor,
				Material = isCubeMeteorite and Enum.Material.Neon or veinMat,
				Parent = model,
			})
		end

		for c = 1, 4 do
			local ca = (c / 4) * math.pi * 2 + 0.8
			createPart({
				Name = "OreChunk_" .. c,
				Shape = Enum.PartType.Block,
				Size = Vector3.new(4.8 * s, 4.2 * s, 4.8 * s),
				CFrame = originCF * CFrame.Angles(math.rad(c * 28), ca, math.rad(c * 17)) * CFrame.new(7.4 * s, 0, 0),
				Color = nodeColor,
				Material = isCubeMeteorite and Enum.Material.Neon or veinMat,
				Parent = model,
			})
		end
	end

	-- Sleek High-Tech Sci-Fi Telemetry Callout with Element Name, XP Reward & Live HP Bar
	local bb = Instance.new("BillboardGui")
	bb.Name = "CollectibleIconGui"
	bb.Size = UDim2.new(0, 156, 0, 38)
	bb.StudsOffset = Vector3.new(0, 15.5 * s, 0)
	bb.MaxDistance = (matNode.BaseXP and matNode.BaseXP >= 150) and 340 or 230
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.Adornee = core
	bb.Parent = core

	local badge = Instance.new("Frame")
	badge.Name = "BadgeFrame"
	badge.Size = UDim2.fromScale(1, 1)
	badge.BackgroundColor3 = Color3.fromRGB(10, 14, 24)
	badge.BackgroundTransparency = 0.18
	badge.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = badge

	local stroke = Instance.new("UIStroke")
	stroke.Color = nodeColor
	stroke.Thickness = 1.2
	stroke.Transparency = 0.25
	stroke.Parent = badge

	local leftAccent = Instance.new("Frame")
	leftAccent.Size = UDim2.new(0, 3, 1, -8)
	leftAccent.Position = UDim2.new(0, 4, 0, 4)
	leftAccent.BackgroundColor3 = nodeColor
	leftAccent.BorderSizePixel = 0
	leftAccent.Parent = badge
	local lac = Instance.new("UICorner")
	lac.CornerRadius = UDim.new(1, 0)
	lac.Parent = leftAccent

	local symbolStr = isRadiantGreen and "💚" or (matNode.Symbol or "◆")
	local shortTag = isRadiantGreen and ("GREEN " .. (matNode.ShortTag or "SHAPE")) or (matNode.ShortTag or string.upper(collectibleType))

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "IconLabel"
	titleLbl.Size = UDim2.new(1, -14, 0, 16)
	titleLbl.Position = UDim2.new(0, 11, 0, 2)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = string.format("%s %s • +%s XP", symbolStr, shortTag, PlanetConfig.FormatNumber(matNode.BaseXP or 20))
	titleLbl.TextColor3 = isRadiantGreen and Color3.fromRGB(115, 255, 145) or Color3.fromRGB(238, 244, 255)
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 10
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = badge

	local hpBg = Instance.new("Frame")
	hpBg.Name = "HPBarBg"
	hpBg.Size = UDim2.new(1, -16, 0, 10)
	hpBg.Position = UDim2.new(0, 11, 0, 21)
	hpBg.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
	hpBg.BorderSizePixel = 0
	hpBg.Parent = badge
	local hpc = Instance.new("UICorner")
	hpc.CornerRadius = UDim.new(1, 0)
	hpc.Parent = hpBg

	local hpFill = Instance.new("Frame")
	hpFill.Name = "HPFill"
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = Color3.fromRGB(102, 242, 118)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBg
	local hpfc = Instance.new("UICorner")
	hpfc.CornerRadius = UDim.new(1, 0)
	hpfc.Parent = hpFill

	local hpText = Instance.new("TextLabel")
	hpText.Name = "HPText"
	hpText.Size = UDim2.fromScale(1, 1)
	hpText.BackgroundTransparency = 1
	hpText.Text = "100%"
	hpText.TextColor3 = Color3.fromRGB(255, 255, 255)
	hpText.Font = Enum.Font.GothamBold
	hpText.TextSize = 8
	hpText.Parent = hpBg

	local function refreshHeaderAndHP()
		local xpVal = tonumber(model:GetAttribute("XPReward")) or matNode.BaseXP or 20
		local isGreenAttr = model:GetAttribute("IsRadiantGreen") == true
		if isGreenAttr then
			titleLbl.Text = string.format("💚 10x %s • +%s XP", matNode.ShortTag or "SHAPE", PlanetConfig.FormatNumber(xpVal))
			titleLbl.TextColor3 = Color3.fromRGB(115, 255, 145)
			stroke.Color = Color3.fromRGB(58, 255, 118)
			leftAccent.BackgroundColor3 = Color3.fromRGB(58, 255, 118)
		else
			titleLbl.Text = string.format("%s %s • +%s XP", symbolStr, shortTag, PlanetConfig.FormatNumber(xpVal))
		end

		local curHP = tonumber(model:GetAttribute("HP"))
		local maxHP = tonumber(model:GetAttribute("MaxHP"))
		if curHP and maxHP and maxHP > 0 then
			local ratio = math.clamp(curHP / maxHP, 0, 1)
			hpFill.Size = UDim2.fromScale(ratio, 1)
			if ratio > 0.55 then
				hpFill.BackgroundColor3 = Color3.fromRGB(102, 242, 118)
			elseif ratio > 0.25 then
				hpFill.BackgroundColor3 = Color3.fromRGB(255, 206, 58)
			else
				hpFill.BackgroundColor3 = Color3.fromRGB(255, 85, 85)
			end
			hpText.Text = string.format("%s / %s", PlanetConfig.FormatNumber(curHP), PlanetConfig.FormatNumber(maxHP))
			if ratio < 1 then
				bb.MaxDistance = 380
			end
		end
	end
	model:GetAttributeChangedSignal("HP"):Connect(refreshHeaderAndHP)
	model:GetAttributeChangedSignal("MaxHP"):Connect(refreshHeaderAndHP)
	model:GetAttributeChangedSignal("XPReward"):Connect(refreshHeaderAndHP)
	task.defer(refreshHeaderAndHP)

	return model
end

-- ============================================================================
-- 2B. HIGH-CRAFT VOXEL-STYLE DRONE MODELS & STICKY BOMB BUILDER
-- ============================================================================
local function addVoxel(
	m: Model,
	posUnits: Vector3,
	sizeUnits: Vector3,
	u: number,
	col: Color3,
	mat: Enum.Material?,
	name: string?
): Part
	return createPart({
		Name = name or "Voxel",
		Shape = Enum.PartType.Block,
		Size = sizeUnits * u,
		CFrame = CFrame.new(posUnits * u),
		Color = col,
		Material = mat or Enum.Material.SmoothPlastic,
		Parent = m,
	})
end

local function addVoxelSym(
	m: Model,
	posUnits: Vector3,
	sizeUnits: Vector3,
	u: number,
	col: Color3,
	mat: Enum.Material?,
	namePrefix: string?
)
	addVoxel(m, Vector3.new(posUnits.X, posUnits.Y, posUnits.Z), sizeUnits, u, col, mat, (namePrefix or "Voxel") .. "_R")
	addVoxel(m, Vector3.new(-posUnits.X, posUnits.Y, posUnits.Z), sizeUnits, u, col, mat, (namePrefix or "Voxel") .. "_L")
end

-- Resolves legacy drone IDs to their modern Voxel Class archetype
local LEGACY_VOXEL_CLASS_MAP: { [string]: string } = {
	ScrapWelder = "BasicDrone",
	SputnikMiner = "LongRangeScout",
	BioScout = "SpreadShot",
	QuartzCutter = "RapidPulse",
	SolarRelay = "HeavyCannon",
	CryoSentinel = "OrbitalSniper",
	PulsarValkyrie = "MinigunVortex",
	DarkMatterCherub = "StickyBomber",
	QuantumSeraph = "ClusterSapper",
	ChronosDragon = "AnnihilatorCore",
}

-- Attaches progressive Diep.io barrel/armor modules if a child class clones a parent imported mesh
local function attachProgressiveUpgradeModules(model: Model, resolvedId: string, cDef: any, scale: number)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local glowCol = cDef.BeamColor or cDef.Color or Color3.fromRGB(85, 225, 255)
	local darkCol = Color3.fromRGB(48, 56, 74)
	local rootCF = root.CFrame

	local function addMod(name: string, size: Vector3, offsetCF: CFrame, col: Color3, mat: Enum.Material, shape: Enum.PartType?)
		createPart({
			Name = name,
			Shape = shape or Enum.PartType.Cylinder,
			Size = size,
			CFrame = rootCF * offsetCF,
			Color = col,
			Material = mat,
			Parent = model,
		})
	end

	if resolvedId == "TwinDrone" then
		for _, sx in ipairs({ -0.85, 0.85 }) do
			addMod("ProgTwin_" .. tostring(sx), Vector3.new(2.2 * scale, 0.55 * scale, 0.55 * scale), CFrame.new(sx * scale, 0, -2.5 * scale) * CFrame.Angles(0, math.rad(90), 0), darkCol, Enum.Material.Concrete)
		end
	elseif resolvedId == "TripletDrone" then
		addMod("ProgTripletC", Vector3.new(2.8 * scale, 0.65 * scale, 0.65 * scale), CFrame.new(0, 0.2 * scale, -2.9 * scale) * CFrame.Angles(0, math.rad(90), 0), glowCol, Enum.Material.Neon)
		for _, sx in ipairs({ -1.05, 1.05 }) do
			addMod("ProgTripletS_" .. tostring(sx), Vector3.new(2.2 * scale, 0.52 * scale, 0.52 * scale), CFrame.new(sx * scale, -0.1 * scale, -2.5 * scale) * CFrame.Angles(0, math.rad(90), 0), darkCol, Enum.Material.Concrete)
		end
	elseif resolvedId == "StreamlinerDrone" then
		for ring = 1, 4 do
			local z = -1.6 - ring * 0.65
			local d = (1.1 - ring * 0.14) * scale
			addMod("ProgStreamRing_" .. ring, Vector3.new(0.45 * scale, d, d), CFrame.new(0, 0, z * scale) * CFrame.Angles(0, math.rad(90), 0), (ring % 2 == 0) and glowCol or darkCol, (ring % 2 == 0) and Enum.Material.Neon or Enum.Material.Concrete)
		end
	elseif resolvedId == "DestroyerDrone" then
		addMod("ProgDestroyerBore", Vector3.new(2.4 * scale, 1.45 * scale, 1.45 * scale), CFrame.new(0, 0, -2.6 * scale) * CFrame.Angles(0, math.rad(90), 0), darkCol, Enum.Material.Concrete)
		addMod("ProgDestroyerRing", Vector3.new(0.45 * scale, 1.75 * scale, 1.75 * scale), CFrame.new(0, 0, -3.7 * scale) * CFrame.Angles(0, math.rad(90), 0), glowCol, Enum.Material.Neon)
	elseif resolvedId == "AnnihilatorDrone" or resolvedId == "HybridDrone" then
		addMod("ProgMegaBore", Vector3.new(2.8 * scale, 2.05 * scale, 2.05 * scale), CFrame.new(0, 0, -2.8 * scale) * CFrame.Angles(0, math.rad(90), 0), darkCol, Enum.Material.Concrete)
		addMod("ProgMegaMuzzle", Vector3.new(0.55 * scale, 2.35 * scale, 2.35 * scale), CFrame.new(0, 0, -4.1 * scale) * CFrame.Angles(0, math.rad(90), 0), glowCol, Enum.Material.Neon)
		if resolvedId == "HybridDrone" then
			for _, sx in ipairs({ -0.85, 0.85 }) do
				addMod("ProgHybridBay_" .. tostring(sx), Vector3.new(1.5 * scale, 0.72 * scale, 0.72 * scale), CFrame.new(sx * scale, 0.25 * scale, 2.3 * scale) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 195, 58), Enum.Material.Concrete)
			end
		end
	elseif resolvedId == "SniperDrone" or resolvedId == "RangerDrone" or resolvedId == "StalkerDrone" then
		local len = (resolvedId == "RangerDrone") and 4.6 or 3.3
		addMod("ProgSniperRail", Vector3.new(len * scale, 0.45 * scale, 0.45 * scale), CFrame.new(0, 0, -(1.8 + len * 0.5) * scale) * CFrame.Angles(0, math.rad(90), 0), darkCol, Enum.Material.Concrete)
		addMod("ProgSniperFocus", Vector3.new(0.4 * scale, 0.75 * scale, 0.75 * scale), CFrame.new(0, 0, -(2.0 + len * 0.7) * scale) * CFrame.Angles(0, math.rad(90), 0), glowCol, Enum.Material.Neon)
	elseif resolvedId == "FlankDrone" then
		addMod("ProgFlankRear", Vector3.new(2.2 * scale, 0.75 * scale, 0.75 * scale), CFrame.new(0, 0, 2.6 * scale) * CFrame.Angles(0, math.rad(90), 0), glowCol, Enum.Material.Neon)
	elseif resolvedId == "PentaShotDrone" or resolvedId == "OctoDrone" then
		local count = (resolvedId == "OctoDrone") and 8 or 5
		for k = 1, count do
			local ang = (resolvedId == "OctoDrone") and ((k - 1) * (math.pi / 4)) or math.rad((k - 3) * 18)
			local rotCF = CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, -2.5 * scale)
			addMod("ProgMulti_" .. k, Vector3.new(1.8 * scale, 0.45 * scale, 0.45 * scale), rotCF * CFrame.Angles(0, math.rad(90), 0), (k % 2 == 0) and glowCol or darkCol, (k % 2 == 0) and Enum.Material.Neon or Enum.Material.Concrete)
		end
	elseif resolvedId == "TrapperDrone" or resolvedId == "MegaC4Drone" or resolvedId == "ClusterSapperDrone" then
		addMod("ProgMortarCore", Vector3.new(0.8 * scale, 1.35 * scale, 1.35 * scale), CFrame.new(0, 0, -2.6 * scale) * CFrame.Angles(0, math.rad(90), 0), glowCol, Enum.Material.Neon)
	end
end

function PlanetGenerator.BuildCompanionDroneModel(companionId: string, isGolden: boolean?, level: number?): Model
	local resolvedId = LEGACY_VOXEL_CLASS_MAP[companionId] or companionId
	local cDef = PlanetConfig.Companions[resolvedId] or PlanetConfig.Companions.BasicDrone
	local tier = cDef.Tier or 0
	local tierScale = 1.0 + tier * 0.14
	local lvScale = 1.0 + math.clamp((tonumber(level) or 1) - 1, 0, 24) * 0.015
	local totalScale = tierScale * lvScale

	-- Check Studio-imported / Blender progressive 3D FBX model in ReplicatedStorage.CustomModels first!
	local customDrone = tryCloneCustomModel(resolvedId, 4.9 * totalScale, nil, 0, isGolden)
	if customDrone then
		customDrone.Name = "CustomDrone_" .. resolvedId
		local cRoot = customDrone.PrimaryPart
		if cRoot then
			local muzzle = Instance.new("Attachment")
			muzzle.Name = "BeamMuzzle"
			muzzle.Position = Vector3.new(0, 0, -2.7 * totalScale)
			muzzle.Parent = cRoot
		end
		return customDrone
	end

	-- Fallback: if exact Tier 2/3 model wasn't imported yet, clone its Parent custom mesh scaled up + progressive barrels!
	local ancestorId = cDef.ParentId
	while ancestorId do
		local customParent = tryCloneCustomModel(ancestorId, 4.9 * totalScale, nil, 0, isGolden)
		if customParent then
			customParent.Name = "CustomUpgradedDrone_" .. resolvedId
			attachProgressiveUpgradeModules(customParent, resolvedId, cDef, totalScale)
			local cRoot = customParent.PrimaryPart
			if cRoot then
				local muzzle = Instance.new("Attachment")
				muzzle.Name = "BeamMuzzle"
				muzzle.Position = Vector3.new(0, 0, -3.2 * totalScale)
				muzzle.Parent = cRoot
			end
			return customParent
		end
		local ancDef = PlanetConfig.Companions[ancestorId]
		ancestorId = ancDef and ancDef.ParentId or nil
	end

	local m = Instance.new("Model")
	m.Name = "VoxelDrone_" .. resolvedId
	local u = 0.52 * totalScale

	local priCol = isGolden and Color3.fromRGB(255, 210, 55) or (cDef.Color or Color3.fromRGB(85, 195, 255))
	local glowCol = isGolden and Color3.fromRGB(255, 240, 120) or (cDef.BeamColor or priCol)
	local darkCol = isGolden and Color3.fromRGB(72, 58, 32) or Color3.fromRGB(34, 40, 54)
	local midCol = darkCol:Lerp(priCol, 0.25)
	local lightCol = priCol:Lerp(Color3.fromRGB(245, 248, 255), 0.38)
	local armorMat = isGolden and Enum.Material.Sandstone or Enum.Material.SmoothPlastic
	local frameMat = Enum.Material.Slate

	-- Central Voxel Cube Core (PrimaryPart)
	local body = addVoxel(m, Vector3.new(0, 0, 0), Vector3.new(5, 4, 5), u, darkCol, frameMat, "DroneCore")
	m.PrimaryPart = body

	-- Stepped Top & Bottom Armor Caps (crisp voxel bevel silhouette)
	addVoxel(m, Vector3.new(0, 2.5, 0), Vector3.new(4, 1, 4), u, priCol, armorMat, "TopCap")
	addVoxel(m, Vector3.new(0, -2.4, 0), Vector3.new(3.5, 1, 3.5), u, midCol, armorMat, "BotCap")
	-- Glowing Front Optics Strip
	addVoxel(m, Vector3.new(0, 0.6, -2.7), Vector3.new(3.2, 1.0, 0.8), u, glowCol, Enum.Material.Neon, "OpticVisor")
	-- Rear Voxel Engine Thrust Block
	addVoxel(m, Vector3.new(0, 0, 2.8), Vector3.new(3.0, 2.2, 1.0), u, darkCol, frameMat, "RearThrusterHousing")
	addVoxel(m, Vector3.new(0, 0, 3.3), Vector3.new(2.0, 1.2, 0.6), u, glowCol, Enum.Material.Neon, "RearThrusterGlow")

	local muzzleZ = -4.2 * u

	if resolvedId == "RapidPulse" or resolvedId == "TwinDrone" or resolvedId == "TripletDrone" or resolvedId == "StreamlinerDrone" or resolvedId == "MinigunVortex" or resolvedId == "TwinLaser" then
		-- FAST-FIRE GATLING / TWIN / TRIPLET / STREAMLINER VOXEL DRONE
		local isStream = (resolvedId == "StreamlinerDrone" or resolvedId == "MinigunVortex")
		local isTriplet = (resolvedId == "TripletDrone")
		local isTwin = (resolvedId == "TwinDrone" or resolvedId == "TwinLaser")
		addVoxelSym(m, Vector3.new(3.2, 0.4, 0.4), Vector3.new(1.8, 2.2, 3.6), u, priCol, armorMat, "AmmoDrum")
		addVoxelSym(m, Vector3.new(3.2, 1.7, 0.4), Vector3.new(1.2, 0.7, 2.2), u, lightCol, armorMat, "DrumTop")
		addVoxelSym(m, Vector3.new(4.4, -0.3, 1.2), Vector3.new(1.0, 1.4, 2.6), u, glowCol, Enum.Material.Neon, "CoolingVent")

		if isStream then
			-- 5 stacked telescoping streamliner cannon collars
			for sIdx = 1, 5 do
				local zOff = -2.2 - sIdx * 1.15
				local wOff = 2.0 - sIdx * 0.24
				addVoxel(m, Vector3.new(0, -0.2, zOff), Vector3.new(wOff, wOff, 1.2), u, (sIdx % 2 == 1) and darkCol or priCol, frameMat, "StreamRing_" .. sIdx)
			end
			addVoxel(m, Vector3.new(0, -0.2, -8.5), Vector3.new(0.95, 0.95, 0.7), u, glowCol, Enum.Material.Neon, "StreamTip")
			muzzleZ = -8.7 * u
		elseif isTriplet then
			-- 3 front barrels: center raised slightly ahead of twin side barrels
			addVoxel(m, Vector3.new(0, 0.2, -5.0), Vector3.new(1.05, 1.05, 5.2), u, darkCol, frameMat, "TripletCenter")
			addVoxel(m, Vector3.new(0, 0.2, -7.7), Vector3.new(1.15, 1.15, 0.75), u, glowCol, Enum.Material.Neon, "TripletCenterTip")
			addVoxelSym(m, Vector3.new(1.75, -0.45, -4.3), Vector3.new(0.95, 0.95, 4.2), u, darkCol, frameMat, "TripletSide")
			addVoxelSym(m, Vector3.new(1.75, -0.45, -6.5), Vector3.new(1.05, 1.05, 0.7), u, glowCol, Enum.Material.Neon, "TripletSideTip")
			muzzleZ = -7.8 * u
		elseif isTwin then
			-- 2 wide rapid-laser cannon pods
			addVoxelSym(m, Vector3.new(1.6, -0.2, -4.5), Vector3.new(1.2, 1.2, 4.8), u, darkCol, frameMat, "TwinBarrel")
			addVoxelSym(m, Vector3.new(1.6, -0.2, -7.0), Vector3.new(1.3, 1.3, 0.8), u, glowCol, Enum.Material.Neon, "TwinTip")
			muzzleZ = -7.2 * u
		else
			-- RapidPulse: sleek twin stacked rapid voxel barrels
			addVoxelSym(m, Vector3.new(1.1, -0.2, -4.0), Vector3.new(0.9, 1.0, 4.2), u, darkCol, frameMat, "GatBarrel")
			addVoxelSym(m, Vector3.new(1.1, -0.2, -6.2), Vector3.new(0.95, 1.05, 0.7), u, glowCol, Enum.Material.Neon, "GatTip")
			muzzleZ = -6.4 * u
		end

	elseif resolvedId == "HeavyCannon" or resolvedId == "DestroyerDrone" or resolvedId == "AnnihilatorDrone" or resolvedId == "HybridDrone" or resolvedId == "AnnihilatorCore" or resolvedId == "RailJuggernaut" then
		-- SLOW / HUGE-DAMAGE DESTROYER / ANNIHILATOR / HYBRID SIEGE VOXEL DRONE
		local isAnnihilator = (resolvedId == "AnnihilatorDrone" or resolvedId == "AnnihilatorCore")
		local isHybrid = (resolvedId == "HybridDrone")
		local isRail = (resolvedId == "RailJuggernaut")
		-- Heavy armored pauldrons
		addVoxelSym(m, Vector3.new(3.8, 0.6, 0.3), Vector3.new(2.4, 3.8, 4.6), u, priCol, armorMat, "HeavyPauldron")
		addVoxelSym(m, Vector3.new(3.8, 2.8, 0.3), Vector3.new(1.8, 1.0, 3.6), u, darkCol, frameMat, "PauldronTrim")
		addVoxelSym(m, Vector3.new(5.2, 0.2, 1.4), Vector3.new(0.8, 2.2, 2.4), u, glowCol, Enum.Material.Neon, "ReactorCell")

		if isRail then
			addVoxelSym(m, Vector3.new(1.3, -0.1, -5.6), Vector3.new(0.9, 1.4, 7.6), u, darkCol, frameMat, "RailProng")
			for seg = 1, 3 do
				addVoxel(m, Vector3.new(0, -0.1, -3.2 - seg * 1.8), Vector3.new(2.2, 0.9, 0.65), u, glowCol, Enum.Material.Neon, "RailCoil_" .. seg)
			end
			muzzleZ = -9.5 * u
		else
			local boreW = isAnnihilator and 3.8 or 2.8
			local barrelL = isAnnihilator and 6.4 or 5.3
			addVoxel(m, Vector3.new(0, -0.2, -4.4), Vector3.new(boreW, boreW, barrelL), u, darkCol, frameMat, "SiegeBarrel")
			addVoxel(m, Vector3.new(0, -0.2, -4.4 - barrelL * 0.5 + 0.4), Vector3.new(boreW + 0.7, boreW + 0.7, 1.3), u, priCol, armorMat, "MuzzleCollar")
			addVoxel(m, Vector3.new(0, -0.2, -4.4 - barrelL * 0.5 - 0.1), Vector3.new(boreW * 0.65, boreW * 0.65, 0.55), u, glowCol, Enum.Material.Neon, "SiegeCore")
			if isHybrid then
				-- Hybrid rear auto-drone spawner chute + mini dorsal swarm cube
				addVoxel(m, Vector3.new(0, 0.2, 4.6), Vector3.new(2.6, 2.2, 2.4), u, priCol, armorMat, "HybridSpawnerBay")
				addVoxel(m, Vector3.new(0, 3.8, 0.5), Vector3.new(2.0, 1.6, 2.0), u, glowCol, Enum.Material.Neon, "HybridAutoCube")
			end
			muzzleZ = (-4.5 - barrelL * 0.5) * u
		end

	elseif resolvedId == "LongRangeScout" or resolvedId == "SniperDrone" or resolvedId == "RangerDrone" or resolvedId == "StalkerDrone" or resolvedId == "OrbitalSniper" or resolvedId == "HunterDrone" then
		-- LONG-RANGE SNIPER / RANGER / STALKER VOXEL DRONE
		local isRanger = (resolvedId == "RangerDrone" or resolvedId == "OrbitalSniper")
		local isStalker = (resolvedId == "StalkerDrone")
		local isHunter = (resolvedId == "HunterDrone")
		-- Stepped swept delta wings (Stalker gets sleek stealth swept wings)
		addVoxelSym(m, Vector3.new(3.8, 0, 1.2), Vector3.new(2.6, 0.8, 3.0), u, isStalker and darkCol or priCol, armorMat, "DeltaWingInner")
		addVoxelSym(m, Vector3.new(5.8, -0.2, 2.2), Vector3.new(2.2, 0.7, 2.2), u, isStalker and priCol or lightCol, armorMat, "DeltaWingTip")
		addVoxelSym(m, Vector3.new(5.8, 0.4, 2.2), Vector3.new(0.8, 0.6, 1.6), u, glowCol, Enum.Material.Neon, "WingBeacon")
		addVoxel(m, Vector3.new(0, 3.6, 0.4), Vector3.new(2.0, 1.4, 2.0), u, darkCol, frameMat, "Rangefinder")
		addVoxel(m, Vector3.new(0, 3.8, -0.7), Vector3.new(1.2, 0.8, 0.6), u, glowCol, Enum.Material.Neon, "ScopeLens")

		if isHunter then
			addVoxelSym(m, Vector3.new(1.1, -0.2, -5.6), Vector3.new(0.8, 0.8, 7.0), u, darkCol, frameMat, "HunterBarrel")
			addVoxelSym(m, Vector3.new(1.1, -0.2, -9.2), Vector3.new(0.95, 0.95, 0.7), u, glowCol, Enum.Material.Neon, "HunterTip")
			muzzleZ = -9.4 * u
		else
			local len = isRanger and 10.6 or (isStalker and 8.8 or 7.6)
			local bore = isStalker and 1.35 or 1.1
			addVoxel(m, Vector3.new(0, -0.2, -2.5 - len * 0.5), Vector3.new(bore, bore, len), u, darkCol, frameMat, "SniperBarrel")
			addVoxel(m, Vector3.new(0, -0.2, -2.5 - len * 0.45), Vector3.new(bore + 0.6, bore + 0.6, 1.0), u, priCol, armorMat, "FocusRingA")
			addVoxel(m, Vector3.new(0, -0.2, -2.5 - len * 0.78), Vector3.new(bore + 0.4, bore + 0.4, 0.8), u, glowCol, Enum.Material.Neon, "FocusRingB")
			addVoxel(m, Vector3.new(0, -0.2, -2.5 - len - 0.3), Vector3.new(bore + 0.1, bore + 0.1, 0.7), u, glowCol, Enum.Material.Neon, "SniperTip")
			muzzleZ = (-2.6 - len) * u
		end

	elseif resolvedId == "SpreadShot" or resolvedId == "FlankDrone" or resolvedId == "PentaShotDrone" or resolvedId == "OctoDrone" or resolvedId == "PentaBlaster" or resolvedId == "OctoBarrage" then
		-- MULTI-BULLET SPREAD / FLANK / PENTA / 360 OCTO VOXEL DRONE
		local isOcto = (resolvedId == "OctoDrone" or resolvedId == "OctoBarrage")
		local isFlank = (resolvedId == "FlankDrone")
		if isOcto then
			-- 8 radial 360-degree barrels around the octagonal drone body
			addVoxel(m, Vector3.new(0, 3.2, 0), Vector3.new(4.2, 0.9, 4.2), u, priCol, armorMat, "OctoTopPlate")
			for octIdx = 1, 8 do
				local a = (octIdx - 1) * (math.pi / 4)
				local piv = CFrame.Angles(0, a, 0)
				createPart({
					Name = "OctoBarrel_" .. octIdx,
					Shape = Enum.PartType.Block,
					Size = Vector3.new(0.95, 0.95, 3.2) * u,
					CFrame = piv * CFrame.new(0, -0.2 * u, -4.0 * u),
					Color = darkCol,
					Material = frameMat,
					Parent = m,
				})
				createPart({
					Name = "OctoTip_" .. octIdx,
					Shape = Enum.PartType.Block,
					Size = Vector3.new(1.05, 1.05, 0.65) * u,
					CFrame = piv * CFrame.new(0, -0.2 * u, -5.8 * u),
					Color = glowCol,
					Material = Enum.Material.Neon,
					Parent = m,
				})
			end
			muzzleZ = -5.9 * u
		elseif isFlank then
			-- Front cannon + opposite rear flank cannon + twin stabilizer fins
			addVoxelSym(m, Vector3.new(3.6, 0.2, 0), Vector3.new(1.8, 1.6, 3.4), u, priCol, armorMat, "FlankFin")
			addVoxel(m, Vector3.new(0, -0.2, -4.4), Vector3.new(1.5, 1.5, 4.2), u, darkCol, frameMat, "FlankFront")
			addVoxel(m, Vector3.new(0, -0.2, -6.6), Vector3.new(1.6, 1.6, 0.7), u, glowCol, Enum.Material.Neon, "FlankFrontTip")
			addVoxel(m, Vector3.new(0, -0.2, 4.4), Vector3.new(1.5, 1.5, 4.2), u, darkCol, frameMat, "FlankRear")
			addVoxel(m, Vector3.new(0, -0.2, 6.6), Vector3.new(1.6, 1.6, 0.7), u, glowCol, Enum.Material.Neon, "FlankRearTip")
			muzzleZ = -6.7 * u
		else
			local nozzleCount = 5
			addVoxel(m, Vector3.new(0, -0.2, -2.6), Vector3.new(6.8, 2.2, 1.4), u, priCol, armorMat, "SpreadBow")
			addVoxelSym(m, Vector3.new(3.8, 0.4, 0.6), Vector3.new(1.8, 2.0, 2.8), u, lightCol, armorMat, "FlakPod")

			local half = (nozzleCount - 1) * 0.5
			for nIdx = 1, nozzleCount do
				local rel = nIdx - 1 - half
				local angY = math.rad(-rel * 11)
				local xPos = rel * 1.15
				local nozzlePivot = CFrame.new(Vector3.new(xPos, -0.2, -3.2) * u) * CFrame.Angles(0, angY, 0)
				createPart({
					Name = "SpreadBarrel_" .. nIdx,
					Shape = Enum.PartType.Block,
					Size = Vector3.new(0.85, 0.85, 2.6) * u,
					CFrame = nozzlePivot * CFrame.new(0, 0, -1.2 * u),
					Color = darkCol,
					Material = frameMat,
					Parent = m,
				})
				createPart({
					Name = "SpreadTip_" .. nIdx,
					Shape = Enum.PartType.Block,
					Size = Vector3.new(0.95, 0.95, 0.55) * u,
					CFrame = nozzlePivot * CFrame.new(0, 0, -2.5 * u),
					Color = glowCol,
					Material = Enum.Material.Neon,
					Parent = m,
				})
			end
			muzzleZ = -5.6 * u
		end

	elseif resolvedId == "StickyBomber" or resolvedId == "TrapperDrone" or resolvedId == "MegaC4Drone" or resolvedId == "ClusterSapperDrone" or resolvedId == "ClusterSapper" or resolvedId == "NovaDemolisher" then
		-- STICKY BOMB / TRAPPER / MEGA C4 / CLUSTER SAPPER VOXEL DRONE
		local isCluster = (resolvedId == "ClusterSapperDrone" or resolvedId == "ClusterSapper")
		local isMegaC4 = (resolvedId == "MegaC4Drone" or resolvedId == "NovaDemolisher")
		local isTrapper = (resolvedId == "TrapperDrone")
		local hazardDark = Color3.fromRGB(28, 30, 38)
		local hazardYellow = Color3.fromRGB(255, 195, 38)
		local armedRed = Color3.fromRGB(255, 65, 55)

		addVoxel(m, Vector3.new(0, 3.2, 0.2), Vector3.new(2.2, 1.2, 2.6), u, hazardYellow, armorMat, "HazardDeck")
		addVoxel(m, Vector3.new(0, 4.1, 0.2), Vector3.new(1.1, 0.9, 1.1), u, armedRed, Enum.Material.Neon, "DetonatorBeacon")

		addVoxelSym(m, Vector3.new(3.5, -0.4, 0.3), Vector3.new(1.6, 2.4, 3.6), u, hazardDark, frameMat, "BombRack")
		addVoxelSym(m, Vector3.new(4.2, -0.2, -0.6), Vector3.new(1.1, 1.1, 1.1), u, armedRed, Enum.Material.Neon, "RackMineFront")
		addVoxelSym(m, Vector3.new(4.2, -0.2, 1.1), Vector3.new(1.1, 1.1, 1.1), u, hazardYellow, Enum.Material.Neon, "RackMineRear")

		if isCluster then
			addVoxelSym(m, Vector3.new(1.4, -0.2, -3.9), Vector3.new(1.6, 1.8, 3.2), u, hazardDark, frameMat, "ClusterChute")
			addVoxelSym(m, Vector3.new(1.4, -0.2, -5.6), Vector3.new(1.75, 1.95, 0.65), u, hazardYellow, armorMat, "ClusterLip")
			muzzleZ = -5.8 * u
		elseif isMegaC4 then
			addVoxel(m, Vector3.new(0, 2.8, 0.2), Vector3.new(3.4, 2.0, 3.6), u, armedRed, Enum.Material.Neon, "NovaVolatileTank")
			addVoxel(m, Vector3.new(0, -0.3, -4.1), Vector3.new(3.4, 3.0, 3.8), u, hazardDark, frameMat, "NovaMortar")
			addVoxel(m, Vector3.new(0, -0.3, -6.1), Vector3.new(3.8, 3.3, 0.85), u, hazardYellow, armorMat, "NovaMortarRim")
			muzzleZ = -6.3 * u
		elseif isTrapper then
			addVoxel(m, Vector3.new(0, -0.2, -3.8), Vector3.new(2.2, 2.0, 2.6), u, hazardDark, frameMat, "TrapperNeck")
			addVoxel(m, Vector3.new(0, -0.2, -5.4), Vector3.new(3.4, 3.0, 1.1), u, priCol, armorMat, "TrapperFlareLip")
			muzzleZ = -6.0 * u
		else
			addVoxel(m, Vector3.new(0, -0.2, -3.8), Vector3.new(2.4, 2.2, 2.8), u, hazardDark, frameMat, "MortarChute")
			addVoxel(m, Vector3.new(0, -0.2, -5.3), Vector3.new(2.7, 2.5, 0.7), u, hazardYellow, armorMat, "MortarRim")
			muzzleZ = -5.5 * u
		end

	elseif resolvedId == "OmniverseEye" or resolvedId == "SingularityArchon" then
		-- MYTHIC ENDGAME VOXEL MONOLITH DRONES
		addVoxelSym(m, Vector3.new(4.2, 0.6, 0.4), Vector3.new(1.4, 5.2, 2.4), u, priCol, Enum.Material.Neon, "MythicWingA")
		addVoxelSym(m, Vector3.new(5.8, -0.4, 1.2), Vector3.new(1.2, 3.8, 1.8), u, darkCol, frameMat, "MythicWingB")
		addVoxel(m, Vector3.new(0, 3.8, 0), Vector3.new(2.4, 2.4, 2.4), u, glowCol, Enum.Material.Neon, "CrownCube")
		addVoxel(m, Vector3.new(0, -0.2, -4.6), Vector3.new(2.2, 2.2, 4.4), u, darkCol, frameMat, "ApexBarrel")
		addVoxel(m, Vector3.new(0, -0.2, -7.0), Vector3.new(2.5, 2.5, 0.9), u, glowCol, Enum.Material.Neon, "ApexTip")
		muzzleZ = -7.2 * u

	else
		-- BasicDrone (Starter Tier 0 Voxel Scout)
		addVoxelSym(m, Vector3.new(3.2, 0, 0.8), Vector3.new(1.6, 1.2, 2.6), u, lightCol, armorMat, "StarterWinglet")
		addVoxel(m, Vector3.new(0, -0.2, -3.7), Vector3.new(1.3, 1.3, 2.8), u, darkCol, frameMat, "BasicBarrel")
		addVoxel(m, Vector3.new(0, -0.2, -5.2), Vector3.new(1.4, 1.4, 0.6), u, glowCol, Enum.Material.Neon, "BasicTip")
		muzzleZ = -5.3 * u
	end

	-- Muzzle attachment cleanly placed at the front tip (-Z)
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "BeamMuzzle"
	muzzle.Position = Vector3.new(0, -0.2 * u, muzzleZ)
	muzzle.Parent = body

	return m
end

-- ============================================================================
-- 2C. VOXEL STICKY BOMB MODEL BUILDER (Claws + Hazard Cube + Blinking Neon LED)
-- ============================================================================
function PlanetGenerator.BuildStickyBombModel(bombColor: Color3?, scale: number?): Model
	local s = scale or 1.0
	local customBomb = tryCloneCustomModel("StickyBomb", 2.2 * s, bombColor, 0.25, false)
	if customBomb then
		customBomb.Name = "CustomStickyBomb"
		local bRoot = customBomb.PrimaryPart
		if bRoot and not customBomb:FindFirstChild("BombLED", true) then
			local led = addVoxel(customBomb, Vector3.new(0, 1.3 * s, 0), Vector3.new(0.8, 0.8, 0.8), 1, bombColor or Color3.fromRGB(255, 85, 45), Enum.Material.Neon, "BombLED")
			led.Parent = customBomb
		end
		return customBomb
	end
	local u = 0.55 * s
	local mainCol = bombColor or Color3.fromRGB(255, 85, 45)
	local m = Instance.new("Model")
	m.Name = "VoxelStickyBomb"

	local core = addVoxel(m, Vector3.new(0, 0, 0), Vector3.new(2.8, 2.2, 2.8), u, Color3.fromRGB(28, 32, 44), Enum.Material.Slate, "BombCore")
	m.PrimaryPart = core

	-- Hazard yellow accent trim collar
	addVoxel(m, Vector3.new(0, 0.35, 0), Vector3.new(3.1, 0.65, 3.1), u, Color3.fromRGB(255, 195, 42), Enum.Material.SmoothPlastic, "HazardTrim")

	-- 4 magnetic voxel claws on the corners
	addVoxelSym(m, Vector3.new(1.4, -0.9, 1.4), Vector3.new(0.9, 1.1, 0.9), u, Color3.fromRGB(72, 82, 105), Enum.Material.Concrete, "MagnetClawF")
	addVoxelSym(m, Vector3.new(1.4, -0.9, -1.4), Vector3.new(0.9, 1.1, 0.9), u, Color3.fromRGB(72, 82, 105), Enum.Material.Concrete, "MagnetClawB")

	-- Blinking Neon Detonator LED on top
	addVoxel(m, Vector3.new(0, 1.45, 0), Vector3.new(1.3, 0.95, 1.3), u, mainCol, Enum.Material.Neon, "BombLED")

	return m
end

-- ============================================================================
-- 3. NATURAL SURFACE BIOME LANDMARKS (Matte Wood, LeafyGrass, Rock, Snow)
-- ============================================================================
local function buildContinentDetails(
	model: Instance,
	originPos: Vector3,
	normal: Vector3,
	twist: number,
	featureId: string,
	radius: number,
	landColor: Color3,
	treeColor: Color3,
	rockColor: Color3,
	rockMat: Enum.Material,
	index: number
)
	local surfCF = radialCFrame(originPos, normal, radius * 1.03, twist)

	-- Rugged Mountain Range with Snow Cap
	local mtnBaseCF = surfCF * CFrame.new(radius * 0.09, 0, radius * 0.05) * CFrame.Angles(0, math.rad(index * 37), 0)
	local mtnH = radius * 0.18
	local mtnW = radius * 0.14

	createWedge({
		Name = "MountainSlopeA_" .. index,
		Size = Vector3.new(mtnW, mtnH, mtnW * 0.78),
		CFrame = mtnBaseCF * CFrame.new(0, mtnH * 0.32, -mtnW * 0.39),
		Color = rockColor,
		Material = rockMat,
		Parent = model,
	})
	createWedge({
		Name = "MountainSlopeB_" .. index,
		Size = Vector3.new(mtnW, mtnH, mtnW * 0.78),
		CFrame = mtnBaseCF * CFrame.new(0, mtnH * 0.32, mtnW * 0.39) * CFrame.Angles(0, math.rad(180), 0),
		Color = rockColor:Lerp(Color3.fromRGB(28, 32, 40), 0.18),
		Material = rockMat,
		Parent = model,
	})
	createPart({
		Name = "MountainSnowCap_" .. index,
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(mtnW * 0.58, mtnH * 0.36, mtnW * 0.58),
		CFrame = mtnBaseCF * CFrame.new(0, mtnH * 0.72, 0),
		Color = Color3.fromRGB(238, 244, 250),
		Material = Enum.Material.Snow,
		Parent = model,
	})

	local featCF = surfCF * CFrame.new(-radius * 0.08, 0, -radius * 0.05)

	if featureId == "Forests" then
		-- Natural Wood trunk + LeafyGrass / Grass canopies (zero plastic shine!)
		for t = 1, 2 do
			local tOff = (t == 1) and CFrame.new(0, 0, 0) or CFrame.new(radius * 0.07, -radius * 0.01, radius * 0.06)
			local tScale = (t == 1) and 1.0 or 0.78
			local trunkH = radius * 0.14 * tScale
			local baseCF = featCF * tOff
			createPart({
				Name = string.format("TreeTrunk_%d_%d", index, t),
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(trunkH, radius * 0.045 * tScale, radius * 0.045 * tScale),
				CFrame = baseCF * CFrame.new(0, trunkH * 0.4, 0) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(102, 66, 36),
				Material = Enum.Material.Wood,
				Parent = model,
			})
			createPart({
				Name = string.format("TreeCanopyLow_%d_%d", index, t),
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(radius * 0.16 * tScale, radius * 0.11 * tScale, radius * 0.16 * tScale),
				CFrame = baseCF * CFrame.new(0, trunkH * 0.85, 0),
				Color = treeColor,
				Material = Enum.Material.LeafyGrass,
				Parent = model,
			})
			createPart({
				Name = string.format("TreeCanopyTop_%d_%d", index, t),
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(radius * 0.11 * tScale, radius * 0.09 * tScale, radius * 0.11 * tScale),
				CFrame = baseCF * CFrame.new(0, trunkH * 1.32, 0),
				Color = treeColor:Lerp(Color3.fromRGB(185, 225, 120), 0.22),
				Material = Enum.Material.Grass,
				Parent = model,
			})
		end
	elseif featureId == "Crystals" then
		local angles = {
			CFrame.Angles(math.rad(8), 0, math.rad(-10)),
			CFrame.Angles(math.rad(-16), math.rad(45), math.rad(22)),
			CFrame.Angles(math.rad(20), math.rad(-60), math.rad(-24)),
		}
		for cIdx, ang in ipairs(angles) do
			local h = radius * (0.21 - cIdx * 0.035)
			local w = radius * (0.055 - cIdx * 0.008)
			local shardCF = featCF * ang * CFrame.new(0, h * 0.42, 0)
			createPart({
				Name = string.format("CrystalShaft_%d_%d", index, cIdx),
				Size = Vector3.new(w, h, w),
				CFrame = shardCF,
				Color = treeColor,
				Material = (cIdx == 1) and Enum.Material.Neon or Enum.Material.Limestone,
				Parent = model,
			})
		end
	elseif featureId == "Volcanoes" then
		local vHeight = radius * 0.16
		local vDiam = radius * 0.22
		createPart({
			Name = "VolcanoBase_" .. index,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(vDiam, vHeight * 1.3, vDiam),
			CFrame = featCF * CFrame.new(0, vHeight * 0.2, 0),
			Color = Color3.fromRGB(45, 42, 48),
			Material = Enum.Material.Basalt,
			Parent = model,
		})
		createPart({
			Name = "VolcanoCraterRim_" .. index,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(vHeight * 0.65, vDiam * 0.62, vDiam * 0.62),
			CFrame = featCF * CFrame.new(0, vHeight * 0.55, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = rockColor,
			Material = Enum.Material.CrackedLava,
			Parent = model,
		})
		-- Molten lava vent inside crater (legitimate thermal glow)
		createPart({
			Name = "VolcanoLavaPool_" .. index,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(vHeight * 0.72, vDiam * 0.42, vDiam * 0.42),
			CFrame = featCF * CFrame.new(0, vHeight * 0.58, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 115, 20),
			Material = Enum.Material.Neon,
			Parent = model,
		})
	elseif featureId == "Citadels" then
		createPart({
			Name = "CitadelPlaza_" .. index,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(radius * 0.04, radius * 0.20, radius * 0.20),
			CFrame = featCF * CFrame.new(0, radius * 0.01, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = rockColor,
			Material = Enum.Material.Concrete,
			Parent = model,
		})
		createPart({
			Name = "CitadelMainTower_" .. index,
			Size = Vector3.new(radius * 0.065, radius * 0.24, radius * 0.065),
			CFrame = featCF * CFrame.new(0, radius * 0.11, 0),
			Color = rockColor:Lerp(Color3.fromRGB(190, 200, 215), 0.25),
			Material = Enum.Material.Slate,
			Parent = model,
		})
	elseif featureId == "CoralReefs" then
		createPart({
			Name = "CoralDome_" .. index,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(radius * 0.16, radius * 0.11, radius * 0.16),
			CFrame = featCF * CFrame.new(0, radius * 0.04, 0),
			Color = treeColor,
			Material = Enum.Material.Sandstone,
			Parent = model,
		})
		createPart({
			Name = "CoralBranch_" .. index,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(radius * 0.16, radius * 0.045, radius * 0.045),
			CFrame = featCF * CFrame.new(radius * 0.04, radius * 0.08, 0) * CFrame.Angles(0, 0, math.rad(72)),
			Color = treeColor:Lerp(Color3.fromRGB(245, 235, 210), 0.35),
			Material = Enum.Material.Limestone,
			Parent = model,
		})
	elseif featureId == "FloatingIsles" then
		local skyCF = featCF * CFrame.new(0, radius * 0.22, 0)
		createPart({
			Name = "SkyIslandTop_" .. index,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(radius * 0.045, radius * 0.19, radius * 0.19),
			CFrame = skyCF * CFrame.Angles(0, 0, math.rad(90)),
			Color = landColor,
			Material = Enum.Material.Grass,
			Parent = model,
		})
		createPart({
			Name = "SkyIslandRockBase_" .. index,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(radius * 0.15, radius * 0.11, radius * 0.15),
			CFrame = skyCF * CFrame.new(0, -radius * 0.04, 0),
			Color = rockColor,
			Material = rockMat,
			Parent = model,
		})
	end
end

-- ============================================================================
-- 4. REFINED PLANETARY FLIGHT TRAILS & SUBTLE COSMIC WAKE
-- ============================================================================
local function attachPlanetaryFlightVFX(root: BasePart, radius: number, atmoColor: Color3, ringColor: Color3)
	local leftAtt0 = Instance.new("Attachment")
	leftAtt0.Name = "TrailLeft0"
	leftAtt0.Position = Vector3.new(-radius * 0.72, radius * 0.06, 0)
	leftAtt0.Parent = root

	local leftAtt1 = Instance.new("Attachment")
	leftAtt1.Name = "TrailLeft1"
	leftAtt1.Position = Vector3.new(-radius * 0.72, -radius * 0.06, 0)
	leftAtt1.Parent = root

	local rightAtt0 = Instance.new("Attachment")
	rightAtt0.Name = "TrailRight0"
	rightAtt0.Position = Vector3.new(radius * 0.72, radius * 0.06, 0)
	rightAtt0.Parent = root

	local rightAtt1 = Instance.new("Attachment")
	rightAtt1.Name = "TrailRight1"
	rightAtt1.Position = Vector3.new(radius * 0.72, -radius * 0.06, 0)
	rightAtt1.Parent = root

	local coreAtt0 = Instance.new("Attachment")
	coreAtt0.Name = "CoreTrail0"
	coreAtt0.Position = Vector3.new(0, radius * 0.18, 0)
	coreAtt0.Parent = root

	local coreAtt1 = Instance.new("Attachment")
	coreAtt1.Name = "CoreTrail1"
	coreAtt1.Position = Vector3.new(0, -radius * 0.18, 0)
	coreAtt1.Parent = root

	local function makeTrail(name: string, a0: Attachment, a1: Attachment, c1: Color3, c2: Color3, lifetime: number): Trail
		local tr = Instance.new("Trail")
		tr.Name = name
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Lifetime = lifetime
		tr.MinLength = 0.8
		tr.FaceCamera = true
		tr.LightEmission = 0.35
		tr.LightInfluence = 0.2
		tr.Color = ColorSequence.new(c1, c2)
		tr.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(0.45, 0.78),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		tr.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85),
			NumberSequenceKeypoint.new(0.5, 0.45),
			NumberSequenceKeypoint.new(1, 0.0),
		})
		tr.Parent = root
		return tr
	end

	makeTrail("LeftAirTrail", leftAtt0, leftAtt1, atmoColor, Color3.fromRGB(210, 225, 245), 0.65)
	makeTrail("RightAirTrail", rightAtt0, rightAtt1, atmoColor, Color3.fromRGB(210, 225, 245), 0.65)
	makeTrail("CoreWakeTrail", coreAtt0, coreAtt1, ringColor, atmoColor, 0.90)

	local wakeParticles = Instance.new("ParticleEmitter")
	wakeParticles.Name = "PlanetarySlipstreamVFX"
	wakeParticles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	wakeParticles.Color = ColorSequence.new(atmoColor, Color3.fromRGB(235, 242, 255))
	wakeParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, radius * 0.035),
		NumberSequenceKeypoint.new(0.5, radius * 0.06),
		NumberSequenceKeypoint.new(1, 0),
	})
	wakeParticles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	wakeParticles.Lifetime = NumberRange.new(0.35, 0.75)
	wakeParticles.Rate = 0 -- Driven dynamically by velocity in PlanetClient!
	wakeParticles.Speed = NumberRange.new(4, 12)
	wakeParticles.SpreadAngle = Vector2.new(35, 35)
	wakeParticles.LightEmission = 0.5
	wakeParticles.Parent = root
end

local function attachPlanetWorldHUD(pRoot: BasePart, model: Model, radius: number, displayTitle: string, accentColor: Color3)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "PlanetHUDTag"
	billboard.Adornee = pRoot
	billboard.Size = UDim2.new(0, 224, 0, 52)
	billboard.StudsOffset = Vector3.new(0, radius * 1.48, 0)
	billboard.AlwaysOnTop = false
	billboard.LightInfluence = 0
	billboard.MaxDistance = 520
	billboard.Parent = pRoot

	local tagCard = Instance.new("Frame")
	tagCard.Size = UDim2.fromScale(1, 1)
	tagCard.BackgroundColor3 = Color3.fromRGB(10, 14, 26)
	tagCard.BackgroundTransparency = 0.18
	tagCard.Parent = billboard
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(0, 8)
	tc.Parent = tagCard
	local ts = Instance.new("UIStroke")
	ts.Color = accentColor
	ts.Thickness = 1.4
	ts.Transparency = 0.25
	ts.Parent = tagCard

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "TitleLabel"
	titleLabel.Size = UDim2.new(1, -12, 0, 17)
	titleLabel.Position = UDim2.new(0, 6, 0, 3)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = string.upper(displayTitle)
	titleLabel.TextColor3 = Color3.fromRGB(244, 248, 255)
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.TextSize = 11
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
	titleLabel.Parent = tagCard

	local classLabel = Instance.new("TextLabel")
	classLabel.Name = "ClassLabel"
	classLabel.Size = UDim2.new(1, -12, 0, 13)
	classLabel.Position = UDim2.new(0, 6, 0, 20)
	classLabel.BackgroundTransparency = 1
	classLabel.Text = "Basic Drone"
	classLabel.TextColor3 = accentColor
	classLabel.Font = Enum.Font.GothamBold
	classLabel.TextSize = 10
	classLabel.TextTruncate = Enum.TextTruncate.AtEnd
	classLabel.Parent = tagCard

	local hpBg = Instance.new("Frame")
	hpBg.Name = "HPBarBg"
	hpBg.Size = UDim2.new(1, -16, 0, 10)
	hpBg.Position = UDim2.new(0, 8, 1, -14)
	hpBg.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
	hpBg.BorderSizePixel = 0
	hpBg.Parent = tagCard
	local hpc = Instance.new("UICorner")
	hpc.CornerRadius = UDim.new(1, 0)
	hpc.Parent = hpBg

	local hpFill = Instance.new("Frame")
	hpFill.Name = "HPFill"
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = Color3.fromRGB(102, 242, 118)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBg
	local hfc = Instance.new("UICorner")
	hfc.CornerRadius = UDim.new(1, 0)
	hfc.Parent = hpFill

	local hpTxt = Instance.new("TextLabel")
	hpTxt.Name = "HPText"
	hpTxt.Size = UDim2.fromScale(1, 1)
	hpTxt.BackgroundTransparency = 1
	hpTxt.Text = "150 / 150"
	hpTxt.TextColor3 = Color3.fromRGB(255, 255, 255)
	hpTxt.Font = Enum.Font.GothamBlack
	hpTxt.TextSize = 8
	hpTxt.Parent = hpBg

	local function refreshHUD()
		local lv = tonumber(model:GetAttribute("PlanetLevel")) or 1
		local cls = tostring(model:GetAttribute("ClassName") or "Basic Drone")
		titleLabel.Text = string.upper(string.format("%s • LV.%d", displayTitle, lv))
		classLabel.Text = cls

		local curHP = tonumber(model:GetAttribute("HP"))
		local maxHP = tonumber(model:GetAttribute("MaxHP"))
		if curHP and maxHP and maxHP > 0 then
			local ratio = math.clamp(curHP / maxHP, 0, 1)
			hpFill.Size = UDim2.fromScale(ratio, 1)
			if ratio > 0.55 then
				hpFill.BackgroundColor3 = Color3.fromRGB(102, 242, 118)
			elseif ratio > 0.25 then
				hpFill.BackgroundColor3 = Color3.fromRGB(255, 206, 58)
			else
				hpFill.BackgroundColor3 = Color3.fromRGB(255, 85, 85)
			end
			hpTxt.Text = string.format("%s / %s", PlanetConfig.FormatNumber(curHP), PlanetConfig.FormatNumber(maxHP))
		end
	end

	model:GetAttributeChangedSignal("HP"):Connect(refreshHUD)
	model:GetAttributeChangedSignal("MaxHP"):Connect(refreshHUD)
	model:GetAttributeChangedSignal("PlanetLevel"):Connect(refreshHUD)
	model:GetAttributeChangedSignal("ClassName"):Connect(refreshHUD)
	task.defer(refreshHUD)
end

-- ============================================================================
-- 5. COMPLETE 3D PLANET MODEL GENERATOR (Uses Imported Planet_* Skins!)
-- ============================================================================
function PlanetGenerator.BuildPlanetModel(
	playerName: string,
	look: any,
	_unusedSpeciesId: string?,
	_unusedEvoId: string?,
	planetTierScale: number,
	hideBillboard: boolean?
): Model
	local model = Instance.new("Model")
	model.Name = "Planet_" .. playerName
	pcall(function()
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)

	local safeLook = (type(look) == "table") and look or PlanetConfig.DefaultPlanetLook
	local pType = PlanetConfig.PlanetTypes[safeLook.Biome] or PlanetConfig.PlanetTypes.Terrestrial

	local defColors = pType.DefaultColors
	local waterColor = resolveColor(safeLook.WaterColor, resolveColor(defColors.WaterColor, Color3.fromRGB(22, 105, 205)))
	local landColor = resolveColor(safeLook.LandColor, resolveColor(defColors.LandColor, Color3.fromRGB(58, 168, 72)))
	local treeColor = resolveColor(safeLook.TreeColor, resolveColor(defColors.TreeColor, Color3.fromRGB(34, 138, 48)))
	local rockColor = resolveColor(safeLook.RockColor, resolveColor(defColors.RockColor, Color3.fromRGB(122, 126, 136)))
	local atmoColor = resolveColor(safeLook.AtmosphereColor, resolveColor(defColors.AtmosphereColor, Color3.fromRGB(95, 180, 240)))
	local cloudColor = resolveColor(safeLook.CloudColor, resolveColor(defColors.CloudColor, Color3.fromRGB(242, 246, 250)))
	local ringColor = resolveColor(safeLook.RingColor, resolveColor(defColors.RingColor, Color3.fromRGB(215, 185, 130)))

	local rawWaterMat = safeLook.WaterMaterial or pType.DefaultMaterials.WaterMaterial
	local waterMat = resolveMaterial(rawWaterMat, Enum.Material.Slate)
	local landMat = resolveMaterial(safeLook.LandMaterial or pType.DefaultMaterials.LandMaterial, Enum.Material.Grass)
	local rockMat = resolveMaterial(safeLook.RockMaterial or pType.DefaultMaterials.RockMaterial, Enum.Material.Rock)

	local diameter = 36 * math.clamp(planetTierScale or 1.0, 0.45, 2.6)
	local radius = diameter * 0.5
	local originPos = Vector3.zero
	local originCF = CFrame.new(originPos)

	local shapeId = safeLook.CoreShape or "RoundSphere"

	-- Resolve Land Coverage setting
	local covId = safeLook.LandCoverage or "MajorContinents"
	local covScale = 1.42
	local covRatio = 0.88
	if PlanetConfig.LandCoverages then
		for _, cDef in ipairs(PlanetConfig.LandCoverages) do
			if cDef.Id == covId then
				covScale = cDef.Scale
				covRatio = cDef.ContinentRatio
				break
			end
		end
	end

	local accentGlow = atmoColor
	local customPlanetMap: { [string]: string } = {
		Terrestrial = "Planet_Terrestrial",
		Oceanic = "Planet_Oceanic",
		GasGiant = "Planet_GasGiant",
		Volcanic = "Planet_Volcanic",
		CryoGlacial = "Planet_CryoGlacial",
		Crystalline = "Planet_Crystalline",
		Bioluminescent = "Planet_Bioluminescent",
		CyberForge = "Planet_CyberForge",
		VoidSingularity = "Planet_BlackHole",
	}
	local mappedCustomName = customPlanetMap[safeLook.Biome or safeLook.PlanetType or "Terrestrial"]
	local customPlanet = mappedCustomName and tryCloneCustomModel(mappedCustomName, diameter, nil, 0, false) or nil

	if customPlanet then
		for _, ch in ipairs(customPlanet:GetChildren()) do
			ch.Parent = model
		end
		customPlanet:Destroy()
		local pRoot = model:FindFirstChild("CustomModelRoot") :: Part
		pRoot.Name = "PlanetCore"
		pRoot.Size = Vector3.new(diameter, diameter, diameter)
		model.PrimaryPart = pRoot
		model:PivotTo(originCF)

		local planetLight = Instance.new("PointLight")
		planetLight.Color = Color3.fromRGB(235, 240, 250)
		planetLight.Brightness = 0.75
		planetLight.Range = radius * 4.5
		planetLight.Shadows = false
		planetLight.Parent = pRoot

		if not hideBillboard then
			attachPlanetaryFlightVFX(pRoot, radius, atmoColor, ringColor)
			attachPlanetWorldHUD(pRoot, model, radius, playerName, accentGlow)
		end
		return model
	end

	-- 1. Solid Matte Ocean / Core Sphere (`PlanetCore`)
	local root = createPart({
		Name = "PlanetCore",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(diameter, diameter, diameter),
		CFrame = originCF,
		Color = waterColor,
		Material = waterMat,
		Reflectance = 0,
		Transparency = 0,
	})
	root.Parent = model
	model.PrimaryPart = root

	-- Gentle ambient light so the planet is readable in pitch-black space without making it shiny
	local planetLight = Instance.new("PointLight")
	planetLight.Color = Color3.fromRGB(235, 240, 250)
	planetLight.Brightness = 0.65
	planetLight.Range = radius * 4.5
	planetLight.Shadows = false
	planetLight.Parent = root

	if not hideBillboard then
		attachPlanetaryFlightVFX(root, radius, atmoColor, ringColor)
	end

	-- 2. Shape-Specific Sculpting
	if shapeId == "VoxelSphere" then
		for i = -3, 3 do
			local frac = i / 3.5
			local yOff = frac * radius * 0.86
			local sliceDiam = math.sqrt(math.max(0.12, 1 - frac * frac)) * diameter * 1.02
			createPart({
				Name = "VoxelLatRing_" .. i,
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(diameter * 0.15, sliceDiam, sliceDiam),
				CFrame = originCF * CFrame.new(0, yOff, 0) * CFrame.Angles(0, 0, math.rad(90)),
				Color = (math.abs(i) == 3) and cloudColor or waterColor:Lerp(landColor, (i % 2 == 0) and 0.25 or 0),
				Material = (math.abs(i) == 3) and Enum.Material.Snow or landMat,
				Parent = model,
			})
		end
	elseif shapeId == "BandedGasSphere" or safeLook.Biome == "GasGiant" then
		for b = -4, 4 do
			local frac = b / 4.4
			local yOff = frac * radius * 0.88
			local bandDiam = math.sqrt(math.max(0.14, 1 - frac * frac)) * diameter * 1.025
			local bandColor = (b % 2 == 0) and landColor or waterColor:Lerp(treeColor, 0.35)
			createPart({
				Name = "GasBand_" .. b,
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(diameter * 0.11, bandDiam, bandDiam),
				CFrame = originCF * CFrame.new(0, yOff, 0) * CFrame.Angles(0, 0, math.rad(90)),
				Color = bandColor,
				Material = Enum.Material.Sandstone,
				Parent = model,
			})
		end
		createPart({
			Name = "GreatStormEyeOuter",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(diameter * 0.30, diameter * 0.20, diameter * 0.12),
			CFrame = originCF * CFrame.new(0, -radius * 0.16, -radius * 0.96),
			Color = treeColor,
			Material = Enum.Material.Sand,
			Parent = model,
		})
	elseif shapeId == "DysonMegosphere" then
		for r = 1, 3 do
			local angleCF = CFrame.Angles(math.rad(r * 60), math.rad(r * 45), 0)
			for seg = 1, 16 do
				local a = (seg / 16) * math.pi * 2
				local segCF = originCF * angleCF * CFrame.Angles(0, a, 0) * CFrame.new(radius * 1.03, 0, 0)
				createPart({
					Name = string.format("DysonBeam_%d_%d", r, seg),
					Size = Vector3.new(radius * 0.06, radius * 0.06, radius * 0.44),
					CFrame = segCF,
					Color = rockColor,
					Material = Enum.Material.Concrete,
					Parent = model,
				})
			end
		end
	end

	-- 3. Natural Snow / Glacial Polar Ice Caps
	for _, poleSign in ipairs({ 1, -1 }) do
		createPart({
			Name = "PolarCap_" .. poleSign,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(diameter * 0.54, diameter * 0.22, diameter * 0.54),
			CFrame = originCF * CFrame.new(0, poleSign * radius * 0.88, 0),
			Color = cloudColor,
			Material = Enum.Material.Snow,
			Parent = model,
		})
	end

	-- 4. Expansive Multi-Tiered Continents, Peninsulas, Highlands & Flora (No Alien Inhabitants!)
	local featureId = safeLook.SurfaceFeature or "Forests"

	local isOceanic = (safeLook.Biome == "Oceanic") or (shapeId == "RingedArchipelago")
	local isShattered = (shapeId == "ShatteredSphere")

	for idx, pt in ipairs(FIBONACCI_POINTS) do
		local contScale = (isOceanic and 0.72 or 1.0) * covScale
		local baseDist = isShattered and (radius * 0.96) or (radius * 0.89)
		local shelfCF = radialCFrame(originPos, pt.Normal, baseDist, pt.Twist)
		local isContinent = (pt.RankRatio <= covRatio)

		if isContinent then
			-- Tier 1: Wide Coastal Beach / Continental Shelf
			createPart({
				Name = "ContinentCoast_" .. idx,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(radius * 0.68 * contScale, radius * 0.25, radius * 0.62 * contScale),
				CFrame = shelfCF,
				Color = landColor:Lerp(Color3.fromRGB(228, 205, 145), 0.35),
				Material = Enum.Material.Sand,
				Parent = model,
			})

			-- Tier 2: Expansive Mainland Continent
			local mainLandCF = radialCFrame(originPos, pt.Normal, baseDist + radius * 0.032, pt.Twist)
			createPart({
				Name = "ContinentMain_" .. idx,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(radius * 0.60 * contScale, radius * 0.26, radius * 0.54 * contScale),
				CFrame = mainLandCF,
				Color = landColor,
				Material = landMat,
				Parent = model,
			})

			-- Tier 3: Connected Peninsula Lobe A
			local lobeNormalA = (pt.Normal + mainLandCF.RightVector * 0.22 + mainLandCF.LookVector * 0.14).Unit
			local lobeCFA = radialCFrame(originPos, lobeNormalA, baseDist + radius * 0.026, pt.Twist + 0.5)
			createPart({
				Name = "ContinentLobeA_" .. idx,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(radius * 0.46 * contScale, radius * 0.24, radius * 0.40 * contScale),
				CFrame = lobeCFA,
				Color = landColor:Lerp(treeColor, 0.14),
				Material = landMat,
				Parent = model,
			})

			-- Tier 4: Connected Peninsula Lobe B + Highland Plateau
			local lobeNormalB = (pt.Normal - mainLandCF.RightVector * 0.18 - mainLandCF.LookVector * 0.16).Unit
			local lobeCFB = radialCFrame(originPos, lobeNormalB, baseDist + radius * 0.024, pt.Twist - 0.4)
			createPart({
				Name = "ContinentLobeB_" .. idx,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(radius * 0.40 * contScale, radius * 0.23, radius * 0.36 * contScale),
				CFrame = lobeCFB,
				Color = landColor:Lerp(rockColor, 0.12),
				Material = landMat,
				Parent = model,
			})

			buildContinentDetails(
				model,
				originPos,
				pt.Normal,
				pt.Twist,
				featureId,
				radius,
				landColor,
				treeColor,
				rockColor,
				rockMat,
				idx
			)
		else
			createPart({
				Name = "IslandSandbar_" .. idx,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(radius * 0.34, radius * 0.16, radius * 0.30),
				CFrame = shelfCF,
				Color = Color3.fromRGB(228, 205, 145),
				Material = Enum.Material.Sand,
				Parent = model,
			})
			createPart({
				Name = "IslandGreen_" .. idx,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(radius * 0.25, radius * 0.17, radius * 0.22),
				CFrame = radialCFrame(originPos, pt.Normal, baseDist + radius * 0.022, pt.Twist),
				Color = landColor,
				Material = landMat,
				Parent = model,
			})
		end
	end

	-- 5. Subtle Matte Cloud Puffs (NO shiny plastic/neon atmosphere shells!)
	local atmoData = PlanetConfig.Atmospheres[3]
	for _, a in ipairs(PlanetConfig.Atmospheres) do
		if a.Id == safeLook.Atmosphere then
			atmoData = a
			break
		end
	end

	if atmoData and atmoData.Id ~= "None" and atmoData.HasClouds then
		for c = 1, 10 do
			local cAngle = (c / 10) * math.pi * 2
			local cLat = ((c % 3) - 1) * 0.42
			local cNormal = Vector3.new(math.cos(cAngle), cLat, math.sin(cAngle)).Unit
			local cloudCF = radialCFrame(originPos, cNormal, radius * 1.14, cAngle)

			createPart({
				Name = "CloudCenter_" .. c,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(radius * 0.25, radius * 0.07, radius * 0.18),
				CFrame = cloudCF,
				Color = cloudColor,
				Material = Enum.Material.Snow,
				Transparency = 0.22,
				Parent = model,
			})
			createPart({
				Name = "CloudLobeA_" .. c,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(radius * 0.17, radius * 0.06, radius * 0.14),
				CFrame = cloudCF * CFrame.new(radius * 0.09, -radius * 0.01, 0),
				Color = cloudColor,
				Material = Enum.Material.Snow,
				Transparency = 0.25,
				Parent = model,
			})
		end
	end

	-- 6. Seamless Multi-Band Planetary Ring Systems (Natural Rock, Limestone, or Glacier)
	local ringStyle = safeLook.RingStyle or "None"
	if ringStyle ~= "None" then
		local ringCount = 36
		local ringRadius = radius * 1.68
		local ringMat = Enum.Material.Limestone

		if ringStyle == "IceRings" then
			ringMat = Enum.Material.Glacier
		elseif ringStyle == "AsteroidBelt" then
			ringMat = Enum.Material.Rock
		elseif ringStyle == "NeonHalo" then
			ringMat = Enum.Material.Neon
		end

		local segLength = (2 * math.pi * ringRadius) / ringCount * 1.08
		local ringTilt = CFrame.Angles(math.rad(15), 0, math.rad(9))
		for i = 1, ringCount do
			local angle = (i / ringCount) * math.pi * 2
			local segCF = originCF * ringTilt * CFrame.Angles(0, angle, 0) * CFrame.new(ringRadius, 0, 0)

			createPart({
				Name = "RingOuter_" .. i,
				Size = Vector3.new(radius * 0.20, radius * 0.032, segLength),
				CFrame = segCF,
				Color = ringColor,
				Material = ringMat,
				Parent = model,
			})

			if ringStyle == "SaturnBands" or ringStyle == "IceRings" then
				local innerSegCF = originCF * ringTilt * CFrame.Angles(0, angle, 0) * CFrame.new(ringRadius * 0.82, 0, 0)
				createPart({
					Name = "RingInnerBand_" .. i,
					Size = Vector3.new(radius * 0.15, radius * 0.028, segLength * 0.84),
					CFrame = innerSegCF,
					Color = ringColor:Lerp(rockColor, 0.35),
					Material = ringMat,
					Parent = model,
				})
			end
		end

		if ringStyle == "DualGyro" then
			local innerRadius = radius * 1.42
			local innerLen = (2 * math.pi * innerRadius) / 24 * 1.08
			local innerTilt = CFrame.Angles(math.rad(-28), 0, math.rad(-16))
			for i = 1, 24 do
				local angle = (i / 24) * math.pi * 2
				local segCF = originCF * innerTilt * CFrame.Angles(0, angle, 0) * CFrame.new(innerRadius, 0, 0)

				createPart({
					Name = "GyroRing_" .. i,
					Size = Vector3.new(radius * 0.12, radius * 0.032, innerLen),
					CFrame = segCF,
					Color = rockColor,
					Material = Enum.Material.Slate,
					Parent = model,
				})
			end
		end
	end

	-- 7. Round Orbiting Moons with Sculpted 3D Rock Craters
	local moonCount = 0
	for _, m in ipairs(PlanetConfig.MoonStyles) do
		if m.Id == safeLook.MoonStyle then
			moonCount = m.Count
			break
		end
	end

	for m = 1, moonCount do
		local angle = ((m - 1) / math.max(1, moonCount)) * math.pi * 2 + 0.5
		local dist = radius * (2.10 + (m % 3) * 0.24)
		local height = ((m % 2 == 0) and 1 or -1) * (radius * 0.20)
		local moonDiam = (safeLook.MoonStyle == "CrystalSwarm") and (radius * 0.26) or (radius * 0.34)
		local moonPos = Vector3.new(math.cos(angle) * dist, height, math.sin(angle) * dist)
		local moonCF = originCF * CFrame.new(moonPos)
		local mColor = (safeLook.MoonStyle == "CrystalSwarm") and treeColor or rockColor:Lerp(Color3.fromRGB(195, 200, 210), 0.4)

		createPart({
			Name = "Moon_" .. m,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(moonDiam, moonDiam, moonDiam),
			CFrame = moonCF,
			Color = mColor,
			Material = (safeLook.MoonStyle == "CrystalSwarm") and Enum.Material.Limestone or rockMat,
			Parent = model,
		})

		if safeLook.MoonStyle ~= "CrystalSwarm" then
			local craterDirs = {
				Vector3.new(0, 0.7, -0.7).Unit,
				Vector3.new(0.8, -0.3, 0.5).Unit,
				Vector3.new(-0.7, 0.4, 0.6).Unit,
			}
			for cIdx, cDir in ipairs(craterDirs) do
				local cCF = radialCFrame(moonPos, cDir, moonDiam * 0.47, cIdx)
				createPart({
					Name = string.format("MoonCrater_%d_%d", m, cIdx),
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(moonDiam * 0.32, moonDiam * 0.08, moonDiam * 0.32),
					CFrame = cCF,
					Color = mColor:Lerp(Color3.fromRGB(42, 46, 56), 0.40),
					Material = rockMat,
					Parent = model,
				})
			end
		end
	end

	-- 8. World-Space Diep.io Planet Name, Level & Live HP Bar
	if not hideBillboard then
		attachPlanetWorldHUD(root, model, radius, playerName, accentGlow)
	end

	return model
end

-- Floating Golden Crown Model worn by the #1 Leaderboard King Planet (Human or AI Bot)
function PlanetGenerator.BuildLeaderCrown(radius: number): Model
	local crown = Instance.new("Model")
	crown.Name = "KingLeaderCrown"

	local s = math.clamp((radius or 10) / 10, 0.85, 2.6)
	local goldColor = Color3.fromRGB(255, 212, 52)
	local band = createPart({
		Name = "CrownBand",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.1 * s, 4.4 * s, 4.4 * s),
		CFrame = CFrame.Angles(0, 0, math.rad(90)),
		Color = goldColor,
		Material = Enum.Material.Neon,
		Parent = crown,
	})
	crown.PrimaryPart = band

	for i = 1, 5 do
		local ang = ((i - 1) / 5) * math.pi * 2
		local sp = Vector3.new(math.cos(ang) * 1.8 * s, 1.15 * s, math.sin(ang) * 1.8 * s)
		createPart({
			Name = "CrownSpike_" .. i,
			Shape = Enum.PartType.Block,
			Size = Vector3.new(0.75 * s, 1.55 * s, 0.75 * s),
			CFrame = CFrame.new(sp) * CFrame.Angles(0, -ang, math.rad(-12)),
			Color = goldColor,
			Material = Enum.Material.Neon,
			Parent = crown,
		})
		createPart({
			Name = "CrownGem_" .. i,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.55 * s, 0.55 * s, 0.55 * s),
			CFrame = CFrame.new(sp + Vector3.new(0, 0.85 * s, 0)),
			Color = Color3.fromRGB(255, 75, 130),
			Material = Enum.Material.Neon,
			Parent = crown,
		})
	end

	local light = Instance.new("PointLight")
	light.Color = goldColor
	light.Brightness = 1.4
	light.Range = 24 * s
	light.Shadows = false
	light.Parent = band

	return crown
end

return PlanetGenerator
