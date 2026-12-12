--!strict
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetManifest = require(Shared:WaitForChild("AssetManifest"))
local PlanetConfig = require(Shared:WaitForChild("PlanetConfig"))
local PlanetGenerator = require(Shared:WaitForChild("PlanetGenerator"))

local GlobalLeaderboardManager = {}

type CategorySpec = {
	Key: "MaxLevel" | "TotalKills" | "BestScore",
	StoreName: string,
	UnitSuffix: string,
	TitlePrefix: string,
}

local CATEGORIES: { CategorySpec } = {
	{
		Key = "MaxLevel",
		StoreName = "CosmicPlanetSim_AllTime_MaxLevel_V1",
		UnitSuffix = "Lv.",
		TitlePrefix = "⭐ #1 HIGHEST LEVEL",
	},
	{
		Key = "TotalKills",
		StoreName = "CosmicPlanetSim_AllTime_TotalKills_V1",
		UnitSuffix = "Kills",
		TitlePrefix = "⚔️ #1 MOST KILLS",
	},
	{
		Key = "BestScore",
		StoreName = "CosmicPlanetSim_AllTime_BestScore_V1",
		UnitSuffix = "Score",
		TitlePrefix = "👑 #1 TOP SCORE",
	},
}

local orderedStores: { [string]: OrderedDataStore } = {}
local warnedOrderedUnavailable = false
local nameCache: { [number]: string } = {}
local lastWriteByPlayer: { [number]: number } = {}
local lastRecordCache: { [number]: { MaxLevel: number, TotalKills: number, BestScore: number } } = {}
local lastChampionUserId: { [string]: number } = {}
local championModels: { [string]: Model } = {}
local activeCosmosModel: Model? = nil
local activePlayerStatesRef: { [Player]: any }? = nil
local isRefreshing = false

local function getOrderedStore(spec: CategorySpec): OrderedDataStore?
	if orderedStores[spec.Key] then
		return orderedStores[spec.Key]
	end
	local ok, res = pcall(function()
		return DataStoreService:GetOrderedDataStore(spec.StoreName)
	end)
	if ok and res then
		orderedStores[spec.Key] = res
		return res
	end
	if not warnedOrderedUnavailable then
		warnedOrderedUnavailable = true
		warn("[GlobalLeaderboardManager] OrderedDataStore unavailable (enable Studio API Services for live cross-server saves):", res)
	end
	return nil
end

local function resolveUsername(userId: number): string
	if userId <= 0 then
		return "Guest_" .. tostring(math.abs(userId))
	end
	if nameCache[userId] then
		return nameCache[userId]
	end
	local online = Players:GetPlayerByUserId(userId)
	if online then
		nameCache[userId] = online.DisplayName
		return online.DisplayName
	end
	local ok, fetched = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(fetched) == "string" and #fetched > 0 then
		nameCache[userId] = fetched
		return fetched
	end
	return "Commander_" .. tostring(userId)
end

local function formatEntryValue(spec: CategorySpec, val: number): string
	if spec.Key == "MaxLevel" then
		return "Lv." .. tostring(math.floor(val))
	elseif spec.Key == "TotalKills" then
		return PlanetConfig.FormatNumber(val) .. " Kills"
	else
		return PlanetConfig.FormatNumber(val) .. " Pts"
	end
end

