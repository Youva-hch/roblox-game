-- LaunchSystem.luau  (LocalScript)
-- Gère la jauge de chargement et la physique de l'œuf côté client.
-- La validation économique reste côté serveur (RequestEggLaunch RemoteEvent).

local Players           = game:GetService("Players")
local UserInputService  = game:GetService("UserInputService")
local RunService        = game:GetService("RunService")
local TweenService      = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BrainrotConfig    = require(ReplicatedStorage.Shared.BrainrotConfig)

-- ─── Remotes ──────────────────────────────────────────────────────────────────
local Remotes           = ReplicatedStorage:WaitForChild("Remotes")
local RequestEggLaunch  = Remotes:WaitForChild("RequestEggLaunch")
local EggResult         = Remotes:WaitForChild("EggResult")

-- ─── Constantes de la jauge ───────────────────────────────────────────────────
local CHARGE_TIME        = 1.5   -- secondes pour remplir la jauge à 100 %
local MIN_POWER          = 0.15  -- puissance minimale même sans maintien
local LAUNCH_FORCE_MAX   = 120   -- studs/sec à jauge pleine
local EGG_LIFETIME       = 4     -- secondes avant destruction de l'œuf

-- ─── État local ───────────────────────────────────────────────────────────────
local isCharging  = false
local chargeStart = 0
local currentEgg  = nil :: BasePart?
local canLaunch   = true

-- ─── UI de la jauge ───────────────────────────────────────────────────────────
local player     = Players.LocalPlayer
local playerGui  = player:WaitForChild("PlayerGui")

local screenGui  = Instance.new("ScreenGui")
screenGui.Name            = "LaunchUI"
screenGui.ResetOnSpawn    = false
screenGui.IgnoreGuiInset  = true
screenGui.Parent          = playerGui

-- Cadre principal centré en bas de l'écran
local frame = Instance.new("Frame")
frame.Size              = UDim2.new(0, 320, 0, 70)
frame.Position          = UDim2.new(0.5, -160, 1, -110)
frame.BackgroundColor3  = Color3.fromRGB(20, 20, 30)
frame.BorderSizePixel   = 0
frame.Parent            = screenGui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)

-- Étiquette
local label = Instance.new("TextLabel")
label.Size              = UDim2.new(1, 0, 0, 22)
label.Position          = UDim2.new(0, 0, 0, 4)
label.BackgroundTransparency = 1
label.Text              = "MAINTENIR [ESPACE] pour charger"
label.TextColor3        = Color3.fromRGB(220, 220, 220)
label.TextSize          = 13
label.Font              = Enum.Font.GothamBold
label.Parent            = frame

-- Fond de la barre
local barBg = Instance.new("Frame")
barBg.Size             = UDim2.new(1, -20, 0, 26)
barBg.Position         = UDim2.new(0, 10, 0, 32)
barBg.BackgroundColor3 = Color3.fromRGB(40, 40, 60)
barBg.BorderSizePixel  = 0
barBg.Parent           = frame
Instance.new("UICorner", barBg).CornerRadius = UDim.new(0, 8)

-- Remplissage
local barFill = Instance.new("Frame")
barFill.Size             = UDim2.new(0, 0, 1, 0)
barFill.BackgroundColor3 = Color3.fromRGB(100, 220, 255)
barFill.BorderSizePixel  = 0
barFill.ClipsDescendants = false
barFill.Parent           = barBg
Instance.new("UICorner", barFill).CornerRadius = UDim.new(0, 8)

-- Étiquette de puissance sur la barre
local powerLabel = Instance.new("TextLabel")
powerLabel.Size                = UDim2.new(1, 0, 1, 0)
powerLabel.BackgroundTransparency = 1
powerLabel.TextColor3          = Color3.fromRGB(255, 255, 255)
powerLabel.TextSize            = 14
powerLabel.Font                = Enum.Font.GothamBold
powerLabel.Text                = "0 %"
powerLabel.Parent              = barBg

-- ─── Helpers visuels ─────────────────────────────────────────────────────────
local function getRarityColor(rarity: string): Color3
	local data = BrainrotConfig.Rarities[rarity]
	return data and data.color or Color3.fromRGB(200, 200, 200)
end

local function flashBar(color: Color3)
	local tween = TweenService:Create(barFill,
		TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 3, true),
		{ BackgroundColor3 = color }
	)
	tween:Play()
	tween.Completed:Connect(function()
		barFill.BackgroundColor3 = Color3.fromRGB(100, 220, 255)
	end)
end

