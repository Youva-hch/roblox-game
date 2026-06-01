-- HUD.luau  (LocalScript)
-- Affiche les coins, le gain/sec et l'inventaire des brainrot du joueur.
-- Reçoit les données exclusivement du serveur via SyncCoins.

local Players           = game:GetService("Players")
local TweenService      = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BrainrotConfig    = require(ReplicatedStorage.Shared.BrainrotConfig)

local Remotes   = ReplicatedStorage:WaitForChild("Remotes")
local SyncCoins = Remotes:WaitForChild("SyncCoins")
local PlaceBrainrot  = Remotes:WaitForChild("PlaceBrainrot")
local RemoveBrainrot = Remotes:WaitForChild("RemoveBrainrot")

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ─── Helpers ─────────────────────────────────────────────────────────────────
local function formatNumber(n: number): string
	if n >= 1e9  then return string.format("%.1fB", n / 1e9)
	elseif n >= 1e6 then return string.format("%.1fM", n / 1e6)
	elseif n >= 1e3 then return string.format("%.1fK", n / 1e3)
	else return tostring(math.floor(n))
	end
end

-- ─── Construction du ScreenGui ───────────────────────────────────────────────
local screenGui = Instance.new("ScreenGui")
screenGui.Name           = "BrainrotHUD"
screenGui.ResetOnSpawn   = false
screenGui.IgnoreGuiInset = true
screenGui.Parent         = playerGui

-- ── Panneau coins (haut-gauche) ──────────────────────────────────────────────
local coinPanel = Instance.new("Frame")
coinPanel.Name             = "CoinPanel"
coinPanel.Size             = UDim2.new(0, 240, 0, 70)
coinPanel.Position         = UDim2.new(0, 16, 0, 16)
coinPanel.BackgroundColor3 = Color3.fromRGB(15, 15, 25)
coinPanel.BorderSizePixel  = 0
coinPanel.Parent           = screenGui
Instance.new("UICorner", coinPanel).CornerRadius = UDim.new(0, 14)

-- icône monnaie
local coinIcon = Instance.new("TextLabel")
coinIcon.Size                = UDim2.new(0, 40, 1, 0)
coinIcon.Position            = UDim2.new(0, 8, 0, 0)
coinIcon.BackgroundTransparency = 1
coinIcon.Text                = "🪙"
coinIcon.TextSize            = 28
coinIcon.Font                = Enum.Font.GothamBold
coinIcon.Parent              = coinPanel

-- valeur des coins
local coinLabel = Instance.new("TextLabel")
coinLabel.Name               = "CoinLabel"
coinLabel.Size               = UDim2.new(1, -56, 0, 36)
coinLabel.Position           = UDim2.new(0, 48, 0, 4)
coinLabel.BackgroundTransparency = 1
coinLabel.TextXAlignment     = Enum.TextXAlignment.Left
coinLabel.Text               = "0"
coinLabel.TextColor3         = Color3.fromRGB(255, 215, 0)
coinLabel.TextSize           = 26
coinLabel.Font               = Enum.Font.GothamBold
coinLabel.Parent             = coinPanel

-- gain/sec
local cpsLabel = Instance.new("TextLabel")
cpsLabel.Name                = "CpsLabel"
cpsLabel.Size                = UDim2.new(1, -56, 0, 22)
cpsLabel.Position            = UDim2.new(0, 48, 0, 40)
cpsLabel.BackgroundTransparency = 1
cpsLabel.TextXAlignment      = Enum.TextXAlignment.Left
cpsLabel.Text                = "+0 /sec"
cpsLabel.TextColor3          = Color3.fromRGB(160, 230, 160)
cpsLabel.TextSize            = 14
cpsLabel.Font                = Enum.Font.Gotham
cpsLabel.Parent              = coinPanel

-- ── Panneau inventaire (droite) ───────────────────────────────────────────────
local invPanel = Instance.new("Frame")
invPanel.Name             = "InventoryPanel"
invPanel.Size             = UDim2.new(0, 260, 0.55, 0)
invPanel.Position         = UDim2.new(1, -276, 0.5, -20)
invPanel.BackgroundColor3 = Color3.fromRGB(15, 15, 25)
invPanel.BorderSizePixel  = 0
invPanel.Parent           = screenGui
Instance.new("UICorner", invPanel).CornerRadius = UDim.new(0, 14)

local invTitle = Instance.new("TextLabel")
invTitle.Size                = UDim2.new(1, 0, 0, 32)
invTitle.BackgroundTransparency = 1
invTitle.Text                = "Inventaire"
invTitle.TextColor3          = Color3.fromRGB(220, 220, 220)
invTitle.TextSize             = 16
invTitle.Font                = Enum.Font.GothamBold
invTitle.Parent              = invPanel

