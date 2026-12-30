--!strict
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local PlanetConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlanetConfig"))
local AssetManifest = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AssetManifest"))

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

local DRONE_VISUAL_PALETTES: { [string]: { Hull: Color3, Trim: Color3, Glow: Color3, TexKey: string } } = {
	Rapid = { Hull = Color3.fromRGB(38, 156, 232), Trim = Color3.fromRGB(24, 34, 54), Glow = Color3.fromRGB(88, 240, 255), TexKey = "DroneRapid" },
	Heavy = { Hull = Color3.fromRGB(205, 52, 46), Trim = Color3.fromRGB(38, 30, 36), Glow = Color3.fromRGB(255, 195, 58), TexKey = "DroneHeavy" },
	Sniper = { Hull = Color3.fromRGB(118, 64, 210), Trim = Color3.fromRGB(28, 24, 50), Glow = Color3.fromRGB(218, 138, 255), TexKey = "DroneSniper" },
	Spread = { Hull = Color3.fromRGB(228, 148, 34), Trim = Color3.fromRGB(46, 34, 24), Glow = Color3.fromRGB(255, 232, 92), TexKey = "DroneSpread" },
	Trapper = { Hull = Color3.fromRGB(36, 168, 102), Trim = Color3.fromRGB(24, 42, 34), Glow = Color3.fromRGB(110, 255, 175), TexKey = "DroneTrapper" },
	Basic = { Hull = Color3.fromRGB(48, 132, 212), Trim = Color3.fromRGB(28, 38, 56), Glow = Color3.fromRGB(95, 235, 255), TexKey = "DroneBasic" },
}

local function getCustomDronePalette(modelName: string)
	if modelName == "RapidPulse" or modelName == "TwinDrone" or modelName == "TripletDrone" or modelName == "StreamlinerDrone" or modelName == "MinigunVortex" or modelName == "TwinLaser" then
		return DRONE_VISUAL_PALETTES.Rapid
	elseif modelName == "HeavyCannon" or modelName == "DestroyerDrone" or modelName == "AnnihilatorDrone" or modelName == "HybridDrone" or modelName == "AnnihilatorCore" then
		return DRONE_VISUAL_PALETTES.Heavy
	elseif modelName == "LongRangeScout" or modelName == "SniperDrone" or modelName == "RangerDrone" or modelName == "StalkerDrone" or modelName == "OrbitalSniper" then
		return DRONE_VISUAL_PALETTES.Sniper
	elseif modelName == "SpreadShot" or modelName == "FlankDrone" or modelName == "PentaShotDrone" or modelName == "OctoDrone" then
		return DRONE_VISUAL_PALETTES.Spread
	elseif modelName == "StickyBomber" or modelName == "TrapperDrone" or modelName == "MegaC4Drone" or modelName == "ClusterSapperDrone" or modelName == "ClusterSapper" then
		return DRONE_VISUAL_PALETTES.Trapper
	end
	return DRONE_VISUAL_PALETTES.Basic
end

local function applySurfaceTextureUrl(part: BasePart, texUrl: string?, tileStuds: number?)
	if type(texUrl) ~= "string" or #texUrl <= 13 then
		return
	end
	local studs = tileStuds or 6
	for _, face in ipairs({
		Enum.NormalId.Front,
		Enum.NormalId.Back,
		Enum.NormalId.Left,
		Enum.NormalId.Right,
		Enum.NormalId.Top,
		Enum.NormalId.Bottom,
	}) do
		local tex = Instance.new("Texture")
		tex.Texture = texUrl
		tex.Face = face
		tex.StudsPerTileU = studs
		tex.StudsPerTileV = studs
		tex.Transparency = 0.14
		tex.Parent = part
	end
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
	local fallbackMat: Enum.Material? = nil
	local fallbackColor: Color3? = nil
	local fallbackTexUrl: string? = nil
	local texturesTable = (AssetManifest :: any).Textures or {}
	local isDroneAsset = string.find(modelName, "Drone", 1, true) ~= nil
		or modelName == "RapidPulse"
		or modelName == "HeavyCannon"
		or modelName == "LongRangeScout"
		or modelName == "SpreadShot"
		or modelName == "StickyBomber"

	if modelName == "Shape_Meteorite" or modelName == "Asteroid_Standard" then
		fallbackMat = Enum.Material.Rock
		fallbackColor = Color3.fromRGB(168, 132, 78)
		fallbackTexUrl = texturesTable.AsteroidRock
	elseif modelName == "Shape_CrystalComet" or modelName == "Asteroid_Crystal" then
		fallbackMat = Enum.Material.Glacier
		fallbackColor = Color3.fromRGB(235, 112, 132)
		fallbackTexUrl = texturesTable.CrystalGeode
	elseif modelName == "Shape_NebulaGeode" then
		fallbackMat = Enum.Material.Granite
		fallbackColor = Color3.fromRGB(98, 92, 205)
		fallbackTexUrl = texturesTable.CrystalGeode
	elseif modelName == "Shape_RogueCore" then
		fallbackMat = Enum.Material.CrackedLava
		fallbackColor = Color3.fromRGB(128, 42, 118)
		fallbackTexUrl = texturesTable.RogueLava
	elseif isDroneAsset then
		local dPal = getCustomDronePalette(modelName)
		fallbackMat = Enum.Material.DiamondPlate
		fallbackColor = dPal.Hull
		fallbackTexUrl = texturesTable[dPal.TexKey]
	elseif modelName == "Hub_DroneHangar" or modelName == "Hub_WarpGate" or modelName == "SpaceStation" then
		fallbackMat = Enum.Material.Metal
		fallbackColor = Color3.fromRGB(92, 128, 168)
		fallbackTexUrl = texturesTable.HubMetalGrid
	end

	local dronePal = isDroneAsset and getCustomDronePalette(modelName) or nil
	local partIdx = 0
	for _, desc in ipairs(clonedModel:GetDescendants()) do
		if desc:IsA("BasePart") then
			partIdx += 1
			desc.Anchored = true
			desc.CanCollide = false
			desc.Massless = true
			desc.CastShadow = false
			local hasTex = (desc:IsA("MeshPart") and desc.TextureID ~= "")
				or (desc:FindFirstChildOfClass("SurfaceAppearance") ~= nil)
				or (desc:FindFirstChildOfClass("Texture") ~= nil)
			if hasTex then
				if isGolden then
					desc.Color = Color3.fromRGB(255, 224, 110)
				elseif tintColor and (tintAlpha or 0) > 0.001 then
					desc.Color = Color3.fromRGB(255, 255, 255):Lerp(tintColor, tintAlpha :: number)
				else
					desc.Color = Color3.fromRGB(255, 255, 255)
				end
			else
				if fallbackMat and desc.Material ~= Enum.Material.Neon then
					desc.Material = fallbackMat
				end
				applySurfaceTextureUrl(desc, fallbackTexUrl, isDroneAsset and 4 or 10)
				if isGolden then
					desc.Color = (partIdx % 3 == 0) and Color3.fromRGB(255, 238, 130) or Color3.fromRGB(255, 202, 46)
				elseif dronePal then
					local paintCol = tintColor or dronePal.Hull
					if partIdx % 3 == 2 then
						desc.Color = dronePal.Trim
						desc.Material = Enum.Material.Metal
					elseif partIdx % 4 == 0 then
						desc.Color = dronePal.Glow
						desc.Material = Enum.Material.Neon
					else
						desc.Color = paintCol
					end
				elseif tintColor then
					local blend = (tintAlpha and tintAlpha > 0) and (tintAlpha :: number) or 0.85
					desc.Color = desc.Color:Lerp(tintColor, blend)
				elseif fallbackColor then
					desc.Color = fallbackColor
				end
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
	FaceId: string?,
	SkinColor: Color3?,
	PantsColor: Color3?,
	HatType: string?,
	PropType: string?,
	HasCape: boolean?,
	UserId: number?,
	FaceAssetId: number?,
	ShirtId: number?,
	PantsId: number?,
	HatAccessory: string?,
	HairAccessory: string?,
	FaceAccessory: string?,
	BackAccessory: string?,
	NeckAccessory: string?,
	ShouldersAccessory: string?,
}

local function attachNPCSignAndPrompt(m: Model, def: HubNPCDef, promptParent: BasePart, signAdornee: BasePart, signOffsetY: number)
	local accentColor = def.VisorColor

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HubNPCPrompt"
	prompt.ActionText = def.PromptActionText
	prompt.ObjectText = def.Name
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("HubAction", def.ActionKey)
	prompt.Parent = promptParent

	local bb = Instance.new("BillboardGui")
	bb.Name = "NPCSignGui"
	bb.Size = UDim2.new(0, 224, 0, 58)
	bb.StudsOffset = Vector3.new(0, signOffsetY, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 160
	bb.LightInfluence = 0
	bb.Adornee = signAdornee
	bb.Parent = signAdornee

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(10, 14, 26)
	card.BackgroundTransparency = 0.14
	card.Parent = bb
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 9)
	cr.Parent = card
	local st = Instance.new("UIStroke")
	st.Color = accentColor
	st.Thickness = 2.0
	st.Parent = card

	local roleLbl = Instance.new("TextLabel")
	roleLbl.Size = UDim2.new(1, -12, 0, 22)
	roleLbl.Position = UDim2.new(0, 6, 0, 5)
	roleLbl.BackgroundTransparency = 1
	roleLbl.Text = string.upper(def.RoleTag)
	roleLbl.TextColor3 = accentColor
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
end

