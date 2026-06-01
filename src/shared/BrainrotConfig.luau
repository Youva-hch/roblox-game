-- BrainrotConfig.luau
-- Catalogue centralisé de tous les brainrot, raretés et zones d'atterrissage.
-- Toute logique économique lit ce module — ne jamais hardcoder les valeurs ailleurs.

local BrainrotConfig = {}

-- ─── Raretés ────────────────────────────────────────────────────────────────
-- weight  : probabilité relative dans la pool de tirage (total = 100)
-- color   : couleur BrickColor pour les indicateurs UI / zones
-- coinsPerSec : multiplicateur de base de la génération passive

BrainrotConfig.Rarities = {
	Common = {
		displayName  = "Commun",
		weight       = 55,
		coinsPerSec  = 1,
		color        = Color3.fromRGB(180, 180, 180),
	},
	Rare = {
		displayName  = "Rare",
		weight       = 28,
		coinsPerSec  = 5,
		color        = Color3.fromRGB(80, 140, 255),
	},
	Epic = {
		displayName  = "Épique",
		weight       = 13,
		coinsPerSec  = 20,
		color        = Color3.fromRGB(170, 80, 255),
	},
	Legendary = {
		displayName  = "Légendaire",
		weight       = 4,
		coinsPerSec  = 75,
		color        = Color3.fromRGB(255, 200, 0),
	},
}

-- ─── Personnages ─────────────────────────────────────────────────────────────
-- id          : clé unique utilisée dans DataStore et RemoteEvents
-- rarity      : doit correspondre à une clé de BrainrotConfig.Rarities
-- multiplier  : modificateur personnel × coinsPerSec de sa rareté
-- imageId     : AssetId Roblox (décoration UI)

BrainrotConfig.Characters = {
	-- ── Communs ──────────────────────────────────────────────────────────
	{
		id          = "tralalero_tralala",
		displayName = "Tralalero Tralala",
		rarity      = "Common",
		multiplier  = 1.0,
		imageId     = "rbxassetid://0",
	},
	{
		id          = "brr_brr_patapim",
		displayName = "Brr Brr Patapim",
		rarity      = "Common",
		multiplier  = 1.1,
		imageId     = "rbxassetid://0",
	},
	{
		id          = "chimpanzini_bananini",
		displayName = "Chimpanzini Bananini",
		rarity      = "Common",
		multiplier  = 1.2,
		imageId     = "rbxassetid://0",
	},
	{
		id          = "glorbo_fruttodrillo",
		displayName = "Glorbo Fruttodrillo",
		rarity      = "Common",
		multiplier  = 1.0,
		imageId     = "rbxassetid://0",
	},
	{
		id          = "frigo_camello",
		displayName = "Frigo Camello",
		rarity      = "Common",
		multiplier  = 1.15,
		imageId     = "rbxassetid://0",
	},

	-- ── Rares ────────────────────────────────────────────────────────────
	{
		id          = "bombardiro_crocodilo",
		displayName = "Bombardiro Crocodilo",
		rarity      = "Rare",
		multiplier  = 1.0,
		imageId     = "rbxassetid://0",
	},
	{
		id          = "cappuccino_assassino",
		displayName = "Cappuccino Assassino",
		rarity      = "Rare",
		multiplier  = 1.2,
		imageId     = "rbxassetid://0",
	},
	{
		id          = "lirili_larila",
		displayName = "Lirili Larila",
		rarity      = "Rare",
		multiplier  = 1.3,
		imageId     = "rbxassetid://0",
	},
	{
		id          = "tung_tung_sahur",
		displayName = "Tung Tung Tung Sahur",
		rarity      = "Rare",
		multiplier  = 1.1,
		imageId     = "rbxassetid://0",
	},

	-- ── Épiques ──────────────────────────────────────────────────────────
	{
		id          = "skibidi_toilet",
		displayName = "Skibidi Toilet",
		rarity      = "Epic",
		multiplier  = 1.0,
		imageId     = "rbxassetid://0",
	},
	{
		id          = "bobritto_bandito",
		displayName = "Bobritto Bandito",
		rarity      = "Epic",
		multiplier  = 1.4,
		imageId     = "rbxassetid://0",
	},
	{
		id          = "trippi_troppi",
		displayName = "Trippi Troppi",
		rarity      = "Epic",
		multiplier  = 1.5,
		imageId     = "rbxassetid://0",
	},

	-- ── Légendaires ──────────────────────────────────────────────────────
	{
		id          = "il_cacto_magnifico",
		displayName = "Il Cacto Magnifico",
		rarity      = "Legendary",
		multiplier  = 1.0,
		imageId     = "rbxassetid://0",
	},
	{
		id          = "grande_crocodilo_divino",
		displayName = "Grande Crocodilo Divino",
		rarity      = "Legendary",
		multiplier  = 1.6,
		imageId     = "rbxassetid://0",
	},
}

-- ─── Zones d'atterrissage de l'œuf ───────────────────────────────────────────
-- Chaque zone est un cylindre centré sur le point d'impact.
-- innerRadius = 0 signifie le centre exact (Legendary).
-- Les zones sont évaluées de la plus petite à la plus grande.
-- Le serveur compare la distance au centre de la map pour valider.

BrainrotConfig.LandingZones = {
	{ rarity = "Legendary", innerRadius = 0,  outerRadius = 4  },
	{ rarity = "Epic",      innerRadius = 4,  outerRadius = 12 },
	{ rarity = "Rare",      innerRadius = 12, outerRadius = 25 },
	{ rarity = "Common",    innerRadius = 25, outerRadius = 60 },
}

-- Centre de la cible sur la map (à ajuster selon le Workspace Studio)
BrainrotConfig.TargetCenter = Vector3.new(0, 0, 0)

-- Coût en coins pour lancer un œuf
BrainrotConfig.EggCost = 50

-- ─── Helpers ──────────────────────────────────────────────────────────────────

-- Retourne la config d'un personnage par son id, ou nil.
function BrainrotConfig.GetCharacterById(id: string)
	for _, char in ipairs(BrainrotConfig.Characters) do
		if char.id == id then
			return char
		end
	end
	return nil
end

-- Retourne le coinsPerSec réel d'un personnage placé.
function BrainrotConfig.GetCoinsPerSec(characterId: string): number
	local char = BrainrotConfig.GetCharacterById(characterId)
	if not char then return 0 end
	local rarityData = BrainrotConfig.Rarities[char.rarity]
	if not rarityData then return 0 end
	return rarityData.coinsPerSec * char.multiplier
end

-- Détermine la rareté à partir de la distance au centre de la cible.
function BrainrotConfig.GetRarityFromDistance(distance: number): string
	for _, zone in ipairs(BrainrotConfig.LandingZones) do
		if distance >= zone.innerRadius and distance < zone.outerRadius then
			return zone.rarity
		end
	end
	return "Common"
end

-- Tire un personnage aléatoire d'une rareté donnée.
function BrainrotConfig.PickRandomCharacter(rarity: string)
	local pool = {}
	for _, char in ipairs(BrainrotConfig.Characters) do
		if char.rarity == rarity then
			table.insert(pool, char)
		end
	end
	if #pool == 0 then return nil end
	return pool[math.random(1, #pool)]
end

return BrainrotConfig