-- ─── Création de l'œuf ───────────────────────────────────────────────────────
local function spawnEgg(launchPower: number)
	local char = player.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart
	if not hrp then return end

	local egg = Instance.new("Part")
	egg.Name    = "BrainrotEgg"
	egg.Shape   = Enum.PartType.Ball
	egg.Size    = Vector3.new(1.5, 1.5, 1.5)
	egg.Color   = Color3.fromRGB(255, 240, 200)
	egg.Material = Enum.Material.SmoothPlastic
	egg.CastShadow = true
	egg.Position = hrp.Position + hrp.CFrame.LookVector * 2 + Vector3.new(0, 1.5, 0)
	egg.Parent  = workspace

	-- Décoration (étoile blanche au centre)
	local decal = Instance.new("SpecialMesh")
	decal.MeshType = Enum.MeshType.Sphere
	decal.Parent   = egg

	-- Vitesse initiale proportionnelle à la puissance
	local speed = MIN_POWER * LAUNCH_FORCE_MAX + launchPower * LAUNCH_FORCE_MAX
	local direction = (hrp.CFrame.LookVector + Vector3.new(0, 0.4, 0)).Unit
	local bv = Instance.new("BodyVelocity")
	bv.Velocity    = direction * speed
	bv.MaxForce    = Vector3.new(1e5, 1e5, 1e5)
	bv.P           = 1e4
	bv.Parent      = egg

	-- Supprimer BodyVelocity après une frame pour laisser la physique prendre le relais
	task.delay(0.05, function()
		if bv and bv.Parent then bv:Destroy() end
	end)

	currentEgg = egg

	-- Destruction automatique + envoi de la position au serveur
	task.delay(EGG_LIFETIME, function()
		if egg and egg.Parent then
			local landingPos = egg.Position
			egg:Destroy()
			currentEgg = nil
			-- Envoyer la position d'atterrissage au serveur
			RequestEggLaunch:FireServer(landingPos)
		end
	end)

	-- Détection du premier contact avec le sol
	egg.Touched:Connect(function(hit)
		if hit.CanCollide and hit ~= egg and not hit:IsDescendantOf(char) then
			if currentEgg == egg then
				local landingPos = egg.Position
				currentEgg = nil
				egg:Destroy()
				RequestEggLaunch:FireServer(landingPos)
			end
		end
	end)
end

-- ─── Résultat du serveur ──────────────────────────────────────────────────────
EggResult.OnClientEvent:Connect(function(result)
	canLaunch = true

	if not result.success then
		if result.reason == "not_enough_coins" then
			label.Text = "Pas assez de coins ! (coût : " .. BrainrotConfig.EggCost .. ")"
			task.delay(2, function()
				label.Text = "MAINTENIR [ESPACE] pour charger"
			end)
		end
		return
	end

	-- Affichage du résultat
	local rarityData = BrainrotConfig.Rarities[result.rarity]
	label.Text = string.format("✨ %s obtenu ! [%s]",
		result.character.displayName,
		rarityData and rarityData.displayName or result.rarity
	)
	flashBar(getRarityColor(result.rarity))

	task.delay(3, function()
		label.Text = "MAINTENIR [ESPACE] pour charger"
	end)
end)

-- ─── Boucle de mise à jour de la jauge ───────────────────────────────────────
RunService.RenderStepped:Connect(function()
	if not isCharging then
		-- dégonflement progressif quand on relâche
		local currentScale = barFill.Size.X.Scale
		if currentScale > 0 then
			barFill.Size = UDim2.new(math.max(0, currentScale - 0.04), 0, 1, 0)
			powerLabel.Text = math.floor(barFill.Size.X.Scale * 100) .. " %"
		end
		return
	end

	local elapsed = tick() - chargeStart
	local power   = math.min(elapsed / CHARGE_TIME, 1)
	barFill.Size  = UDim2.new(power, 0, 1, 0)
	powerLabel.Text = math.floor(power * 100) .. " %"

	-- gradient couleur : bleu → vert → rouge selon puissance
	if power < 0.5 then
		barFill.BackgroundColor3 = Color3.fromRGB(
			math.floor(100 + power * 2 * 155),
			220,
			255
		)
	else
		barFill.BackgroundColor3 = Color3.fromRGB(
			255,
			math.floor(220 - (power - 0.5) * 2 * 220),
			math.floor(255 - (power - 0.5) * 2 * 255)
		)
	end
end)

-- ─── Input ────────────────────────────────────────────────────────────────────
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode ~= Enum.KeyCode.Space then return end
	if not canLaunch or isCharging or currentEgg then return end

	isCharging  = true
	chargeStart = tick()
end)

UserInputService.InputEnded:Connect(function(input, gameProcessed)
	if input.KeyCode ~= Enum.KeyCode.Space then return end
	if not isCharging then return end

	isCharging = false
	if not canLaunch or currentEgg then return end

	local elapsed = tick() - chargeStart
	local power   = math.min(elapsed / CHARGE_TIME, 1)

	canLaunch = false
	barFill.Size = UDim2.new(0, 0, 1, 0)
	powerLabel.Text = "0 %"
	spawnEgg(power)
end)