function PlanetGenerator.BuildHubNPCRig(def: HubNPCDef): Model
	local s = def.Scale or 1.15
	local basePos = def.Position
	local lookAt = def.FacingPos or Vector3.new(basePos.X, basePos.Y, basePos.Z + 12)
	local yawCF = CFrame.lookAt(basePos, Vector3.new(lookAt.X, basePos.Y, lookAt.Z))
	local skinCol = def.SkinColor or Color3.fromRGB(246, 208, 174)
	local pantsColor = def.PantsColor or Color3.fromRGB(36, 44, 66)

	local model: Model? = nil

	-- 1) If creator/friend UserId is supplied, load their real Roblox Avatar!
	if def.UserId and def.UserId > 0 then
		local okU, resU = pcall(function()
			return Players:CreateHumanoidModelFromUserId(def.UserId :: number)
		end)
		if okU and resU and resU:IsA("Model") then
			model = resU
		end
	end

	-- 2) Otherwise build a stylized R15 Avatar with real Shirt, Pants, Hair, Hats & Classic Face
	if not model then
		local desc = Instance.new("HumanoidDescription")
		desc.HeadColor = skinCol
		desc.LeftArmColor = skinCol
		desc.RightArmColor = skinCol
		desc.TorsoColor = def.ArmorColor
		desc.LeftLegColor = pantsColor
		desc.RightLegColor = pantsColor
		desc.Face = def.FaceAssetId or AssetManifest.NPCFaceIds.Smile
		if def.ShirtId and def.ShirtId > 0 then
			desc.Shirt = def.ShirtId
		end
		if def.PantsId and def.PantsId > 0 then
			desc.Pants = def.PantsId
		end
		if type(def.HatAccessory) == "string" and #def.HatAccessory > 0 then
			desc.HatAccessory = def.HatAccessory
		end
		if type(def.HairAccessory) == "string" and #def.HairAccessory > 0 then
			desc.HairAccessory = def.HairAccessory
		end
		if type(def.FaceAccessory) == "string" and #def.FaceAccessory > 0 then
			desc.FaceAccessory = def.FaceAccessory
		end
		if type(def.BackAccessory) == "string" and #def.BackAccessory > 0 then
			desc.BackAccessory = def.BackAccessory
		end
		if type(def.NeckAccessory) == "string" and #def.NeckAccessory > 0 then
			desc.NeckAccessory = def.NeckAccessory
		end
		if type(def.ShouldersAccessory) == "string" and #def.ShouldersAccessory > 0 then
			desc.ShouldersAccessory = def.ShouldersAccessory
		end
		desc.HeightScale = s
		desc.WidthScale = s
		desc.DepthScale = s
		desc.HeadScale = 1.04
		desc.IdleAnimation = 507766666

		local okD, resD = pcall(function()
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
		if okD and resD and resD:IsA("Model") then
			model = resD
		else
			-- Resilient R15 fallback: spawn base body first, then apply clothing & each accessory independently
			local bareDesc = Instance.new("HumanoidDescription")
			bareDesc.HeadColor = skinCol
			bareDesc.LeftArmColor = skinCol
			bareDesc.RightArmColor = skinCol
			bareDesc.TorsoColor = def.ArmorColor
			bareDesc.LeftLegColor = pantsColor
			bareDesc.RightLegColor = pantsColor
			bareDesc.Face = def.FaceAssetId or AssetManifest.NPCFaceIds.Smile
			bareDesc.HeightScale = s
			bareDesc.WidthScale = s
			bareDesc.DepthScale = s
			local okB, resB = pcall(function()
				return Players:CreateHumanoidModelFromDescription(bareDesc, Enum.HumanoidRigType.R15)
			end)
			if okB and resB and resB:IsA("Model") then
				model = resB
				local fbHum = resB:FindFirstChildOfClass("Humanoid")
				if fbHum then
					pcall(function()
						local dCur = fbHum:GetAppliedDescription()
						if def.ShirtId and def.ShirtId > 0 then
							dCur.Shirt = def.ShirtId
						end
						if def.PantsId and def.PantsId > 0 then
							dCur.Pants = def.PantsId
						end
						fbHum:ApplyDescription(dCur)
					end)
					for _, pair in ipairs({
						{ Key = "HatAccessory", Val = def.HatAccessory },
						{ Key = "HairAccessory", Val = def.HairAccessory },
						{ Key = "FaceAccessory", Val = def.FaceAccessory },
						{ Key = "BackAccessory", Val = def.BackAccessory },
						{ Key = "NeckAccessory", Val = def.NeckAccessory },
						{ Key = "ShouldersAccessory", Val = def.ShouldersAccessory },
					}) do
						if type(pair.Val) == "string" and #pair.Val > 0 then
							pcall(function()
								local dCur = fbHum:GetAppliedDescription()
								;(dCur :: any)[pair.Key] = pair.Val
								fbHum:ApplyDescription(dCur)
							end)
						end
					end
				end
			end
		end
	end

	-- 3) Configure genuine R15 Rig + Idle & Wave Animations
	if model then
		model.Name = "HubNPC_" .. def.Id
		model:SetAttribute("IsHubNPC", true)
		model:SetAttribute("IsRealR15NPC", true)
		model:SetAttribute("NPCActionKey", def.ActionKey)
		pcall(function()
			model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		end)

		for _, child in ipairs(model:GetChildren()) do
			if child:IsA("LocalScript") or child:IsA("Script") then
				child:Destroy()
			end
		end

		local hum = model:FindFirstChildOfClass("Humanoid")
		local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local head = model:FindFirstChild("Head") :: BasePart?

		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") then
				if desc == hrp then
					desc.Anchored = true
					desc.CanCollide = true
					desc.Transparency = 1
				else
					desc.Anchored = false
					desc.CanCollide = false
					desc.Massless = true
				end
			end
		end

		if hum and hrp then
			model.PrimaryPart = hrp
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			hum.AutoRotate = false
			hum.WalkSpeed = 0
			hum.JumpPower = 0
			pcall(function()
				hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
				hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
				hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
				hum:SetStateEnabled(Enum.HumanoidStateType.Physics, false)
			end)

			local standY = (hum.HipHeight > 0 and hum.HipHeight or 2.0) + (hrp.Size.Y * 0.5)
			model:PivotTo(yawCF * CFrame.new(0, standY, 0))

			local animator = hum:FindFirstChildOfClass("Animator")
			if not animator then
				animator = Instance.new("Animator")
				animator.Parent = hum
			end

			local idleAnim = Instance.new("Animation")
			idleAnim.Name = "IdleAnimation"
			idleAnim.AnimationId = AssetManifest.Animations.R15Idle
			idleAnim.Parent = hum

			local waveAnim = Instance.new("Animation")
			waveAnim.Name = "WaveAnimation"
			waveAnim.AnimationId = AssetManifest.Animations.R15Wave
			waveAnim.Parent = hum

			pcall(function()
				local track = (animator :: Animator):LoadAnimation(idleAnim)
				track.Looped = true
				track.Priority = Enum.AnimationPriority.Idle
				track:Play()
			end)

			attachNPCSignAndPrompt(model, def, hrp, head or hrp, 2.8)
			return model
		end
	end

	-- Emergency minimal fallback ONLY if Players:CreateHumanoidModelFromDescription fails completely
	local fb = Instance.new("Model")
	fb.Name = "HubNPC_" .. def.Id
	fb:SetAttribute("IsHubNPC", true)
	fb:SetAttribute("NPCActionKey", def.ActionKey)
	local root = createPart({
		Name = "HumanoidRootPart",
		Size = Vector3.new(2 * s, 2 * s, 1 * s),
		CFrame = yawCF * CFrame.new(0, 3.0 * s, 0),
		Transparency = 1,
		Parent = fb,
	})
	fb.PrimaryPart = root
	local torso = createPart({
		Name = "Torso",
		Size = Vector3.new(2 * s, 2 * s, 1 * s),
		CFrame = root.CFrame,
		CanCollide = true,
		Color = def.ArmorColor,
		Material = Enum.Material.SmoothPlastic,
		Parent = fb,
	})
	local headFb = createPart({
		Name = "Head",
		Size = Vector3.new(2 * s, 1 * s, 1 * s),
		CFrame = torso.CFrame * CFrame.new(0, 1.66 * s, 0),
		Color = skinCol,
		Material = Enum.Material.SmoothPlastic,
		Parent = fb,
	})
	local hMesh = Instance.new("SpecialMesh")
	hMesh.MeshType = Enum.MeshType.Head
	hMesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	hMesh.Parent = headFb
	local fDecal = Instance.new("Decal")
	fDecal.Face = Enum.NormalId.Front
	fDecal.Texture = def.FaceId or AssetManifest.NPCFaces.Smile
	fDecal.Parent = headFb
	attachNPCSignAndPrompt(fb, def, root, headFb, 3.6)
	return fb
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
	local tintCol = isRadiantGreen and Color3.fromRGB(58, 255, 118) or nodeColor
	local tintAmt = isRadiantGreen and 0.78 or 0.72
	-- Use our procedural dark-slate + glowing yellow-gold crystal meteorites (Grow a Planet look)
	local customAsteroid = (collectibleType ~= "Meteorite") and tryCloneCustomModel(shapeModelName, customShapeSize, tintCol, tintAmt, false) or nil
	if (not customAsteroid) and collectibleType ~= "Meteorite" and customSpec and customSpec.FallbackName then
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
		-- Grow a Planet-style Dark Slate Faceted Meteorite with Glowing Golden-Yellow Crystal Veins!
		local isCubeMeteorite = (collectibleType == "Meteorite")
		local rockBodyCol = isCubeMeteorite and Color3.fromRGB(36, 40, 52) or Color3.fromRGB(48, 52, 66):Lerp(nodeColor, 0.22)
		local crystalCol = isCubeMeteorite and Color3.fromRGB(255, 224, 58) or nodeColor
		core = createPart({
			Name = "CollectibleRoot",
			Shape = Enum.PartType.Ball,
			Size = isCubeMeteorite and Vector3.new(13.2 * s, 11.4 * s, 12.6 * s) or Vector3.new(17.5 * s, 14.0 * s, 16.0 * s),
			CFrame = originCF * CFrame.Angles(math.rad(12), math.rad(24), math.rad(16)),
			Color = rockBodyCol,
			Material = Enum.Material.Basalt,
			Parent = model,
		})
		model.PrimaryPart = core

		local mLight = Instance.new("PointLight")
		mLight.Color = crystalCol
		mLight.Brightness = isCubeMeteorite and 1.15 or 0.75
		mLight.Range = 28 * s
		mLight.Shadows = false
		mLight.Parent = core

		-- Jagged angular rock facets around core
		for f = 1, 5 do
			local fa = (f / 5) * math.pi * 2
			createWedge({
				Name = "RockFacet_" .. f,
				Size = Vector3.new(6.8 * s, 8.2 * s, 6.8 * s),
				CFrame = originCF * CFrame.Angles(math.rad(28 * ((f % 2 == 0) and 1 or -1)), fa, math.rad(f * 32)) * CFrame.new(0, 2.2 * s, 2.4 * s),
				Color = rockBodyCol:Lerp(Color3.fromRGB(64, 70, 88), (f % 2 == 0) and 0.35 or 0.12),
				Material = Enum.Material.Slate,
				Parent = model,
			})
		end

		-- Luminous protruding yellow-gold crystal shards / veins
		local veinCount = isCubeMeteorite and 6 or 7
		for v = 1, veinCount do
			local a = (v / veinCount) * math.pi * 2 + 0.3
			local lat = ((v % 3) - 1) * 0.55
			local dir = Vector3.new(math.cos(a), lat, math.sin(a)).Unit
			local vCF = radialCFrame(pos, dir, (isCubeMeteorite and 5.4 or 7.2) * s, v * 0.9)
			createWedge({
				Name = "CrystalVein_" .. v,
				Size = Vector3.new(2.6 * s, 5.8 * s, 2.4 * s),
				CFrame = vCF,
				Color = crystalCol,
				Material = Enum.Material.Neon,
				Parent = model,
			})
		end

		-- Embedded glowing crystal core flecks
		for c = 1, 4 do
			local ca = (c / 4) * math.pi * 2 + 0.75
			local dir = Vector3.new(math.cos(ca), (c % 2 == 0) and 0.38 or -0.35, math.sin(ca)).Unit
			createPart({
				Name = "CrystalCore_" .. c,
				Shape = Enum.PartType.Block,
				Size = Vector3.new(3.2 * s, 2.8 * s, 3.2 * s),
				CFrame = radialCFrame(pos, dir, (isCubeMeteorite and 5.6 or 7.4) * s, c) * CFrame.Angles(math.rad(35), math.rad(45), 0),
				Color = crystalCol:Lerp(Color3.fromRGB(255, 250, 195), 0.3),
				Material = Enum.Material.Neon,
				Parent = model,
			})
		end
	end

	-- Sleek High-Tech Sci-Fi Telemetry Callout with Element Name, XP Reward & Live HP Bar
	local bb = Instance.new("BillboardGui")
	bb.Name = "CollectibleIconGui"
	bb.Size = UDim2.new(0, 156, 0, 38)
	bb.StudsOffset = Vector3.new(0, 15.5 * s, 0)
	bb.MaxDistance = (matNode.BaseXP and matNode.BaseXP >= 150) and 210 or 155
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
		local rareTier = tostring(model:GetAttribute("RareTier") or "")
		local tierDef = (rareTier ~= "" and PlanetConfig.RareShapeTiers and PlanetConfig.RareShapeTiers[rareTier]) or nil
		local isGreenAttr = (model:GetAttribute("IsRadiantGreen") == true) or (tierDef ~= nil)
		if tierDef then
			local iconSym = (rareTier == "Prismatic" and "🔮") or (rareTier == "Golden" and "🌟") or "💚"
			titleLbl.Text = string.format("%s %dx %s • +%s XP", iconSym, tierDef.XPMult or 4, matNode.ShortTag or "SHAPE", PlanetConfig.FormatNumber(xpVal))
			titleLbl.TextColor3 = tierDef.Color
			stroke.Color = tierDef.Color
			leftAccent.BackgroundColor3 = tierDef.Color
		elseif isGreenAttr then
			titleLbl.Text = string.format("💚 4x %s • +%s XP", matNode.ShortTag or "SHAPE", PlanetConfig.FormatNumber(xpVal))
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
	model:GetAttributeChangedSignal("RareTier"):Connect(refreshHeaderAndHP)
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

