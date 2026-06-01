-- RemoteEvents créés en premier, de façon synchrone, avant tout require.
-- Cela garantit que les clients ne subissent jamais de yield sur WaitForChild("Remotes").
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = Instance.new("Folder")
Remotes.Name   = "Remotes"
Remotes.Parent = ReplicatedStorage

local function makeRemote(name: string, class: string)
	local r = Instance.new(class)
	r.Name   = name
	r.Parent = Remotes
end

makeRemote("SyncCoins",        "RemoteEvent")
makeRemote("RequestEggLaunch", "RemoteEvent")
makeRemote("EggResult",        "RemoteEvent")
makeRemote("PlaceBrainrot",    "RemoteEvent")
makeRemote("RemoveBrainrot",   "RemoteEvent")

-- Services chargés après, l'ordre n'a plus d'importance pour les Remotes.
local MapSetup    = require(script.MapSetup)
local CoinService = require(script.CoinService)
