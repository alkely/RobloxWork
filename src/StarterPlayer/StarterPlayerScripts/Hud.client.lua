--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local remotesFolder = ReplicatedStorage:WaitForChild("EscapeRodWaveRemotes")
local hudUpdateRemote = remotesFolder:WaitForChild("HudUpdate") :: RemoteEvent

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "EscapeRodWaveHUD"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(360, 140)
panel.Position = UDim2.fromOffset(16, 16)
panel.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
panel.BackgroundTransparency = 0.2
panel.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -20, 0, 26)
title.Position = UDim2.fromOffset(10, 8)
title.BackgroundTransparency = 1
title.TextXAlignment = Enum.TextXAlignment.Left
title.Font = Enum.Font.GothamBlack
title.TextSize = 18
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.Text = "Escape Rod Wave"
title.Parent = panel

local objective = Instance.new("TextLabel")
objective.Size = UDim2.new(1, -20, 0, 22)
objective.Position = UDim2.fromOffset(10, 36)
objective.BackgroundTransparency = 1
objective.TextXAlignment = Enum.TextXAlignment.Left
objective.Font = Enum.Font.Gotham
objective.TextSize = 15
objective.TextColor3 = Color3.fromRGB(230, 230, 230)
objective.Text = "Objective: Reach Arby's"
objective.Parent = panel

local statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(1, -20, 0, 22)
statusLabel.Position = UDim2.fromOffset(10, 64)
statusLabel.BackgroundTransparency = 1
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.Font = Enum.Font.GothamBold
statusLabel.TextSize = 16
statusLabel.TextColor3 = Color3.fromRGB(94, 255, 120)
statusLabel.Text = "Checkpoint: 0"
statusLabel.Parent = panel

local roleLabel = Instance.new("TextLabel")
roleLabel.Size = UDim2.new(1, -20, 0, 22)
roleLabel.Position = UDim2.fromOffset(10, 92)
roleLabel.BackgroundTransparency = 1
roleLabel.TextXAlignment = Enum.TextXAlignment.Left
roleLabel.Font = Enum.Font.GothamBold
roleLabel.TextSize = 15
roleLabel.TextColor3 = Color3.fromRGB(255, 215, 120)
roleLabel.Text = "Role: Runner"
roleLabel.Parent = panel

local flashLabel = Instance.new("TextLabel")
flashLabel.Size = UDim2.fromOffset(560, 80)
flashLabel.AnchorPoint = Vector2.new(0.5, 0)
flashLabel.Position = UDim2.fromScale(0.5, 0.12)
flashLabel.BackgroundTransparency = 1
flashLabel.Font = Enum.Font.GothamBlack
flashLabel.TextScaled = true
flashLabel.TextColor3 = Color3.fromRGB(255, 220, 80)
flashLabel.Text = ""
flashLabel.Parent = screenGui

local function flash(message: string)
	flashLabel.TextTransparency = 0
	flashLabel.Text = message
	for i = 1, 25 do
		task.wait(0.04)
		flashLabel.TextTransparency = i / 25
	end
	flashLabel.Text = ""
end

hudUpdateRemote.OnClientEvent:Connect(function(payload)
	if typeof(payload) ~= "table" then
		return
	end

	if payload.type == "checkpoint" then
		local value = tonumber(payload.value) or 0
		statusLabel.Text = string.format("Checkpoint: %d", value)
		flash(string.format("Checkpoint %d reached!", value))
	elseif payload.type == "win" then
		local wins = tonumber(payload.wins) or 0
		local coins = tonumber(payload.coins) or 0
		statusLabel.Text = "Checkpoint: 0"
		flash(string.format("You reached Arby's! Wins: %d | Coins: %d", wins, coins))
	elseif payload.type == "role" then
		if payload.isRodWave then
			roleLabel.Text = "Role: Rod Wave (Tag runners)"
			roleLabel.TextColor3 = Color3.fromRGB(255, 120, 200)
			flash("You are Rod Wave this round!")
		else
			roleLabel.Text = string.format("Role: Runner | Rod Wave: %s", tostring(payload.rodWaveName or "Unknown"))
			roleLabel.TextColor3 = Color3.fromRGB(255, 215, 120)
		end
	end
end)