local function attachCustomDroneAccents(model: Model, pal: { Hull: Color3, Trim: Color3, Glow: Color3, TexKey: string }, isGolden: boolean?, scale: number)
	local hasPrebakedTex = false
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("MeshPart") and desc.TextureID ~= "" then
			hasPrebakedTex = true
			break
		end
	end
	if hasPrebakedTex then
		return
	end
	local boxCF, boxSize = model:GetBoundingBox()
	local glowCol = isGolden and Color3.fromRGB(255, 240, 120) or pal.Glow
	local trimCol = isGolden and Color3.fromRGB(115, 88, 28) or pal.Trim

	-- Glowing cockpit dome on untextured single-mesh FBX drones
	createPart({
		Name = "SciFiCanopy",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(math.max(0.6, boxSize.X * 0.28), math.max(0.45, boxSize.Y * 0.36), math.max(0.8, boxSize.Z * 0.32)),
		CFrame = boxCF * CFrame.new(0, boxSize.Y * 0.34, -boxSize.Z * 0.12),
		Color = glowCol:Lerp(Color3.fromRGB(22, 34, 52), 0.25),
		Material = Enum.Material.Glass,
		Transparency = 0.15,
		Parent = model,
	})
	-- Twin glowing engine thrusters & wingtip plasma rails
	for _, sideSign in ipairs({ -1, 1 }) do
		createPart({
			Name = "SciFiThruster_" .. tostring(sideSign),
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.42 * scale, math.max(0.48, boxSize.Y * 0.42), math.max(0.48, boxSize.Y * 0.42)),
			CFrame = boxCF * CFrame.new(sideSign * boxSize.X * 0.17, -boxSize.Y * 0.05, boxSize.Z * 0.44) * CFrame.Angles(0, math.rad(90), 0),
			Color = glowCol,
			Material = Enum.Material.Neon,
			Parent = model,
		})
		createPart({
			Name = "SciFiWingRail_" .. tostring(sideSign),
			Size = Vector3.new(0.24 * scale, 0.22 * scale, math.max(0.8, boxSize.Z * 0.36)),
			CFrame = boxCF * CFrame.new(sideSign * boxSize.X * 0.46, 0, boxSize.Z * 0.04),
			Color = glowCol,
			Material = Enum.Material.Neon,
			Parent = model,
		})
	end
	createPart({
		Name = "SciFiSpinePlate",
		Size = Vector3.new(math.max(0.5, boxSize.X * 0.22), 0.22 * scale, math.max(1.0, boxSize.Z * 0.48)),
		CFrame = boxCF * CFrame.new(0, boxSize.Y * 0.32, boxSize.Z * 0.18),
		Color = trimCol,
		Material = Enum.Material.Metal,
		Parent = model,
	})