local function buildChampionStatue(catKey: string, userId: number, podium: BasePart, hallFolder: Model)
	if championModels[catKey] then
		championModels[catKey]:Destroy()
		championModels[catKey] = nil
	end
	if userId <= 0 then
		return
	end

	local standPosAttr = podium:GetAttribute("StatueStandPos")
	local facingPosAttr = podium:GetAttribute("StatueFacingPos")
	local standPos = typeof(standPosAttr) == "Vector3" and standPosAttr or (podium.Position + Vector3.new(0, 2.2, 0))
	local facingPos = typeof(facingPosAttr) == "Vector3" and facingPosAttr or (standPos + Vector3.new(0, 0, -16))
	local yawCF = CFrame.lookAt(standPos, Vector3.new(facingPos.X, standPos.Y, facingPos.Z))

	local model: Model? = nil
	local okU, resU = pcall(function()
		return Players:CreateHumanoidModelFromUserId(userId)
	end)
	if okU and resU and resU:IsA("Model") then
		model = resU
	else
		local fallbackDesc = Instance.new("HumanoidDescription")
		fallbackDesc.Face = AssetManifest.NPCFaceIds.EpicGrin
		fallbackDesc.Shirt = AssetManifest.CatalogOutfits.Shirts.MotoBlue
		fallbackDesc.Pants = AssetManifest.CatalogOutfits.Pants.DarkJeans
		fallbackDesc.HatAccessory = tostring(AssetManifest.CatalogOutfits.Hats.CrownOfOmsis)
		local okF, resF = pcall(function()
			return Players:CreateHumanoidModelFromDescription(fallbackDesc, Enum.HumanoidRigType.R15)
		end)
		if okF and resF and resF:IsA("Model") then
			model = resF
		end
	end

	if not model then
		return
	end

	model.Name = "ChampionStatue_" .. catKey
	model:SetAttribute("IsChampionStatue", true)
	for _, ch in ipairs(model:GetChildren()) do
		if ch:IsA("Script") or ch:IsA("LocalScript") then
			ch:Destroy()
		end
	end

	local hum = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			if desc == hrp then
				desc.Anchored = true
				desc.CanCollide = false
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

		local hipH = (hum.HipHeight > 0 and hum.HipHeight or 2.0) + (hrp.Size.Y * 0.5)
		model:PivotTo(yawCF * CFrame.new(0, hipH, 0))
		model.Parent = hallFolder

		local animator = hum:FindFirstChildOfClass("Animator")
		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = hum
		end
		local idleAnim = Instance.new("Animation")
		idleAnim.Name = "IdleAnimation"
		idleAnim.AnimationId = AssetManifest.Animations.R15Idle
		idleAnim.Parent = hum
		pcall(function()
			local track = (animator :: Animator):LoadAnimation(idleAnim)
			track.Looped = true
			track.Priority = Enum.AnimationPriority.Idle
			track:Play()
		end)

		local head = model:FindFirstChild("Head") :: BasePart?
		if head then
			local crown = PlanetGenerator.BuildLeaderCrown(3.6)
			for _, cp in ipairs(crown:GetDescendants()) do
				if cp:IsA("BasePart") then
					cp.CanCollide = false
					cp.Massless = true
				end
			end
			crown:PivotTo(head.CFrame * CFrame.new(0, 1.35, 0))
			local cwRoot = crown.PrimaryPart
			if cwRoot then
				cwRoot.Anchored = false
				for _, cp in ipairs(crown:GetDescendants()) do
					if cp:IsA("BasePart") and cp ~= cwRoot then
						cp.Anchored = false
						local wc = Instance.new("WeldConstraint")
						wc.Part0 = cwRoot
						wc.Part1 = cp
						wc.Parent = cwRoot
					end
				end
				local hw = Instance.new("WeldConstraint")
				hw.Part0 = head
				hw.Part1 = cwRoot
				hw.Parent = cwRoot
			end
			crown.Parent = model
		end

		championModels[catKey] = model
	else
		model:Destroy()
	end
end

local function refreshSingleCategory(spec: CategorySpec, cosmosModel: Model, statesRef: { [Player]: any })
	local hallFolder = cosmosModel:FindFirstChild("GlobalHallOfLegends", true)
	if not hallFolder or not hallFolder:IsA("Model") then
		return
	end

	local mergedMap: { [number]: number } = {}
	local ods = getOrderedStore(spec)
	if ods then
		local ok, pages = pcall(function()
			return ods:GetSortedAsync(false, 10)
		end)
		if ok and pages then
			local entries = pages:GetCurrentPage()
			for _, rec in ipairs(entries) do
				local uid = tonumber(rec.key)
				local val = tonumber(rec.value)
				if uid and val then
					mergedMap[uid] = math.max(mergedMap[uid] or 0, math.floor(val))
				end
			end
		end
	end

	-- Merge live online players so boards & avatars show up immediately even in fresh/Studio servers
	for plr, st in pairs(statesRef) do
		if plr.UserId > 0 and st then
			local val = 0
			if spec.Key == "MaxLevel" then
				val = math.max(st.BestLevel or 1, st.Level or 1)
			elseif spec.Key == "TotalKills" then
				val = math.max(st.TotalKills or 0, st.Kills or 0)
			else
				val = math.max(st.BestScore or 0, math.floor(math.max(st.TotalScore or 0, st.PlanetValueScore or 0)))
			end
			if val > (mergedMap[plr.UserId] or 0) then
				mergedMap[plr.UserId] = val
			end
		end
	end

	local sorted: { { UserId: number, Value: number } } = {}
	for uid, val in pairs(mergedMap) do
		if val > 0 or spec.Key == "MaxLevel" then
			table.insert(sorted, { UserId = uid, Value = val })
		end
	end
	table.sort(sorted, function(a, b)
		if a.Value ~= b.Value then
			return a.Value > b.Value
		end
		return a.UserId < b.UserId
	end)

	local gui = hallFolder:FindFirstChild("GlobalBoardGui_" .. spec.Key, true)
	local bg = gui and gui:FindFirstChildOfClass("Frame")
	if bg then
		for r = 1, 10 do
			local rowLbl = bg:FindFirstChild("Row_" .. r) :: TextLabel?
			if rowLbl then
				local rec = sorted[r]
				if rec then
					local dispName = resolveUsername(rec.UserId)
					rowLbl.Visible = true
					rowLbl.Text = string.format("  #%d   %s   —   %s", r, dispName, formatEntryValue(spec, rec.Value))
					if r == 1 then
						rowLbl.TextColor3 = Color3.fromRGB(255, 224, 82)
					elseif r == 2 then
						rowLbl.TextColor3 = Color3.fromRGB(215, 232, 255)
					elseif r == 3 then
						rowLbl.TextColor3 = Color3.fromRGB(245, 178, 118)
					else
						rowLbl.TextColor3 = Color3.fromRGB(225, 238, 255)
					end
				elseif r == 1 then
					rowLbl.Visible = true
					rowLbl.Text = "  No Global Champions Recorded Yet!"
					rowLbl.TextColor3 = Color3.fromRGB(165, 190, 225)
				else
					rowLbl.Visible = false
				end
			end
		end
	end

	local podium = hallFolder:FindFirstChild("ChampionPodium_" .. spec.Key, true)
	local topRec = sorted[1]
	if podium and podium:IsA("BasePart") then
		local tagBB = podium:FindFirstChild("ChampionTag_" .. spec.Key)
		local nameLbl = tagBB and tagBB:FindFirstChild("ChampName", true) :: TextLabel?
		local valLbl = tagBB and tagBB:FindFirstChild("ChampVal", true) :: TextLabel?
		if topRec then
			local champName = resolveUsername(topRec.UserId)
			if nameLbl then
				nameLbl.Text = champName
			end
			if valLbl then
				valLbl.Text = formatEntryValue(spec, topRec.Value)
			end
			if lastChampionUserId[spec.Key] ~= topRec.UserId then
				lastChampionUserId[spec.Key] = topRec.UserId
				task.spawn(buildChampionStatue, spec.Key, topRec.UserId, podium, hallFolder)
			end
		else
			if nameLbl then
				nameLbl.Text = "Awaiting Champion"
			end
			if valLbl then
				valLbl.Text = "---"
			end
		end
	end
