--!strict
-- Escape Rod Wave - city chase obby

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")

local remotesFolder = ReplicatedStorage:FindFirstChild("EscapeRodWaveRemotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "EscapeRodWaveRemotes"
	remotesFolder.Parent = ReplicatedStorage
end

local hudUpdateRemote = remotesFolder:FindFirstChild("HudUpdate") :: RemoteEvent?
if not hudUpdateRemote then
	hudUpdateRemote = Instance.new("RemoteEvent")
	hudUpdateRemote.Name = "HudUpdate"
	hudUpdateRemote.Parent = remotesFolder
end

local CONFIG = {
	StartPosition = Vector3.new(0, 6, 0),
	CheckpointSpacing = 130,
	CheckpointCount = 8,
	RoadWidth = 48,
	SegmentDepth = 90,
	RunnerWalkSpeed = 18, -- slightly faster than Roblox default (16)
	RodWaveWalkSpeed = 15, -- slightly slower than previous RodWave default
	RodWaveCatchRadius = 7,
	DamageCooldown = 1.2,
	CoinAwardOnWin = 50,
}

local playerDataStore = DataStoreService:GetDataStore("EscapeRodWave_PlayerData_v2")

local activeCheckpointByPlayer: {[Player]: number} = {}
local lastDamageAtByCharacter: {[Model]: number} = {}
local currentRodWave: Player? = nil

local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3?,
	Material: Enum.Material?,
	Anchored: boolean?,
	CanCollide: boolean?,
	Parent: Instance,
})
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color or Color3.fromRGB(255, 255, 255)
	part.Material = props.Material or Enum.Material.Plastic
	part.Anchored = if props.Anchored == nil then true else props.Anchored
	part.CanCollide = if props.CanCollide == nil then true else props.CanCollide
	part.Parent = props.Parent
	return part
end

local function getOrCreateLeaderstats(player: Player)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end

	local wins = leaderstats:FindFirstChild("Wins") :: IntValue?
	if not wins then
		wins = Instance.new("IntValue")
		wins.Name = "Wins"
		wins.Parent = leaderstats
	end

	local coins = leaderstats:FindFirstChild("Coins") :: IntValue?
	if not coins then
		coins = Instance.new("IntValue")
		coins.Name = "Coins"
		coins.Parent = leaderstats
	end

	return wins, coins
end

local function savePlayerData(player: Player)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		return
	end

	local wins = leaderstats:FindFirstChild("Wins") :: IntValue?
	local coins = leaderstats:FindFirstChild("Coins") :: IntValue?
	if not wins or not coins then
		return
	end

	local key = string.format("player_%d", player.UserId)
	local payload = {
		wins = wins.Value,
		coins = coins.Value,
	}

	local ok, err = pcall(function()
		playerDataStore:SetAsync(key, payload)
	end)

	if not ok then
		warn("Failed to save data for", player.Name, err)
	end
end

local function loadPlayerData(player: Player)
	local wins, coins = getOrCreateLeaderstats(player)
	local key = string.format("player_%d", player.UserId)

	local ok, data = pcall(function()
		return playerDataStore:GetAsync(key)
	end)

	if ok and typeof(data) == "table" then
		wins.Value = tonumber(data.wins) or 0
		coins.Value = tonumber(data.coins) or 0
	else
		wins.Value = 0
		coins.Value = 0
	end
end

local function checkpointPosition(checkpointNumber: number): Vector3
	return CONFIG.StartPosition + Vector3.new(0, 0, checkpointNumber * CONFIG.CheckpointSpacing)
end

local function teleportToCheckpoint(character: Model, checkpointNumber: number)
	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoidRootPart then
		humanoidRootPart.CFrame = CFrame.new(checkpointPosition(checkpointNumber) + Vector3.new(0, 5, 0))
	end
end

local function applyKillTouch(part: BasePart)
	part.Touched:Connect(function(hit)
		local character = hit.Parent
		if not character then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end

		local now = os.clock()
		if lastDamageAtByCharacter[character] and now - lastDamageAtByCharacter[character] < CONFIG.DamageCooldown then
			return
		end
		lastDamageAtByCharacter[character] = now
		humanoid.Health = 0
	end)
end