local scrollFrame = Instance.new("ScrollingFrame")
scrollFrame.Size             = UDim2.new(1, -12, 1, -36)
scrollFrame.Position         = UDim2.new(0, 6, 0, 34)
scrollFrame.BackgroundTransparency = 1
scrollFrame.ScrollBarThickness = 4
scrollFrame.CanvasSize       = UDim2.new(0, 0, 0, 0)
scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
scrollFrame.Parent           = invPanel

local listLayout = Instance.new("UIListLayout")
listLayout.Padding     = UDim.new(0, 4)
listLayout.SortOrder   = Enum.SortOrder.LayoutOrder
listLayout.Parent      = scrollFrame

-- ── Slots de placement (bas-centre) ──────────────────────────────────────────
local SLOT_COUNT = 6

local slotFrame = Instance.new("Frame")
slotFrame.Name             = "SlotFrame"
slotFrame.Size             = UDim2.new(0, SLOT_COUNT * 72, 0, 80)
slotFrame.Position         = UDim2.new(0.5, -(SLOT_COUNT * 72) / 2, 1, -100)
slotFrame.BackgroundTransparency = 1
slotFrame.Parent           = screenGui

local slotButtons: { Frame } = {}

for i = 1, SLOT_COUNT do
	local slot = Instance.new("Frame")
	slot.Name             = "Slot_" .. i
	slot.Size             = UDim2.new(0, 66, 0, 66)
	slot.Position         = UDim2.new(0, (i - 1) * 72, 0, 7)
	slot.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
	slot.BorderSizePixel  = 0
	slot.Parent           = slotFrame
	Instance.new("UICorner", slot).CornerRadius = UDim.new(0, 10)

	local slotLabel = Instance.new("TextLabel")
	slotLabel.Name               = "SlotLabel"
	slotLabel.Size               = UDim2.new(1, 0, 1, 0)
	slotLabel.BackgroundTransparency = 1
	slotLabel.Text               = tostring(i)
	slotLabel.TextColor3         = Color3.fromRGB(100, 100, 120)
	slotLabel.TextSize           = 20
	slotLabel.Font               = Enum.Font.GothamBold
	slotLabel.Parent             = slot

	-- Bouton de retrait (×) caché par défaut
	local removeBtn = Instance.new("TextButton")
	removeBtn.Name               = "RemoveBtn"
	removeBtn.Size               = UDim2.new(0, 18, 0, 18)
	removeBtn.Position           = UDim2.new(1, -20, 0, 2)
	removeBtn.BackgroundColor3   = Color3.fromRGB(200, 50, 50)
	removeBtn.BorderSizePixel    = 0
	removeBtn.Text               = "×"
	removeBtn.TextColor3         = Color3.new(1, 1, 1)
	removeBtn.TextSize           = 14
	removeBtn.Font               = Enum.Font.GothamBold
	removeBtn.Visible            = false
	removeBtn.Parent             = slot
	Instance.new("UICorner", removeBtn).CornerRadius = UDim.new(0, 4)

	removeBtn.MouseButton1Click:Connect(function()
		RemoveBrainrot:FireServer(i)
	end)

	slotButtons[i] = slot
end

-- ─── État local du HUD ───────────────────────────────────────────────────────
local currentInventory: { string } = {}
local currentPlaced: { [number]: string } = {}
local selectedCharId: string? = nil  -- brainrot sélectionné dans l'inventaire

-- ─── Mise à jour des slots visuels ───────────────────────────────────────────
local function updateSlots(placedSlots: { [number]: string })
	for i = 1, SLOT_COUNT do
		local slot      = slotButtons[i]
		local label     = slot:FindFirstChild("SlotLabel") :: TextLabel
		local removeBtn = slot:FindFirstChild("RemoveBtn") :: TextButton
		local charId    = placedSlots[i]

		if charId then
			local char       = BrainrotConfig.GetCharacterById(charId)
			local rarityData = char and BrainrotConfig.Rarities[char.rarity]
			label.Text       = char and char.displayName:sub(1, 8) or charId
			label.TextSize   = 11
			slot.BackgroundColor3 = rarityData and rarityData.color
				or Color3.fromRGB(80, 80, 100)
			removeBtn.Visible = true
		else
			label.Text              = tostring(i)
			label.TextSize          = 20
			slot.BackgroundColor3   = Color3.fromRGB(30, 30, 45)
			removeBtn.Visible       = false
		end
	end
end