end

function PlanetGenerator.BuildCompanionDroneModel(companionId: string, isGolden: boolean?, level: number?): Model
	local resolvedId = LEGACY_VOXEL_CLASS_MAP[companionId] or companionId
	local cDef = PlanetConfig.Companions[resolvedId] or PlanetConfig.Companions.BasicDrone
	local tier = cDef.Tier or 0
	local tierScale = 1.0 + tier * 0.14
	local lvScale = 1.0 + math.clamp((tonumber(level) or 1) - 1, 0, 24) * 0.015
	local totalScale = tierScale * lvScale
	local dPal = getCustomDronePalette(resolvedId)

	-- Check Studio-imported / Blender progressive 3D FBX model in ReplicatedStorage.CustomModels first!
	local customDrone = tryCloneCustomModel(resolvedId, 4.9 * totalScale, dPal.Hull, 0.90, isGolden)
	if customDrone then
		customDrone.Name = "CustomDrone_" .. resolvedId
		attachCustomDroneAccents(customDrone, dPal, isGolden, totalScale)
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
		local customParent = tryCloneCustomModel(ancestorId, 4.9 * totalScale, dPal.Hull, 0.90, isGolden)
		if customParent then
			customParent.Name = "CustomUpgradedDrone_" .. resolvedId
			attachCustomDroneAccents(customParent, dPal, isGolden, totalScale)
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
	m.Name = "CraftDrone_" .. resolvedId
	local u = 0.54 * totalScale

	local priCol = isGolden and Color3.fromRGB(255, 210, 55) or (cDef.Color or Color3.fromRGB(85, 195, 255))
	local glowCol = isGolden and Color3.fromRGB(255, 240, 120) or (cDef.BeamColor or priCol)
	local darkCol = isGolden and Color3.fromRGB(68, 55, 32) or Color3.fromRGB(32, 38, 52)
	local hullCol = darkCol:Lerp(Color3.fromRGB(220, 232, 248), 0.16)
	local accentCol = priCol:Lerp(Color3.fromRGB(245, 250, 255), 0.25)

	local function addPart(size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, shape: Enum.PartType?, name: string, trans: number?): Part
		return createPart({
			Name = name,
			Shape = shape or Enum.PartType.Block,
			Size = size * u,
			CFrame = cf,
			Color = col,
			Material = mat,
			Transparency = trans or 0,
			Parent = m,
		})
	end

	local function addWingPair(rootX: number, yPos: number, zCenter: number, thick: number, span: number, chord: number, col: Color3, mat: Enum.Material, prefix: string)
		-- Right Wing (+X): flat base faces -X (hull)
		createWedge({
			Name = prefix .. "_R",
			Size = Vector3.new(thick, span, chord) * u,
			CFrame = CFrame.new((rootX + span * 0.5) * u, yPos * u, zCenter * u) * CFrame.Angles(0, 0, -math.rad(90)),
			Color = col,
			Material = mat,
			Parent = m,
		})
		-- Left Wing (-X): flat base faces +X (hull)
		createWedge({
			Name = prefix .. "_L",
			Size = Vector3.new(thick, span, chord) * u,
			CFrame = CFrame.new(-(rootX + span * 0.5) * u, yPos * u, zCenter * u) * CFrame.Angles(0, 0, math.rad(90)),
			Color = col,
			Material = mat,
			Parent = m,
		})
	end

	local function addCylBarrel(x: number, y: number, z: number, len: number, diam: number, col: Color3, tipCol: Color3, name: string)
		addPart(Vector3.new(len, diam, diam), CFrame.new(x * u, y * u, z * u) * CFrame.Angles(0, math.rad(90), 0), col, Enum.Material.Concrete, Enum.PartType.Cylinder, name)
		addPart(Vector3.new(0.48, diam * 1.12, diam * 1.12), CFrame.new(x * u, y * u, (z - len * 0.5 - 0.12) * u) * CFrame.Angles(0, math.rad(90), 0), tipCol, Enum.Material.Neon, Enum.PartType.Cylinder, name .. "_Muzzle")
	end

	-- 1. Sleek Main Fuselage Core (PrimaryPart) + Tapered Wedge Nose + Canopy + Twin Engines
	local hullW = (resolvedId == "HeavyCannon" or resolvedId == "DestroyerDrone" or resolvedId == "AnnihilatorDrone" or resolvedId == "HybridDrone" or resolvedId == "StickyBomber" or resolvedId == "TrapperDrone" or resolvedId == "MegaC4Drone" or resolvedId == "ClusterSapperDrone") and 3.4 or 2.5
	local body = addPart(Vector3.new(hullW, 1.5, 4.6), CFrame.new(Vector3.zero), hullCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, "DroneCore")
	m.PrimaryPart = body

	-- Sleek Forward Nose Wedge & Lower Chin Fairing
	createWedge({
		Name = "NoseSlope",
		Size = Vector3.new(hullW * 0.86, 1.35, 2.8) * u,
		CFrame = CFrame.new(0, 0.08 * u, -3.65 * u),
		Color = priCol,
		Material = Enum.Material.SmoothPlastic,
		Parent = m,
	})
	-- Dorsal Glass Cockpit Canopy
	addPart(Vector3.new(hullW * 0.62, 0.95, 2.3), CFrame.new(0, 0.85 * u, -0.45 * u), glowCol:Lerp(Color3.fromRGB(22, 32, 48), 0.35), Enum.Material.Glass, Enum.PartType.Ball, "CanopyGlass", 0.15)
	-- Spine Accent Stripe & Twin Rear Jet Thrusters
	addPart(Vector3.new(hullW * 0.42, 0.36, 2.6), CFrame.new(0, 0.88 * u, 1.45 * u), accentCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, "DorsalSpine")
	for _, sx in ipairs({ -hullW * 0.32, hullW * 0.32 }) do
		addPart(Vector3.new(1.15, 1.05, 1.05), CFrame.new(sx * u, -0.05 * u, 2.55 * u) * CFrame.Angles(0, math.rad(90), 0), darkCol, Enum.Material.Concrete, Enum.PartType.Cylinder, "EngineBell")
		addPart(Vector3.new(0.45, 0.82, 0.82), CFrame.new(sx * u, -0.05 * u, 3.05 * u) * CFrame.Angles(0, math.rad(90), 0), glowCol, Enum.Material.Neon, Enum.PartType.Cylinder, "EngineGlow")
	end

	local muzzleZ = -5.2 * u

	if resolvedId == "RapidPulse" or resolvedId == "TwinDrone" or resolvedId == "TripletDrone" or resolvedId == "StreamlinerDrone" or resolvedId == "MinigunVortex" or resolvedId == "TwinLaser" then
		local isStream = (resolvedId == "StreamlinerDrone" or resolvedId == "MinigunVortex")
		local isTriplet = (resolvedId == "TripletDrone")
		local isTwin = (resolvedId == "TwinDrone" or resolvedId == "TwinLaser")
		addWingPair(hullW * 0.48, -0.1, 0.6, 0.34, 3.2, 3.6, priCol, Enum.Material.SmoothPlastic, "SweptWing")
		addWingPair(hullW * 0.48, 0.18, 1.4, 0.28, 1.4, 1.6, glowCol, Enum.Material.Neon, "WingAccent")

		if isStream then
			for sIdx = 1, 5 do
				local z = -2.8 - sIdx * 1.1
				local d = 1.35 - sIdx * 0.15
				addPart(Vector3.new(1.0, d, d), CFrame.new(0, -0.12 * u, z * u) * CFrame.Angles(0, math.rad(90), 0), (sIdx % 2 == 0) and priCol or darkCol, Enum.Material.Concrete, Enum.PartType.Cylinder, "StreamRing_" .. sIdx)
			end
			addPart(Vector3.new(0.6, 0.72, 0.72), CFrame.new(0, -0.12 * u, -8.8 * u) * CFrame.Angles(0, math.rad(90), 0), glowCol, Enum.Material.Neon, Enum.PartType.Cylinder, "StreamTip")
			muzzleZ = -9.0 * u
		elseif isTriplet then
			addCylBarrel(0, 0.12, -5.0, 3.8, 0.75, darkCol, glowCol, "TripletCenter")
			addCylBarrel(1.45, -0.22, -4.3, 3.2, 0.65, darkCol, glowCol, "TripletR")
			addCylBarrel(-1.45, -0.22, -4.3, 3.2, 0.65, darkCol, glowCol, "TripletL")
			muzzleZ = -7.0 * u
		elseif isTwin then
			addCylBarrel(1.25, -0.15, -4.5, 3.5, 0.76, darkCol, glowCol, "TwinR")
			addCylBarrel(-1.25, -0.15, -4.5, 3.5, 0.76, darkCol, glowCol, "TwinL")
			muzzleZ = -6.4 * u
		else
			addCylBarrel(0.9, -0.18, -4.1, 2.9, 0.58, darkCol, glowCol, "RapidR")
			addCylBarrel(-0.9, -0.18, -4.1, 2.9, 0.58, darkCol, glowCol, "RapidL")
			muzzleZ = -5.7 * u
		end

	elseif resolvedId == "HeavyCannon" or resolvedId == "DestroyerDrone" or resolvedId == "AnnihilatorDrone" or resolvedId == "HybridDrone" or resolvedId == "AnnihilatorCore" or resolvedId == "RailJuggernaut" then
		local isAnnihilator = (resolvedId == "AnnihilatorDrone" or resolvedId == "AnnihilatorCore")
		local isHybrid = (resolvedId == "HybridDrone")
		addWingPair(hullW * 0.48, -0.1, 0.7, 0.55, 3.0, 4.0, priCol, Enum.Material.SmoothPlastic, "ArmoredWing")
		addWingPair(hullW * 0.48 + 2.8, 0.1, 1.5, 0.45, 0.9, 2.4, glowCol, Enum.Material.Neon, "ShieldCell")

		local bore = isAnnihilator and 2.55 or (isHybrid and 2.15 or 1.85)
		local len = isAnnihilator and 4.8 or 3.9
		addCylBarrel(0, -0.18, -2.8 - len * 0.5, len, bore, darkCol, glowCol, "SiegeCannon")
		addPart(Vector3.new(0.85, bore * 1.18, bore * 1.18), CFrame.new(0, -0.18 * u, (-2.8 - len * 0.45) * u) * CFrame.Angles(0, math.rad(90), 0), priCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, "CannonCollar")
		if isHybrid then
			addPart(Vector3.new(2.2, 0.9, 1.8), CFrame.new(0, 1.2 * u, 1.4 * u), priCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, "HybridDroneBay")
			addPart(Vector3.new(1.1, 0.65, 1.1), CFrame.new(0, 1.7 * u, 1.4 * u), glowCol, Enum.Material.Neon, Enum.PartType.Ball, "HybridSeekerCore")
		end
		muzzleZ = (-3.0 - len) * u

	elseif resolvedId == "LongRangeScout" or resolvedId == "SniperDrone" or resolvedId == "RangerDrone" or resolvedId == "StalkerDrone" or resolvedId == "OrbitalSniper" or resolvedId == "HunterDrone" then
		local isRanger = (resolvedId == "RangerDrone" or resolvedId == "OrbitalSniper")
		local isStalker = (resolvedId == "StalkerDrone")
		addWingPair(hullW * 0.46, 0, 0.9, 0.28, 4.4, 3.8, isStalker and darkCol or priCol, Enum.Material.SmoothPlastic, "ReconWing")
		addWingPair(hullW * 0.46 + 3.0, 0.12, 2.0, 0.22, 1.0, 1.8, glowCol, Enum.Material.Neon, "ReconTip")
		addPart(Vector3.new(1.1, 0.7, 1.6), CFrame.new(0, 1.35 * u, -0.2 * u), darkCol, Enum.Material.Concrete, Enum.PartType.Block, "OpticPod")
		addPart(Vector3.new(0.65, 0.45, 0.35), CFrame.new(0, 1.35 * u, -1.05 * u), glowCol, Enum.Material.Neon, Enum.PartType.Block, "OpticLens")

		local len = isRanger and 7.8 or (isStalker and 6.2 or 5.2)
		local bore = isStalker and 0.92 or 0.72
		addCylBarrel(0, -0.15, -2.5 - len * 0.5, len, bore, darkCol, glowCol, "RailLance")
		addPart(Vector3.new(0.6, bore * 1.45, bore * 1.45), CFrame.new(0, -0.15 * u, (-2.5 - len * 0.48) * u) * CFrame.Angles(0, math.rad(90), 0), priCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, "FocusRingA")
		muzzleZ = (-2.7 - len) * u

	elseif resolvedId == "SpreadShot" or resolvedId == "FlankDrone" or resolvedId == "PentaShotDrone" or resolvedId == "OctoDrone" or resolvedId == "PentaBlaster" or resolvedId == "OctoBarrage" then
		local isOcto = (resolvedId == "OctoDrone" or resolvedId == "OctoBarrage")
		local isFlank = (resolvedId == "FlankDrone")
		if isOcto then
			addPart(Vector3.new(1.1, 5.2, 5.2), CFrame.new(0, -0.1 * u, 0) * CFrame.Angles(0, 0, math.rad(90)), priCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, "OctoDisc")
			for octIdx = 1, 8 do
				local a = (octIdx - 1) * (math.pi / 4)
				local piv = CFrame.Angles(0, a, 0)
				createPart({
					Name = "OctoBarrel_" .. octIdx,
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(2.4, 0.68, 0.68) * u,
					CFrame = piv * CFrame.new(0, -0.1 * u, -3.2 * u) * CFrame.Angles(0, math.rad(90), 0),
					Color = darkCol,
					Material = Enum.Material.Concrete,
					Parent = m,
				})
				createPart({
					Name = "OctoTip_" .. octIdx,
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.42, 0.80, 0.80) * u,
					CFrame = piv * CFrame.new(0, -0.1 * u, -4.5 * u) * CFrame.Angles(0, math.rad(90), 0),
					Color = glowCol,
					Material = Enum.Material.Neon,
					Parent = m,
				})
			end
			muzzleZ = -4.6 * u
		elseif isFlank then
			addWingPair(hullW * 0.46, 0, 0, 0.34, 3.0, 2.8, priCol, Enum.Material.SmoothPlastic, "SymWing")
			addCylBarrel(0, -0.15, -4.2, 3.2, 0.92, darkCol, glowCol, "FlankFront")
			createPart({
				Name = "FlankRear",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(3.2, 0.92, 0.92) * u,
				CFrame = CFrame.new(0, -0.15 * u, 4.2 * u) * CFrame.Angles(0, math.rad(90), 0),
				Color = darkCol,
				Material = Enum.Material.Concrete,
				Parent = m,
			})
			createPart({
				Name = "FlankRearTip",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.48, 1.05, 1.05) * u,
				CFrame = CFrame.new(0, -0.15 * u, 5.9 * u) * CFrame.Angles(0, math.rad(90), 0),
				Color = glowCol,
				Material = Enum.Material.Neon,
				Parent = m,
			})
			muzzleZ = -5.9 * u
		else
			local nozzleCount = (resolvedId == "PentaShotDrone" or resolvedId == "PentaBlaster") and 5 or 3
			addWingPair(hullW * 0.48, -0.05, 0.4, 0.36, 3.4, 3.4, priCol, Enum.Material.SmoothPlastic, "BroadWing")
			local half = (nozzleCount - 1) * 0.5
			for nIdx = 1, nozzleCount do
				local rel = nIdx - 1 - half
				local angY = math.rad(-rel * 13)
				local piv = CFrame.new(Vector3.new(rel * 1.0, -0.18, -2.5) * u) * CFrame.Angles(0, angY, 0)
				createPart({
					Name = "SpreadBarrel_" .. nIdx,
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(2.4, 0.66, 0.66) * u,
					CFrame = piv * CFrame.new(0, 0, -1.2 * u) * CFrame.Angles(0, math.rad(90), 0),
					Color = darkCol,
					Material = Enum.Material.Concrete,
					Parent = m,
				})
				createPart({
					Name = "SpreadTip_" .. nIdx,
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.4, 0.76, 0.76) * u,
					CFrame = piv * CFrame.new(0, 0, -2.5 * u) * CFrame.Angles(0, math.rad(90), 0),
					Color = glowCol,
					Material = Enum.Material.Neon,
					Parent = m,
				})
			end
			muzzleZ = -5.1 * u
		end

	elseif resolvedId == "StickyBomber" or resolvedId == "TrapperDrone" or resolvedId == "MegaC4Drone" or resolvedId == "ClusterSapperDrone" or resolvedId == "ClusterSapper" or resolvedId == "NovaDemolisher" then
		local isCluster = (resolvedId == "ClusterSapperDrone" or resolvedId == "ClusterSapper")
		local isMegaC4 = (resolvedId == "MegaC4Drone" or resolvedId == "NovaDemolisher")
		local hazardYellow = Color3.fromRGB(255, 195, 38)
		local armedRed = Color3.fromRGB(255, 65, 55)
		addWingPair(hullW * 0.48, -0.08, 0.5, 0.45, 2.9, 3.6, hazardYellow, Enum.Material.SmoothPlastic, "HazardWing")
		for _, sx in ipairs({ -2.4, 2.4 }) do
			addPart(Vector3.new(0.95, 0.95, 0.95), CFrame.new(sx * u, -0.45 * u, 0.5 * u), armedRed, Enum.Material.Neon, Enum.PartType.Ball, "WingMinePod")
		end
		if isCluster then
			addCylBarrel(1.2, -0.15, -4.1, 2.5, 1.15, darkCol, hazardYellow, "ClusterChuteR")
			addCylBarrel(-1.2, -0.15, -4.1, 2.5, 1.15, darkCol, hazardYellow, "ClusterChuteL")
			muzzleZ = -5.5 * u
		else
			local bore = isMegaC4 and 2.35 or 1.65
			addCylBarrel(0, -0.18, -4.0, 2.6, bore, darkCol, isMegaC4 and armedRed or hazardYellow, "MortarLauncher")
			muzzleZ = -5.4 * u
		end

	else
		-- BasicDrone: Sleek Compact Delta Interceptor Fighter
		addWingPair(hullW * 0.48, -0.08, 0.5, 0.30, 2.8, 3.2, priCol, Enum.Material.SmoothPlastic, "InterceptorWing")
		addCylBarrel(0, -0.16, -3.9, 2.4, 0.72, darkCol, glowCol, "BasicLaserCannon")
		muzzleZ = -5.2 * u
	end

	-- Muzzle attachment cleanly placed at the front tip (-Z)
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "BeamMuzzle"
	muzzle.Position = Vector3.new(0, -0.16 * u, muzzleZ)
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
local function attachPlanetEvolutionUpgrades(model: Model, originCF: CFrame, radius: number, evoTier: number, atmoColor: Color3, ringColor: Color3)
	if evoTier < 2 then
		return
	end
	-- Tier 1..5 Grow a Planet: Soft Radial Atmosphere Halo + Polar Auroras + Puffy Clouds + Moons + Dust Ring + Thin Rings!
	local glowBill = Instance.new("BillboardGui")
	glowBill.Name = "AtmoGlowHalo"
	glowBill.Size = UDim2.new(radius * 2.95, 0, radius * 2.95, 0)
	glowBill.AlwaysOnTop = false
	glowBill.MaxDistance = 2400
	glowBill.LightInfluence = 0
	glowBill.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	glowBill.Parent = model.PrimaryPart

	local outerGlow = Instance.new("Frame")
	outerGlow.Size = UDim2.fromScale(1, 1)
	outerGlow.BackgroundColor3 = atmoColor
	outerGlow.BackgroundTransparency = (evoTier >= 3) and 0.84 or 0.90
	outerGlow.BorderSizePixel = 0
	outerGlow.Parent = glowBill
	local ogCorner = Instance.new("UICorner")
	ogCorner.CornerRadius = UDim.new(1, 0)
	ogCorner.Parent = outerGlow

	local midGlow = Instance.new("Frame")
	midGlow.Size = UDim2.fromScale(0.84, 0.84)
	midGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	midGlow.Position = UDim2.fromScale(0.5, 0.5)
	midGlow.BackgroundColor3 = atmoColor:Lerp(Color3.fromRGB(225, 248, 255), 0.35)
	midGlow.BackgroundTransparency = (evoTier >= 3) and 0.78 or 0.86
	midGlow.BorderSizePixel = 0
	midGlow.Parent = glowBill
	local mgCorner = Instance.new("UICorner")
	mgCorner.CornerRadius = UDim.new(1, 0)
	mgCorner.Parent = midGlow

	-- Soft glass/forcefield outer Fresnel atmosphere shell
	local atmoShell = Instance.new("Part")
	atmoShell.Name = "EvoAtmoHalo"
	atmoShell.Shape = Enum.PartType.Ball
	atmoShell.Size = Vector3.new(radius * 2.13, radius * 2.13, radius * 2.13)
	atmoShell.CFrame = originCF
	atmoShell.Anchored = true
	atmoShell.CanCollide = false
	atmoShell.CastShadow = false
	atmoShell.Color = atmoColor
	atmoShell.Material = Enum.Material.ForceField
	atmoShell.Transparency = (evoTier >= 3) and 0.62 or 0.74
	atmoShell.Parent = model

	-- Polar Aurora Curtains (Tier 3+)
	if evoTier >= 3 then
		for _, pSign in ipairs({ 1, -1 }) do
			local aurR = radius * 0.62
			local segs = 16
			for s = 1, segs do
				local a = (s / segs) * math.pi * 2
				local segLen = (2 * math.pi * aurR) / segs * 1.18
				local aur = Instance.new("Part")
				aur.Name = string.format("PolarAurora_%d_%d", pSign, s)
				aur.Size = Vector3.new(radius * 0.03, radius * 0.16, segLen)
				aur.CFrame = originCF * CFrame.new(0, pSign * radius * 0.96, 0) * CFrame.Angles(0, a, 0) * CFrame.new(aurR, 0, 0)
				aur.Anchored = true
				aur.CanCollide = false
				aur.CastShadow = false
				aur.Color = (s % 2 == 0) and Color3.fromRGB(48, 255, 208) or Color3.fromRGB(68, 198, 255)
				aur.Material = Enum.Material.Neon
				aur.Transparency = 0.68
				aur.Parent = model
			end
		end
	end

	-- Equatorial Orbital Dust Ring (animated on client!)
	local dustModel = Instance.new("Model")
	dustModel.Name = "OrbitalDustRing"
	dustModel:SetAttribute("OrbSpeed", 0.22)
	dustModel.Parent = model
	local dustRoot = Instance.new("Part")
	dustRoot.Name = "DustRoot"
	dustRoot.Size = Vector3.new(0.2, 0.2, 0.2)
	dustRoot.Transparency = 1
	dustRoot.Anchored = true
	dustRoot.CanCollide = false
	dustRoot.CFrame = originCF
	dustRoot.Parent = dustModel
	dustModel.PrimaryPart = dustRoot
	local dustCount = 24
	for d = 1, dustCount do
		local ang = (d / dustCount) * math.pi * 2 + (d % 3) * 0.08
		local dRad = radius * (1.36 + ((d % 5) * 0.12))
		local dY = (((d * 7) % 11) - 5) * radius * 0.032
		local sz = (d % 4 == 0) and (radius * 0.042) or (radius * 0.025)
		local p = Instance.new("Part")
		p.Name = "DustSpeck_" .. d
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(sz, sz, sz)
		p.CFrame = originCF * CFrame.new(math.cos(ang) * dRad, dY, math.sin(ang) * dRad)
		p.Anchored = true
		p.CanCollide = false
		p.CastShadow = false
		p.Color = (d % 5 == 0) and Color3.fromRGB(255, 232, 130) or Color3.fromRGB(235, 245, 255)
		p.Material = Enum.Material.Neon
		p.Transparency = 0.2
		p.Parent = dustModel
	end

	-- Smoothly Revolving Cratered Moons (animated on client!)
	local moonCount = (evoTier >= 5) and 3 or ((evoTier >= 3) and 2 or 1)
	for m = 1, moonCount do
		local moonModel = Instance.new("Model")
		moonModel.Name = "OrbitingMoon_" .. m
		local orbR = radius * (1.92 + (m - 1) * 0.42)
		local orbTilt = (m == 1 and 0.14) or ((m == 2) and -0.28 or 0.42)
		local orbSpeed = (m == 1 and 0.42) or ((m == 2) and 0.26 or 0.19)
		local orbPhase = ((m - 1) / math.max(1, moonCount)) * math.pi * 2 + 0.6
		moonModel:SetAttribute("MoonRadius", orbR)
		moonModel:SetAttribute("MoonTilt", orbTilt)
		moonModel:SetAttribute("MoonSpeed", orbSpeed)
		moonModel:SetAttribute("MoonPhase", orbPhase)
		moonModel.Parent = model

		local mDiam = radius * ((m == 1) and 0.34 or 0.24)
		local mPos = originCF.Position + Vector3.new(math.cos(orbPhase) * orbR, math.sin(orbPhase) * orbR * orbTilt, math.sin(orbPhase) * orbR)
		local mColor = (m == 1) and Color3.fromRGB(214, 220, 232) or ((m == 2) and atmoColor:Lerp(Color3.fromRGB(228, 236, 248), 0.55) or Color3.fromRGB(238, 224, 198))

		local mBody = Instance.new("Part")
		mBody.Name = "MoonCore"
		mBody.Shape = Enum.PartType.Ball
		mBody.Size = Vector3.new(mDiam, mDiam, mDiam)
		mBody.CFrame = CFrame.new(mPos)
		mBody.Anchored = true
		mBody.CanCollide = false
		mBody.CastShadow = true
		mBody.Color = mColor
		mBody.Material = Enum.Material.SmoothPlastic
		mBody.Parent = moonModel
		moonModel.PrimaryPart = mBody

		for cIdx, cDir in ipairs({ Vector3.new(0.4, 0.65, -0.64).Unit, Vector3.new(-0.7, -0.2, 0.68).Unit, Vector3.new(0.7, -0.5, 0.5).Unit }) do
			local cr = Instance.new("Part")
			cr.Name = "MoonCrater_" .. cIdx
			cr.Shape = Enum.PartType.Ball
			cr.Size = Vector3.new(mDiam * 0.28, mDiam * 0.08, mDiam * 0.28)
			cr.CFrame = radialCFrame(mPos, cDir, mDiam * 0.46, cIdx)
			cr.Anchored = true
			cr.CanCollide = false
			cr.CastShadow = false
			cr.Color = mColor:Lerp(Color3.fromRGB(48, 54, 68), 0.42)
			cr.Material = Enum.Material.Slate
			cr.Parent = moonModel
		end
	end

	-- Thin Translucent Glass Planetary Rings (Tier 4+!)
	if evoTier >= 4 then
		local function buildThinRing(prefix: string, ringR: number, segs: number, col: Color3, tiltCF: CFrame, bandW: number, transp: number)
			local segLen = (2 * math.pi * ringR) / segs * 1.14
			for i = 1, segs do
				local a = (i / segs) * math.pi * 2
				local seg = Instance.new("Part")
				seg.Name = prefix .. "_" .. i
				seg.Size = Vector3.new(radius * bandW, radius * 0.018, segLen)
				seg.CFrame = originCF * tiltCF * CFrame.Angles(0, a, 0) * CFrame.new(ringR, 0, 0)
				seg.Anchored = true
				seg.CanCollide = false
				seg.CastShadow = false
				seg.Color = col
				seg.Material = (evoTier >= 5 and i % 4 == 0) and Enum.Material.Neon or Enum.Material.Glass
				seg.Transparency = transp
				seg.Parent = model
			end
		end
		local ringTilt = CFrame.Angles(math.rad(16), 0, math.rad(11))
		buildThinRing("EvoFrostRingOuter", radius * 1.62, 36, atmoColor:Lerp(Color3.fromRGB(235, 246, 255), 0.55), ringTilt, 0.22, 0.54)
		buildThinRing("EvoFrostRingInner", radius * 1.40, 32, ringColor:Lerp(Color3.fromRGB(255, 245, 225), 0.45), ringTilt, 0.14, 0.62)
		if evoTier >= 5 then
			local goldCol = Color3.fromRGB(255, 218, 92)
			buildThinRing("EvoDysonHalo", radius * 1.82, 36, goldCol, CFrame.Angles(math.rad(-24), math.rad(15), 0), 0.08, 0.36)
		end
	end