end

function GlobalLeaderboardManager.RefreshAll()
	if isRefreshing or not activeCosmosModel or not activePlayerStatesRef then
		return
	end
	isRefreshing = true
	for _, spec in ipairs(CATEGORIES) do
		refreshSingleCategory(spec, activeCosmosModel, activePlayerStatesRef)
	end
	isRefreshing = false
end

function GlobalLeaderboardManager.UpdatePlayerRecords(player: Player, state: { [string]: any }, forceNow: boolean?)
	if not player or player.UserId <= 0 or not state then
		return
	end
	local uid = player.UserId
	local curMaxLv = math.max(tonumber(state.BestLevel) or 1, tonumber(state.Level) or 1)
	local curKills = math.max(tonumber(state.TotalKills) or 0, tonumber(state.Kills) or 0)
	local curBestScore = math.max(
		tonumber(state.BestScore) or 0,
		math.floor(math.max(tonumber(state.TotalScore) or 0, tonumber(state.PlanetValueScore) or 0))
	)
	state.BestLevel = curMaxLv
	state.TotalKills = curKills
	state.BestScore = curBestScore

	local now = os.clock()
	if not forceNow and (now - (lastWriteByPlayer[uid] or 0)) < 25 then
		return
	end

	local prev = lastRecordCache[uid]
	if prev and prev.MaxLevel >= curMaxLv and prev.TotalKills >= curKills and prev.BestScore >= curBestScore then
		return
	end
	lastWriteByPlayer[uid] = now
	lastRecordCache[uid] = { MaxLevel = curMaxLv, TotalKills = curKills, BestScore = curBestScore }

	task.spawn(function()
		local keyStr = tostring(uid)
		local valByKey: { [string]: number } = {
			MaxLevel = curMaxLv,
			TotalKills = curKills,
			BestScore = curBestScore,
		}
		for _, spec in ipairs(CATEGORIES) do
			local ods = getOrderedStore(spec)
			local newVal = math.floor(valByKey[spec.Key] or 0)
			if ods and newVal > 0 then
				pcall(function()
					ods:UpdateAsync(keyStr, function(oldVal: any)
						local prevVal = tonumber(oldVal) or 0
						if newVal > prevVal then
							return newVal
						end
						return nil
					end)
				end)
			end
		end
	end)
end

function GlobalLeaderboardManager.Start(cosmosModel: Model, playerStatesRef: { [Player]: any })
	activeCosmosModel = cosmosModel
	activePlayerStatesRef = playerStatesRef

	task.spawn(function()
		task.wait(3.0)
		while true do
			GlobalLeaderboardManager.RefreshAll()
			task.wait(55)
		end
	end)
end

return GlobalLeaderboardManager