-- ─── Mise à jour de l'inventaire ─────────────────────────────────────────────
local function buildInventoryRow(charId: string, index: number): Frame
	local char       = BrainrotConfig.GetCharacterById(charId)
	local rarityData = char and BrainrotConfig.Rarities[char.rarity]

	local row = Instance.new("Frame")
	row.Name             = "Row_" .. index
	row.Size             = UDim2.new(1, 0, 0, 44)
	row.BackgroundColor3 = Color3.fromRGB(25, 25, 40)
	row.BorderSizePixel  = 0
	row.LayoutOrder      = index
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

	-- Bande de couleur de rareté
	local stripe = Instance.new("Frame")
	stripe.Size             = UDim2.new(0, 5, 1, 0)
	stripe.BackgroundColor3 = rarityData and rarityData.color or Color3.fromRGB(150, 150, 150)
	stripe.BorderSizePixel  = 0
	stripe.Parent           = row
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(0, 8)
	sc.Parent = stripe

	-- Nom du personnage
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size               = UDim2.new(0.65, -10, 1, 0)
	nameLabel.Position           = UDim2.new(0, 14, 0, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.TextXAlignment     = Enum.TextXAlignment.Left
	nameLabel.Text               = char and char.displayName or charId
	nameLabel.TextColor3         = Color3.fromRGB(230, 230, 230)
	nameLabel.TextSize           = 13
	nameLabel.Font               = Enum.Font.Gotham
	nameLabel.Parent             = row

	-- CPS
	local cpsText = Instance.new("TextLabel")
	cpsText.Size               = UDim2.new(0.35, 0, 1, 0)
	cpsText.Position           = UDim2.new(0.65, 0, 0, 0)
	cpsText.BackgroundTransparency = 1
	cpsText.TextXAlignment     = Enum.TextXAlignment.Right
	cpsText.Text               = "+" .. formatNumber(BrainrotConfig.GetCoinsPerSec(charId)) .. "/s"
	cpsText.TextColor3         = Color3.fromRGB(160, 230, 160)
	cpsText.TextSize           = 12
	cpsText.Font               = Enum.Font.Gotham
	cpsText.Parent             = row

	-- Bouton "Placer"
	local placeBtn = Instance.new("TextButton")
	placeBtn.Size              = UDim2.new(0, 52, 0, 26)
	placeBtn.Position          = UDim2.new(1, -60, 0.5, -13)
	placeBtn.BackgroundColor3  = Color3.fromRGB(70, 170, 100)
	placeBtn.BorderSizePixel   = 0
	placeBtn.Text              = "Placer"
	placeBtn.TextColor3        = Color3.new(1, 1, 1)
	placeBtn.TextSize          = 12
	placeBtn.Font              = Enum.Font.GothamBold
	placeBtn.Parent            = row
	Instance.new("UICorner", placeBtn).CornerRadius = UDim.new(0, 6)

	placeBtn.MouseButton1Click:Connect(function()
		-- Trouve le premier slot libre et y place le brainrot
		for slotIdx = 1, SLOT_COUNT do
			if not currentPlaced[slotIdx] then
				PlaceBrainrot:FireServer(slotIdx, charId)
				return
			end
		end
		-- tous les slots sont occupés — feedback visuel
		TweenService:Create(placeBtn,
			TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 3, true),
			{ BackgroundColor3 = Color3.fromRGB(200, 80, 80) }
		):Play()
	end)

	return row
end

local function updateInventory(inventory: { string })
	-- vider
	for _, child in ipairs(scrollFrame:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end

	-- regrouper par identifiant (afficher le nombre possédé)
	local counts: { [string]: number } = {}
	for _, id in ipairs(inventory) do
		counts[id] = (counts[id] or 0) + 1
	end

	local rowIndex = 0
	for charId, count in pairs(counts) do
		rowIndex += 1
		local row = buildInventoryRow(charId, rowIndex)
		-- afficher le nombre si > 1
		if count > 1 then
			local badge = Instance.new("TextLabel")
			badge.Size               = UDim2.new(0, 22, 0, 22)
			badge.Position           = UDim2.new(0, -4, 0, -4)
			badge.BackgroundColor3   = Color3.fromRGB(255, 100, 50)
			badge.BorderSizePixel    = 0
			badge.Text               = "×" .. count
			badge.TextColor3         = Color3.new(1, 1, 1)
			badge.TextSize           = 11
			badge.Font               = Enum.Font.GothamBold
			badge.ZIndex             = 5
			badge.Parent             = row
			Instance.new("UICorner", badge).CornerRadius = UDim.new(0, 4)
		end
		row.Parent = scrollFrame
	end

	if rowIndex == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size               = UDim2.new(1, 0, 0, 36)
		empty.BackgroundTransparency = 1
		empty.Text               = "Aucun brainrot — lancez un œuf !"
		empty.TextColor3         = Color3.fromRGB(120, 120, 140)
		empty.TextSize           = 13
		empty.Font               = Enum.Font.Gotham
		empty.Parent             = scrollFrame
	end
end

-- ─── Réception des données serveur ───────────────────────────────────────────
SyncCoins.OnClientEvent:Connect(function(data)
	-- Coins
	coinLabel.Text = formatNumber(data.coins)
	cpsLabel.Text  = "+" .. formatNumber(data.cps) .. " /sec"

	-- Animation pulse sur le label coins si gain
	TweenService:Create(coinLabel,
		TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ TextTransparency = 0 }
	):Play()

	-- Inventaire + slots
	currentInventory = data.inventory or {}
	currentPlaced    = data.placedSlots or {}

	updateInventory(currentInventory)
	updateSlots(currentPlaced)
end)