end

-- Procedural Sculpted Grow-a-Planet Vertex-Colored Icosphere via EditableMesh (cached per biome+tier to avoid memory budget limits!)
local cachedTerrainMeshes: { [string]: { Mesh: MeshPart, BaseRadius: number } } = {}

local function buildGrowAPlanetTerrainMesh(
	radius: number,
	seedVal: number,
	biomeId: string,
	evoTier: number,
	waterColor: Color3,
	landColor: Color3,
	treeColor: Color3,
	rockColor: Color3,
	cloudColor: Color3
): MeshPart?
	local cacheKey = string.format("%s_T%d", biomeId, evoTier)
	local cached = cachedTerrainMeshes[cacheKey]
	if cached and cached.Mesh then
		local clone = cached.Mesh:Clone()
		local scale = radius / math.max(0.1, cached.BaseRadius)
		clone.Size = cached.Mesh.Size * scale
		clone.Anchored = true
		clone.CanCollide = false
		return clone
	end

	local ok, result = pcall(function()
		local asAny = AssetService :: any
		if not asAny or type(asAny.CreateEditableMesh) ~= "function" then
			return nil
		end
		local em = asAny:CreateEditableMesh()
		if not em then
			return nil
		end

		local phi = (1 + math.sqrt(5)) * 0.5
		local verts: { Vector3 } = {
			Vector3.new(-1, phi, 0).Unit, Vector3.new(1, phi, 0).Unit, Vector3.new(-1, -phi, 0).Unit, Vector3.new(1, -phi, 0).Unit,
			Vector3.new(0, -1, phi).Unit, Vector3.new(0, 1, phi).Unit, Vector3.new(0, -1, -phi).Unit, Vector3.new(0, 1, -phi).Unit,
			Vector3.new(phi, 0, -1).Unit, Vector3.new(phi, 0, 1).Unit, Vector3.new(-phi, 0, -1).Unit, Vector3.new(-phi, 0, 1).Unit,
		}
		local tris: { { number } } = {
			{ 1, 12, 6 }, { 1, 6, 2 }, { 1, 2, 8 }, { 1, 8, 11 }, { 1, 11, 12 },
			{ 2, 6, 10 }, { 6, 12, 5 }, { 12, 11, 3 }, { 11, 8, 7 }, { 8, 2, 9 },
			{ 4, 10, 5 }, { 4, 5, 3 }, { 4, 3, 7 }, { 4, 7, 9 }, { 4, 9, 10 },
			{ 5, 10, 6 }, { 3, 5, 12 }, { 7, 3, 11 }, { 9, 7, 8 }, { 10, 9, 2 },
		}

		local midCache: { [string]: number } = {}
		local function getMid(i1: number, i2: number): number
			local a, b = math.min(i1, i2), math.max(i1, i2)
			local key = tostring(a) .. "_" .. tostring(b)
			if midCache[key] then
				return midCache[key]
			end
			local m = (verts[i1] + verts[i2]).Unit
			table.insert(verts, m)
			local idx = #verts
			midCache[key] = idx
			return idx
		end

		for _ = 1, 3 do
			local nextTris: { { number } } = {}
			for _, t in ipairs(tris) do
				local m1 = getMid(t[1], t[2])
				local m2 = getMid(t[2], t[3])
				local m3 = getMid(t[3], t[1])
				table.insert(nextTris, { t[1], m1, m3 })
				table.insert(nextTris, { t[2], m2, m1 })
				table.insert(nextTris, { t[3], m3, m2 })
				table.insert(nextTris, { m1, m2, m3 })
			end
			tris = nextTris
		end

		local vIds: { number } = {}
		local cIds: { number } = {}
		local seaLevel = (evoTier <= 1) and -0.45 or ((evoTier == 2) and 0.08 or 0.04)
		local isVolcanic = (biomeId == "Volcanic") or (evoTier <= 1)

		for i, n in ipairs(verts) do
			local s1 = math.noise(n.X * 1.9 + seedVal, n.Y * 1.9 + seedVal * 0.3, n.Z * 1.9 - seedVal)
			local s2 = math.noise(n.X * 4.2 - seedVal * 0.6, n.Y * 4.2 + seedVal, n.Z * 4.2 + seedVal * 0.5) * 0.5
			local s3 = math.noise(n.X * 8.4 + seedVal * 0.2, n.Y * 8.4 - seedVal, n.Z * 8.4 + seedVal * 0.8) * 0.22
			local h = s1 + s2 + s3

			local absLat = math.abs(n.Y)
			local rMult: number
			local col: Color3

			if isVolcanic then
				rMult = 1.0 + h * 0.09
				if h < -0.18 then
					col = Color3.fromRGB(255, 118, 24)
				elseif h < -0.05 then
					col = Color3.fromRGB(168, 52, 22)
				else
					col = rockColor:Lerp(Color3.fromRGB(48, 44, 52), 0.55)
				end
			elseif absLat > 0.77 + h * 0.08 then
				rMult = 1.0 + math.max(0.015, h * 0.045)
				col = cloudColor:Lerp(Color3.fromRGB(220, 238, 255), 0.25)
			elseif h < seaLevel then
				rMult = 0.945 -- sits cleanly beneath glossy Ocean Sphere!
				col = waterColor:Lerp(Color3.fromRGB(12, 48, 96), 0.45)
			elseif h < seaLevel + 0.09 then
				rMult = 1.0 + (h - seaLevel) * 0.14 + 0.008
				col = landColor:Lerp(Color3.fromRGB(224, 202, 148), 0.55)
			elseif h < seaLevel + 0.36 then
				rMult = 1.0 + (h - seaLevel) * 0.14 + 0.012
				local t = (h - (seaLevel + 0.09)) / 0.27
				col = landColor:Lerp(treeColor, t * 0.75)
			elseif h < seaLevel + 0.62 then
				rMult = 1.0 + (h - seaLevel) * 0.18 + 0.016
				col = rockColor:Lerp(landColor, 0.28)
			else
				rMult = 1.0 + (h - seaLevel) * 0.22 + 0.02
				col = Color3.fromRGB(238, 244, 252)
			end

			vIds[i] = em:AddVertex(n * (radius * rMult))
			cIds[i] = em:AddColor(col, 1.0)
		end

		for _, t in ipairs(tris) do
			local fId = em:AddTriangle(vIds[t[1]], vIds[t[2]], vIds[t[3]])
			em:SetFaceColors(fId, { cIds[t[1]], cIds[t[2]], cIds[t[3]] })
		end

		local mp = asAny:CreateMeshPartAsync((Content :: any).fromObject(em))
		pcall(function()
			em:Destroy()
		end)
		if mp and mp:IsA("MeshPart") then
			mp.Name = "SculptedPlanetTerrain"
			mp.Material = Enum.Material.SmoothPlastic
			mp.Anchored = true
			mp.CanCollide = false
			mp.CastShadow = true
			mp.Reflectance = 0.04
			cachedTerrainMeshes[cacheKey] = { Mesh = mp:Clone(), BaseRadius = radius }
			return mp
		end
		return nil
	end)
	if ok and result then
		return result :: MeshPart
	end
	if not ok then
		warn("[PlanetGenerator] EditableMesh failed, using fallback sphere:", result)
	end
	return nil
