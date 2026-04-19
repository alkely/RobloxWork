--!strict
-- Escape Rod Wave - full server game loop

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
	CheckpointSpacing = 120,
	CheckpointCount = 8,
	LaneWidth = 60,
	WalkwayHeight = 2,
	WalkwayDepth = 80,
	MovingHazardSpeed = 12,
	RodWaveSpeed = 20,
	DamageCooldown = 1.2,
	CoinAwardOnWin = 50,
}

local playerDataStore = DataStoreService:GetDataStore("EscapeRodWave_PlayerData_v1")

local activeCheckpointByPlayer: {[Player]: number} = {}
local roundStartByPlayer: {[Player]: number} = {}
local lastDamageAtByCharacter: {[Model]: number} = {}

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

local function buildWorld()
	local world = Instance.new("Folder")
	world.Name = "EscapeRodWaveWorld"
	world.Parent = workspace

	makePart({
		Name = "SpawnPad",
		Size = Vector3.new(CONFIG.LaneWidth, CONFIG.WalkwayHeight, CONFIG.WalkwayDepth),
		CFrame = CFrame.new(CONFIG.StartPosition),
		Color = Color3.fromRGB(57, 160, 255),
		Material = Enum.Material.Neon,
		Parent = world,
	})

	for checkpointNumber = 1, CONFIG.CheckpointCount do
		local zOffset = checkpointNumber * CONFIG.CheckpointSpacing
		makePart({
			Name = string.format("Walkway_%d", checkpointNumber),
			Size = Vector3.new(CONFIG.LaneWidth, CONFIG.WalkwayHeight, CONFIG.WalkwayDepth),
			CFrame = CFrame.new(CONFIG.StartPosition + Vector3.new(0, 0, zOffset)),
			Color = Color3.fromRGB(230, 230, 230),
			Material = Enum.Material.Concrete,
			Parent = world,
		})

		local checkpoint = makePart({
			Name = string.format("Checkpoint_%d", checkpointNumber),
			Size = Vector3.new(16, 1, 16),
			CFrame = CFrame.new(CONFIG.StartPosition + Vector3.new(0, 4, zOffset)),
			Color = Color3.fromRGB(90, 255, 130),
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
				hudUpdateRemote:FireClient(player, {
					type = "checkpoint",
					value = checkpointNumber,
				})
			end
		end)

		if checkpointNumber < CONFIG.CheckpointCount then
			local lava = makePart({
				Name = string.format("Lava_%d", checkpointNumber),
				Size = Vector3.new(CONFIG.LaneWidth, 1, 36),
				CFrame = CFrame.new(CONFIG.StartPosition + Vector3.new(0, -3, zOffset + 50)),
				Color = Color3.fromRGB(255, 90, 0),
				Material = Enum.Material.Neon,
				Parent = world,
			})
			applyKillTouch(lava)

			local movingHazard = makePart({
				Name = string.format("MovingHazard_%d", checkpointNumber),
				Size = Vector3.new(8, 8, 8),
				CFrame = CFrame.new(CONFIG.StartPosition + Vector3.new(0, 8, zOffset + 18)),
				Color = Color3.fromRGB(255, 0, 0),
				Material = Enum.Material.Neon,
				Parent = world,
			})
			applyKillTouch(movingHazard)

			local origin = movingHazard.Position
			local radius = (CONFIG.LaneWidth / 2) - 8
			local timeOffset = checkpointNumber * 0.8
			RunService.Heartbeat:Connect(function()
				local t = os.clock() * (CONFIG.MovingHazardSpeed / 10) + timeOffset
				movingHazard.Position = origin + Vector3.new(math.sin(t) * radius, 0, 0)
			end)
		end
	end

	-- End goal: Arby's
	local endZ = CONFIG.CheckpointCount * CONFIG.CheckpointSpacing + 130
	local arbysBase = makePart({
		Name = "ArbysBase",
		Size = Vector3.new(80, 2, 80),
		CFrame = CFrame.new(CONFIG.StartPosition + Vector3.new(0, 2, endZ)),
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
		roundStartByPlayer[player] = os.clock()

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

	-- Rod Wave chaser
	local rodWave = makePart({
		Name = "RodWave",
		Size = Vector3.new(10, 12, 10),
		CFrame = CFrame.new(CONFIG.StartPosition + Vector3.new(0, 10, -40)),
		Color = Color3.fromRGB(60, 40, 180),
		Material = Enum.Material.Neon,
		Parent = world,
	})
	applyKillTouch(rodWave)

	RunService.Heartbeat:Connect(function(dt)
		local nearestCharacter: Model? = nil
		local nearestDistance = math.huge
		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local dist = (root.Position - rodWave.Position).Magnitude
				if dist < nearestDistance then
					nearestDistance = dist
					nearestCharacter = character
				end
			end
		end

		if nearestCharacter then
			local root = nearestCharacter:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local dir = (root.Position - rodWave.Position)
				if dir.Magnitude > 1 then
					rodWave.Position += dir.Unit * CONFIG.RodWaveSpeed * dt
				end
			end
		end
	end)
end

local function onCharacterAdded(player: Player, character: Model)
	task.defer(function()
		local checkpoint = activeCheckpointByPlayer[player] or 0
		teleportToCheckpoint(character, checkpoint)
	end)
end

Players.PlayerAdded:Connect(function(player)
	loadPlayerData(player)
	activeCheckpointByPlayer[player] = 0
	roundStartByPlayer[player] = os.clock()

	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	savePlayerData(player)
	activeCheckpointByPlayer[player] = nil
	roundStartByPlayer[player] = nil
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		savePlayerData(player)
	end
end)

buildWorld()