local function setCharacterSpeed(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = if currentRodWave == player then CONFIG.RodWaveWalkSpeed else CONFIG.RunnerWalkSpeed
	end
end

local function broadcastRoles()
	for _, player in ipairs(Players:GetPlayers()) do
		hudUpdateRemote:FireClient(player, {
			type = "role",
			isRodWave = (player == currentRodWave),
			rodWaveName = currentRodWave and currentRodWave.DisplayName or "None",
		})
		setCharacterSpeed(player)
	end
end

local function pickRandomRodWave()
	local allPlayers = Players:GetPlayers()
	if #allPlayers == 0 then
		currentRodWave = nil
		return
	end

	currentRodWave = allPlayers[math.random(1, #allPlayers)]
	broadcastRoles()
end

local function createBuilding(parent: Instance, pos: Vector3, width: number, depth: number, height: number)
	makePart({
		Name = "Building",
		Size = Vector3.new(width, height, depth),
		CFrame = CFrame.new(pos + Vector3.new(0, height / 2, 0)),
		Color = Color3.fromRGB(math.random(80, 140), math.random(80, 140), math.random(80, 140)),
		Material = Enum.Material.Concrete,
		Parent = parent,
	})
end

local function createStreetLamp(parent: Instance, pos: Vector3)
	local pole = makePart({
		Name = "LampPole",
		Size = Vector3.new(1, 16, 1),
		CFrame = CFrame.new(pos + Vector3.new(0, 8, 0)),
		Color = Color3.fromRGB(35, 35, 35),
		Material = Enum.Material.Metal,
		Parent = parent,
	})

	local lightHead = makePart({
		Name = "LampHead",
		Size = Vector3.new(2, 1, 2),
		CFrame = pole.CFrame * CFrame.new(0, 8, 0),
		Color = Color3.fromRGB(255, 245, 170),
		Material = Enum.Material.Neon,
		Parent = parent,
	})

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 244, 200)
	light.Brightness = 2
	light.Range = 30
	light.Parent = lightHead
end

local function buildCitySegment(world: Instance, checkpointNumber: number)
	local zCenter = CONFIG.StartPosition.Z + checkpointNumber * CONFIG.CheckpointSpacing

	makePart({
		Name = string.format("Road_%d", checkpointNumber),
		Size = Vector3.new(CONFIG.RoadWidth, 1, CONFIG.SegmentDepth),
		CFrame = CFrame.new(0, 1, zCenter),
		Color = Color3.fromRGB(55, 55, 55),
		Material = Enum.Material.Asphalt,
		Parent = world,
	})

	makePart({
		Name = string.format("SidewalkLeft_%d", checkpointNumber),
		Size = Vector3.new(12, 2, CONFIG.SegmentDepth),
		CFrame = CFrame.new(-(CONFIG.RoadWidth / 2 + 6), 1.5, zCenter),
		Color = Color3.fromRGB(185, 185, 185),
		Material = Enum.Material.Concrete,
		Parent = world,
	})

	makePart({
		Name = string.format("SidewalkRight_%d", checkpointNumber),
		Size = Vector3.new(12, 2, CONFIG.SegmentDepth),
		CFrame = CFrame.new((CONFIG.RoadWidth / 2 + 6), 1.5, zCenter),
		Color = Color3.fromRGB(185, 185, 185),
		Material = Enum.Material.Concrete,
		Parent = world,
	})

	for i = 1, 3 do
		createBuilding(world, Vector3.new(-55 - i * 18, 0, zCenter - 30 + i * 30), 16, 16, math.random(30, 70))
		createBuilding(world, Vector3.new(55 + i * 18, 0, zCenter - 30 + i * 30), 16, 16, math.random(30, 70))
	end

	createStreetLamp(world, Vector3.new(-(CONFIG.RoadWidth / 2 + 4), 0, zCenter - 25))
	createStreetLamp(world, Vector3.new(CONFIG.RoadWidth / 2 + 4, 0, zCenter + 25))
end

local function addVariedObstacle(world: Instance, checkpointNumber: number)
	local zCenter = CONFIG.StartPosition.Z + checkpointNumber * CONFIG.CheckpointSpacing
	local pattern = ((checkpointNumber - 1) % 4) + 1

	if pattern == 1 then
		local lava = makePart({
			Name = "RoadLava",
			Size = Vector3.new(CONFIG.RoadWidth - 8, 1, 24),
			CFrame = CFrame.new(0, 0.5, zCenter + 20),
			Color = Color3.fromRGB(255, 80, 0),
			Material = Enum.Material.Neon,
			Parent = world,
		})
		applyKillTouch(lava)

		for lane = -1, 1 do
			makePart({
				Name = "Beam",
				Size = Vector3.new(6, 1, 24),
				CFrame = CFrame.new(lane * 12, 2, zCenter + 20),
				Color = Color3.fromRGB(230, 230, 230),
				Material = Enum.Material.Metal,
				Parent = world,
			})
		end
	elseif pattern == 2 then
		local spinnerPivot = makePart({
			Name = "SpinnerPivot",
			Size = Vector3.new(2, 8, 2),
			CFrame = CFrame.new(0, 5, zCenter + 12),
			Color = Color3.fromRGB(100, 100, 100),
			Material = Enum.Material.Metal,
			Parent = world,
		})

		local spinnerBar = makePart({
			Name = "SpinnerBar",
			Size = Vector3.new(CONFIG.RoadWidth - 6, 1, 2),
			CFrame = spinnerPivot.CFrame * CFrame.new(0, -2, 0),
			Color = Color3.fromRGB(255, 0, 80),
			Material = Enum.Material.Neon,
			Parent = world,
		})
		applyKillTouch(spinnerBar)

		local origin = spinnerPivot.Position
		RunService.Heartbeat:Connect(function()
			spinnerBar.CFrame = CFrame.new(origin) * CFrame.Angles(0, os.clock() * 1.7, 0) * CFrame.new(0, -2, 0)
		end)
	elseif pattern == 3 then
		for i = 1, 3 do
			local car = makePart({
				Name = "TrafficCar",
				Size = Vector3.new(8, 4, 14),
				CFrame = CFrame.new(-20 + i * 14, 3, zCenter + 14),
				Color = Color3.fromRGB(math.random(80, 255), math.random(80, 255), math.random(80, 255)),
				Material = Enum.Material.SmoothPlastic,
				Parent = world,
			})
			applyKillTouch(car)

			local origin = car.Position
			local offset = i * 0.8
			RunService.Heartbeat:Connect(function()
				car.Position = origin + Vector3.new(math.sin(os.clock() * 1.8 + offset) * 20, 0, 0)
			end)
		end
	else
		for jump = 1, 5 do
			local platform = makePart({
				Name = "RoofJump",
				Size = Vector3.new(14, 2, 14),
				CFrame = CFrame.new(-14 + (jump % 2) * 28, 5 + jump * 5, zCenter - 12 + jump * 10),
				Color = Color3.fromRGB(130, 170, 230),
				Material = Enum.Material.Concrete,
				Parent = world,
			})

			if jump > 1 then
				local hazard = makePart({
					Name = "RooftopHazard",
					Size = Vector3.new(4, 4, 4),
					CFrame = platform.CFrame * CFrame.new(0, 3, 0),
					Color = Color3.fromRGB(255, 0, 0),
					Material = Enum.Material.Neon,
					Parent = world,
				})
				applyKillTouch(hazard)
			end
		end
	end
end

local function buildWorld()
	local existing = workspace:FindFirstChild("EscapeRodWaveWorld")
	if existing then
		existing:Destroy()
	end

	local world = Instance.new("Folder")
	world.Name = "EscapeRodWaveWorld"
	world.Parent = workspace

	makePart({
		Name = "SpawnPad",
		Size = Vector3.new(48, 2, 70),
		CFrame = CFrame.new(CONFIG.StartPosition),
		Color = Color3.fromRGB(70, 170, 255),
		Material = Enum.Material.Neon,
		Parent = world,
	})

	for checkpointNumber = 1, CONFIG.CheckpointCount do
		buildCitySegment(world, checkpointNumber)
		addVariedObstacle(world, checkpointNumber)

		local checkpoint = makePart({
			Name = string.format("Checkpoint_%d", checkpointNumber),
			Size = Vector3.new(16, 1, 16),
			CFrame = CFrame.new(0, 4, CONFIG.StartPosition.Z + checkpointNumber * CONFIG.CheckpointSpacing - 35),
			Color = Color3.fromRGB(100, 255, 120),
			Material = Enum.Material.Neon,
			Parent = world,
		})

		checkpoint.Touched:Connect(function(hit)
			local character = hit.Parent
			if not character then
				return
			end
			local player = Players:GetPlayerFromCharacter(character)
			if not player then
				return
			end

			if (activeCheckpointByPlayer[player] or 0) < checkpointNumber then
				activeCheckpointByPlayer[player] = checkpointNumber
				hudUpdateRemote:FireClient(player, { type = "checkpoint", value = checkpointNumber })
			end
		end)
	end

	local endZ = CONFIG.CheckpointCount * CONFIG.CheckpointSpacing + 130
	local arbysBase = makePart({
		Name = "ArbysBase",
		Size = Vector3.new(80, 2, 80),
		CFrame = CFrame.new(0, 2, endZ),
		Color = Color3.fromRGB(132, 38, 38),
		Material = Enum.Material.SmoothPlastic,
		Parent = world,
	})

	local sign = makePart({
		Name = "ArbysSign",
		Size = Vector3.new(30, 18, 2),
		CFrame = arbysBase.CFrame * CFrame.new(0, 16, -30),
		Color = Color3.fromRGB(210, 45, 45),
		Material = Enum.Material.Neon,
		Parent = world,
	})

	local surfaceGui = Instance.new("SurfaceGui")
	surfaceGui.Face = Enum.NormalId.Front
	surfaceGui.Parent = sign
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextColor3 = Color3.fromRGB(255, 255, 255)
	text.TextScaled = true
	text.Font = Enum.Font.GothamBlack
	text.Text = "ARBY'S"
	text.Parent = surfaceGui

	local winPad = makePart({
		Name = "WinPad",
		Size = Vector3.new(18, 1, 18),
		CFrame = arbysBase.CFrame * CFrame.new(0, 3, 0),
		Color = Color3.fromRGB(255, 225, 60),
		Material = Enum.Material.Neon,
		Parent = world,
	})

	winPad.Touched:Connect(function(hit)
		local character = hit.Parent
		if not character then
			return
		end
		local player = Players:GetPlayerFromCharacter(character)
		if not player then
			return
		end

		local wins, coins = getOrCreateLeaderstats(player)
		wins.Value += 1
		coins.Value += CONFIG.CoinAwardOnWin
		activeCheckpointByPlayer[player] = 0

		hudUpdateRemote:FireClient(player, {
			type = "win",
			wins = wins.Value,
			coins = coins.Value,
		})

		task.delay(0.2, function()
			if player.Character then
				teleportToCheckpoint(player.Character, 0)
			end
		end)
	end)
end

RunService.Heartbeat:Connect(function()
	if not currentRodWave then
		return
	end

	local rodCharacter = currentRodWave.Character
	local rodRoot = rodCharacter and rodCharacter:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not rodRoot then
		return
	end

	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= currentRodWave then
			local otherCharacter = other.Character
			local otherRoot = otherCharacter and otherCharacter:FindFirstChild("HumanoidRootPart") :: BasePart?
			local otherHumanoid = otherCharacter and otherCharacter:FindFirstChildOfClass("Humanoid")
			if otherRoot and otherHumanoid and otherHumanoid.Health > 0 then
				if (otherRoot.Position - rodRoot.Position).Magnitude <= CONFIG.RodWaveCatchRadius then
					local now = os.clock()
					if not lastDamageAtByCharacter[otherCharacter :: Model]
						or now - lastDamageAtByCharacter[otherCharacter :: Model] >= CONFIG.DamageCooldown then
						lastDamageAtByCharacter[otherCharacter :: Model] = now
						otherHumanoid.Health = 0
					end
				end
			end
		end
	end
end)

local function onCharacterAdded(player: Player, character: Model)
	task.defer(function()
		teleportToCheckpoint(character, activeCheckpointByPlayer[player] or 0)
		setCharacterSpeed(player)
	end)
end

Players.PlayerAdded:Connect(function(player)
	loadPlayerData(player)
	activeCheckpointByPlayer[player] = 0

	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)

	task.delay(0.5, function()
		if not currentRodWave then
			pickRandomRodWave()
		else
			broadcastRoles()
		end
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	savePlayerData(player)
	activeCheckpointByPlayer[player] = nil

	if currentRodWave == player then
		pickRandomRodWave()
	end
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		savePlayerData(player)
	end
end)

buildWorld()
pickRandomRodWave()