end

function PlanetGenerator.BuildPlanetModel(
	playerName: string,
	look: any,
	_unusedSpeciesId: string?,
	_unusedEvoId: string?,
	planetTierScale: number,
	hideBillboard: boolean?,
	evolutionTier: number?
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
	local evoTier = math.max(1, math.floor(evolutionTier or 1))
	local biomeId = tostring(safeLook.Biome or safeLook.PlanetType or "Terrestrial")

	-- Try Procedural Grow-a-Planet Vertex-Colored Sculpted Icosphere FIRST (gorgeous organic worlds!)
	local seedHash = 0
	for i = 1, #playerName do
		seedHash += string.byte(playerName, i) * (i * 1.37)
	end
	for i = 1, #biomeId do
		seedHash += string.byte(biomeId, i) * 3.1
	end
	local sculptedTerrain = buildGrowAPlanetTerrainMesh(
		radius,
		seedHash * 0.13,
		biomeId,
		evoTier,
		waterColor,
		landColor,
		treeColor,
		rockColor,
		cloudColor
	)

	if sculptedTerrain then
		-- Smooth glossy Ocean / Core Sphere beneath sculpted continents
		local oceanCore = Instance.new("Part")
		oceanCore.Name = "PlanetCore"
		oceanCore.Shape = Enum.PartType.Ball
		oceanCore.Size = Vector3.new(diameter * 0.992, diameter * 0.992, diameter * 0.992)
		oceanCore.CFrame = originCF
		oceanCore.Anchored = true
		oceanCore.CanCollide = false
		oceanCore.CastShadow = true
		oceanCore.Color = (biomeId == "Volcanic" or evoTier <= 1) and Color3.fromRGB(255, 92, 18) or waterColor
		oceanCore.Material = (biomeId == "Volcanic" or evoTier <= 1) and Enum.Material.Neon or Enum.Material.Glass
		oceanCore.Reflectance = (biomeId == "Volcanic" or evoTier <= 1) and 0 or 0.18
		oceanCore.Transparency = (biomeId == "Volcanic" or evoTier <= 1) and 0 or 0.08
		oceanCore.Parent = model
		model.PrimaryPart = oceanCore

		sculptedTerrain.CFrame = originCF
		sculptedTerrain.Parent = model

		-- Soft rim/key light so the planet glows softly in deep space
		local planetLight = Instance.new("PointLight")
		planetLight.Color = (biomeId == "Volcanic" or evoTier <= 1) and Color3.fromRGB(255, 138, 65) or atmoColor:Lerp(Color3.fromRGB(240, 248, 255), 0.55)
		planetLight.Brightness = (evoTier <= 1) and 1.25 or 0.82
		planetLight.Range = radius * 4.8
		planetLight.Shadows = false
		planetLight.Parent = oceanCore

		-- Drifting Puffy Low-Poly Cloud Clusters (`OrbitingClouds` animated smoothly on client!)
		if evoTier >= 2 and biomeId ~= "Volcanic" then
			local cloudGroup = Instance.new("Model")
			cloudGroup.Name = "OrbitingClouds"
			cloudGroup:SetAttribute("OrbSpeed", 0.085)
			cloudGroup.Parent = model
			local cloudRoot = Instance.new("Part")
			cloudRoot.Name = "CloudRoot"
			cloudRoot.Size = Vector3.new(0.2, 0.2, 0.2)
			cloudRoot.Transparency = 1
			cloudRoot.Anchored = true
			cloudRoot.CanCollide = false
			cloudRoot.CFrame = originCF
			cloudRoot.Parent = cloudGroup
			cloudGroup.PrimaryPart = cloudRoot

			local numClusters = math.clamp(5 + evoTier * 2, 7, 13)
			for c = 1, numClusters do
				local ang = (c / numClusters) * math.pi * 2 + seedHash * 0.07
				local lat = math.sin(c * 2.1 + seedHash * 0.1) * 0.55
				local cDir = Vector3.new(math.cos(ang), lat, math.sin(ang)).Unit
				local baseCF = radialCFrame(originPos, cDir, radius * 1.078, ang)
				for puff = 1, 3 do
					local pOff = (puff == 1) and Vector3.zero or ((puff == 2) and Vector3.new(radius * 0.09, -radius * 0.012, radius * 0.03) or Vector3.new(-radius * 0.08, -radius * 0.01, -radius * 0.04))
					local pSz = (puff == 1) and radius * 0.17 or radius * 0.12
					local puffPart = Instance.new("Part")
					puffPart.Name = string.format("Cloud_%d_%d", c, puff)
					puffPart.Shape = Enum.PartType.Ball
					puffPart.Size = Vector3.new(pSz * 1.25, pSz * 0.58, pSz)
					puffPart.CFrame = baseCF * CFrame.new(pOff)
					puffPart.Anchored = true
					puffPart.CanCollide = false
					puffPart.CastShadow = false
					puffPart.Color = Color3.fromRGB(246, 250, 255)
					puffPart.Material = Enum.Material.SmoothPlastic
					puffPart.Transparency = 0.08
					puffPart.Parent = cloudGroup
				end
			end
		end

		-- Normal-aligned Glowing Volcano Cones (Tier 1..3)
		if evoTier <= 3 or biomeId == "Volcanic" then
			local vCount = (evoTier <= 1 or biomeId == "Volcanic") and 5 or 2
			for v = 1, vCount do
				local va = (v / vCount) * math.pi * 2 + 0.5
				local vDir = Vector3.new(math.cos(va), ((v % 2 == 0) and 0.25 or -0.22), math.sin(va)).Unit
				local vCF = radialCFrame(originPos, vDir, radius * 1.02, va)
				local magma = Instance.new("Part")
				magma.Name = "VolcanoGlow_" .. v
				magma.Shape = Enum.PartType.Ball
				magma.Size = Vector3.new(radius * 0.11, radius * 0.09, radius * 0.11)
				magma.CFrame = vCF
				magma.Anchored = true
				magma.CanCollide = false
				magma.Color = Color3.fromRGB(255, 92, 18)
				magma.Material = Enum.Material.Neon
				magma.Parent = model
			end
		end

		-- Warm Golden City Lights on Night/Land Surfaces (Tier 4+)
		if evoTier >= 4 then
			for lIdx = 1, 14 do
				local la = (lIdx / 14) * math.pi * 2 + seedHash * 0.11
				local lLat = math.sin(lIdx * 1.7 + seedHash * 0.2) * 0.52
				local lDir = Vector3.new(math.cos(la), lLat, math.sin(la)).Unit
				local cityDot = Instance.new("Part")
				cityDot.Name = "CityLight_" .. lIdx
				cityDot.Shape = Enum.PartType.Ball
				cityDot.Size = Vector3.new(radius * 0.042, radius * 0.042, radius * 0.042)
				cityDot.CFrame = radialCFrame(originPos, lDir, radius * 1.038, la)
				cityDot.Anchored = true
				cityDot.CanCollide = false
				cityDot.Color = Color3.fromRGB(255, 228, 122)
				cityDot.Material = Enum.Material.Neon
				cityDot.Parent = model
			end
		end

		attachPlanetEvolutionUpgrades(model, originCF, radius, evoTier, atmoColor, ringColor)
		if not hideBillboard then
			attachPlanetaryFlightVFX(oceanCore, radius, atmoColor, ringColor)
			attachPlanetWorldHUD(oceanCore, model, radius, playerName, accentGlow)
		end
		return model
	end

	-- Fallback when EditableMesh is unavailable: Solid Smooth Ocean / Core Sphere (`PlanetCore`)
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

	-- 8. Level Milestone Planet Evolution Rings / Moons / Corona & World-Space HUD
	attachPlanetEvolutionUpgrades(model, originCF, radius, math.max(1, math.floor(evolutionTier or 1)), atmoColor, ringColor)
	if not hideBillboard then
		attachPlanetWorldHUD(root, model, radius, playerName, accentGlow)
	end

	return model
end

-- Floating Golden Crown Model worn by the #1 Leaderboard King Planet (Human or AI Bot)
function PlanetGenerator.BuildLeaderCrown(radius: number): Model
	local crown = Instance.new("Model")
	crown.Name = "KingLeaderCrown"

	local s = math.clamp((radius or 10) / 10, 0.32, 2.6)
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
