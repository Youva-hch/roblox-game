-- CoinService.luau  (ServerScript)
-- Génération passive de coins, sauvegarde DataStore, validation des achats.
-- Toute mutation de l'économie passe par ce module — jamais côté client.

local Players         = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RunService      = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BrainrotConfig  = require(ReplicatedStorage.Shared.BrainrotConfig)

-- ─── DataStore ───────────────────────────────────────────────────────────────
local DataStore = DataStoreService:GetDataStore("BrainrotIdle_v1")

-- ─── RemoteEvents ─────────────────────────────────────────────────────────────
-- Créés par init.server.luau avant tout require — on se contente de les récupérer.
local Remotes          = ReplicatedStorage:WaitForChild("Remotes")
local SyncCoins: RemoteEvent        = Remotes:WaitForChild("SyncCoins")
local RequestEggLaunch: RemoteEvent = Remotes:WaitForChild("RequestEggLaunch")
local EggResult: RemoteEvent        = Remotes:WaitForChild("EggResult")
local PlaceBrainrot: RemoteEvent    = Remotes:WaitForChild("PlaceBrainrot")
local RemoveBrainrot: RemoteEvent   = Remotes:WaitForChild("RemoveBrainrot")

-- ─── État par joueur ──────────────────────────────────────────────────────────
type PlayerData = {
	coins        : number,
	inventory    : { string },   -- liste d'ids de brainrot possédés
	placedSlots  : { [number]: string }, -- slotIndex → characterId
	lastSave     : number,
}

local playerData: { [Player]: PlayerData } = {}

local DEFAULT_DATA: PlayerData = {
	coins       = 100,
	inventory   = {},
	placedSlots = {},
	lastSave    = 0,
}

-- ─── DataStore helpers ────────────────────────────────────────────────────────
local SAVE_INTERVAL = 60 -- secondes entre sauvegardes automatiques

local function deepCopy(t)
	if type(t) ~= "table" then return t end
	local copy = {}
	for k, v in pairs(t) do copy[k] = deepCopy(v) end
	return copy
end

local function loadData(player: Player): PlayerData
	local success, result = pcall(function()
		return DataStore:GetAsync("player_" .. player.UserId)
	end)
	if success and result then
		-- fusion avec DEFAULT_DATA pour gérer les nouvelles clés
		local data = deepCopy(DEFAULT_DATA)
		for k, v in pairs(result) do data[k] = v end
		return data
	end
	return deepCopy(DEFAULT_DATA)
end

local function saveData(player: Player)
	local data = playerData[player]
	if not data then return end
	local payload = {
		coins       = data.coins,
		inventory   = data.inventory,
		placedSlots = data.placedSlots,
	}
	pcall(function()
		DataStore:SetAsync("player_" .. player.UserId, payload)
	end)
end

-- ─── Coins/sec calculés depuis les slots ─────────────────────────────────────
local function calcCoinsPerSec(data: PlayerData): number
	local total = 0
	for _, charId in pairs(data.placedSlots) do
		total += BrainrotConfig.GetCoinsPerSec(charId)
	end
	return total
end

-- ─── Sync client ─────────────────────────────────────────────────────────────
local function syncPlayer(player: Player)
	local data = playerData[player]
	if not data then return end
	SyncCoins:FireClient(player, {
		coins      = data.coins,
		cps        = calcCoinsPerSec(data),
		inventory  = data.inventory,
		placedSlots = data.placedSlots,
	})
end

-- ─── Connexion joueurs ────────────────────────────────────────────────────────
Players.PlayerAdded:Connect(function(player)
	local data = loadData(player)
	playerData[player] = data
	syncPlayer(player)
end)

Players.PlayerRemoving:Connect(function(player)
	saveData(player)
	playerData[player] = nil
end)

-- rattraper les joueurs déjà connectés (rechargement du script en studio)
for _, player in ipairs(Players:GetPlayers()) do
	if not playerData[player] then
		playerData[player] = loadData(player)
		syncPlayer(player)
	end
end

-- ─── Tick passif (génération de coins) ───────────────────────────────────────
local TICK_RATE    = 1   -- secondes entre chaque tick de génération
local lastTick     = 0
local lastAutoSave = 0

RunService.Heartbeat:Connect(function()
	local now = tick()

	if now - lastTick >= TICK_RATE then
		lastTick = now
		for player, data in pairs(playerData) do
			local cps = calcCoinsPerSec(data)
			if cps > 0 then
				data.coins += cps * TICK_RATE
				syncPlayer(player)
			end
		end
	end

	if now - lastAutoSave >= SAVE_INTERVAL then
		lastAutoSave = now
		for player in pairs(playerData) do
			saveData(player)
		end
	end
end)

-- ─── Lancer d'œuf ─────────────────────────────────────────────────────────────
-- Le client envoie la position d'atterrissage ; le serveur calcule la rareté.
RequestEggLaunch.OnServerEvent:Connect(function(player: Player, landingPosition: Vector3)
	local data = playerData[player]
	if not data then return end

	-- Vérification du coût
	if data.coins < BrainrotConfig.EggCost then
		EggResult:FireClient(player, { success = false, reason = "not_enough_coins" })
		return
	end

	-- Validation : la position doit être un Vector3 réel
	if typeof(landingPosition) ~= "Vector3" then
		EggResult:FireClient(player, { success = false, reason = "invalid_position" })
		return
	end

	-- Calcul de la distance au centre
	local center   = BrainrotConfig.TargetCenter
	local distance = (Vector3.new(landingPosition.X, 0, landingPosition.Z)
		- Vector3.new(center.X, 0, center.Z)).Magnitude

	local rarity    = BrainrotConfig.GetRarityFromDistance(distance)
	local character = BrainrotConfig.PickRandomCharacter(rarity)

	if not character then
		EggResult:FireClient(player, { success = false, reason = "no_character" })
		return
	end

	-- Déduire le coût et ajouter au inventaire
	data.coins -= BrainrotConfig.EggCost
	table.insert(data.inventory, character.id)

	syncPlayer(player)
	EggResult:FireClient(player, {
		success   = true,
		rarity    = rarity,
		character = character,
		distance  = distance,
	})
end)

-- ─── Placement / retrait de brainrot ─────────────────────────────────────────
PlaceBrainrot.OnServerEvent:Connect(function(player: Player, slotIndex: number, characterId: string)
	local data = playerData[player]
	if not data then return end

	-- Vérifier que le joueur possède ce brainrot
	local found = false
	for i, id in ipairs(data.inventory) do
		if id == characterId then
			found = true
			-- retirer de l'inventaire (un exemplaire)
			table.remove(data.inventory, i)
			break
		end
	end
	if not found then return end

	-- Si un brainrot est déjà sur ce slot, le remettre dans l'inventaire
	if data.placedSlots[slotIndex] then
		table.insert(data.inventory, data.placedSlots[slotIndex])
	end

	data.placedSlots[slotIndex] = characterId
	syncPlayer(player)
end)

RemoveBrainrot.OnServerEvent:Connect(function(player: Player, slotIndex: number)
	local data = playerData[player]
	if not data then return end

	local charId = data.placedSlots[slotIndex]
	if not charId then return end

	data.placedSlots[slotIndex] = nil
	table.insert(data.inventory, charId)
	syncPlayer(player)
end)

-- ─── Fermeture serveur ────────────────────────────────────────────────────────
game:BindToClose(function()
	for player in pairs(playerData) do
		saveData(player)
	end
end)
