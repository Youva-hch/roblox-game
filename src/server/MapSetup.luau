-- MapSetup.luau  (ServerScript)
-- Génère l'intégralité de la map de lancer d'œuf via code.
-- Aucun modèle externe — uniquement Parts + CylinderMesh + BillboardGui.
-- Doit être requis une seule fois au démarrage (via init.server.luau).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BrainrotConfig    = require(ReplicatedStorage.Shared.BrainrotConfig)

-- ─── Constantes de layout ─────────────────────────────────────────────────────
local CENTER        = BrainrotConfig.TargetCenter   -- Vector3(0,0,0)
local GROUND_Y      = 0        -- hauteur du sol
local DISK_HEIGHT   = 0.4      -- épaisseur des disques de zone
local LABEL_Y_ABOVE = 6        -- hauteur des labels au-dessus du sol
local SLOT_RING_R   = 70       -- rayon du cercle des 6 slots de placement
local SLOT_COUNT    = 6
local BASEPLATE_Y   = -10      -- même Y que la Baseplate par défaut de Rojo

-- ─── Dossier de rangement dans le Workspace ──────────────────────────────────
local mapFolder = Instance.new("Folder")
mapFolder.Name   = "BrainrotMap"
mapFolder.Parent = workspace

-- ─── Helper : crée un disque (cylindre aplati) ───────────────────────────────
-- diameter : diamètre total du cylindre en studs
-- color    : Color3
-- parent   : Instance parent
-- name     : nom de la Part
-- yOffset  : décalage vertical par rapport à GROUND_Y (empilement)
local function makeDisk(name: string, diameter: number, color: Color3,
	yOffset: number, parent: Instance): Part

	local part = Instance.new("Part")
	part.Name          = name
	part.Anchored      = true
	part.CanCollide    = false
	part.CastShadow    = false
	part.Size          = Vector3.new(4, DISK_HEIGHT, 4)  -- taille de base ; le mesh l'écrase
	part.Color         = color
	part.Material      = Enum.Material.SmoothPlastic
	part.Position      = Vector3.new(CENTER.X, GROUND_Y + DISK_HEIGHT / 2 + yOffset, CENTER.Z)
	part.TopSurface    = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType  = Enum.MeshType.Cylinder
	-- Scale.X = longueur du cylindre (axe X par défaut), Scale.Y/Z = diamètre
	-- On veut un disque plat : Scale.X = épaisseur (DISK_HEIGHT/4 car taille de base = 4)
	-- Scale.Y = Scale.Z = diamètre cible / 4
	mesh.Scale     = Vector3.new(DISK_HEIGHT / 4, diameter / 4, diameter / 4)
	mesh.Parent    = part

	-- Rotation de 90° sur Z pour que le cylindre soit à plat (axe vertical = Y)
	part.CFrame = CFrame.new(part.Position) * CFrame.Angles(0, 0, math.pi / 2)

	part.Parent = parent
	return part
end

-- ─── Helper : BillboardGui label au-dessus d'une position ────────────────────
local function makeLabel(text: string, color: Color3, position: Vector3, parent: Instance)
	local anchor = Instance.new("Part")
	anchor.Name          = "LabelAnchor_" .. text
	anchor.Anchored      = true
	anchor.CanCollide    = false
	anchor.CastShadow    = false
	anchor.Transparency  = 1
	anchor.Size          = Vector3.new(1, 1, 1)
	anchor.Position      = position
	anchor.Parent        = parent

	local billboard = Instance.new("BillboardGui")
	billboard.Size           = UDim2.new(0, 180, 0, 40)
	billboard.StudsOffset    = Vector3.new(0, 0, 0)
	billboard.AlwaysOnTop    = false
	billboard.LightInfluence = 0
	billboard.Parent         = anchor

	local label = Instance.new("TextLabel")
	label.Size               = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text               = text
	label.TextColor3         = color
	label.TextStrokeColor3   = Color3.new(0, 0, 0)
	label.TextStrokeTransparency = 0.4
	label.TextScaled         = true
	label.Font               = Enum.Font.GothamBold
	label.Parent             = billboard

	return anchor
end

-- ─── Helper : anneau creux (disque grande zone - disque petite zone en anneau) ─
-- On crée un seul disque plein au diamètre extérieur et on l'empile par-dessus
-- les zones plus petites. L'effet d'anneau vient de l'empilement des couches.
-- Pour un vrai anneau creux avec un seul mesh cylindrique ce n'est pas possible
-- nativement. On génère N segments de Part courbés en arc.
-- Approche choisie : disques opaques empilés du plus grand au plus petit,
-- chaque couche légèrement plus haute (yOffset) → les zones intérieures cachent
-- la zone extérieure sous elles. Simple et sans artefacts visuels.

-- ─── Construction de la map ───────────────────────────────────────────────────

-- 1. Baseplate verte ─────────────────────────────────────────────────────────
local baseplate = Instance.new("Part")
baseplate.Name          = "Baseplate"
baseplate.Anchored      = true
baseplate.Locked        = true
baseplate.Size          = Vector3.new(512, 20, 512)
baseplate.Color         = Color3.fromRGB(106, 127, 63)   -- vert herbe
baseplate.Material      = Enum.Material.Grass
baseplate.Position      = Vector3.new(CENTER.X, BASEPLATE_Y, CENTER.Z)
baseplate.TopSurface    = Enum.SurfaceType.Smooth
baseplate.BottomSurface = Enum.SurfaceType.Smooth
baseplate.Parent        = mapFolder

-- 2. Zones de rareté (disques empilés, du plus grand au plus petit) ───────────
-- L'ordre d'empilement (yOffset croissant) garantit que les zones centrales
-- apparaissent toujours au-dessus des zones extérieures.

local zones = {
	-- { rarity key dans BrainrotConfig, diamètre extérieur, couleur override }
	-- Les couleurs suivent exactement le cahier des charges du ticket.
	{ key = "Common",    diameter = 120, color = Color3.fromRGB(150, 150, 150) },
	{ key = "Rare",      diameter = 50,  color = Color3.fromRGB(30,  144, 255) },
	{ key = "Epic",      diameter = 24,  color = Color3.fromRGB(138, 43,  226) },
	{ key = "Legendary", diameter = 8,   color = Color3.fromRGB(255, 215, 0)   },
}

-- On ajoute aussi un disque blanc central (rayon < 0.5 stud) comme point exact
local zoneFolder = Instance.new("Folder")
zoneFolder.Name   = "Zones"
zoneFolder.Parent = mapFolder

for layerIndex, zone in ipairs(zones) do
	local rarityData = BrainrotConfig.Rarities[zone.key]
	local yOff       = (layerIndex - 1) * (DISK_HEIGHT + 0.02)  -- 0.02 = anti-z-fight

	makeDisk(
		"Zone_" .. zone.key,
		zone.diameter,
		zone.color,
		yOff,
		zoneFolder
	)

	-- Label positionné à mi-rayon de la zone (pour Common : 37 studs, etc.)
	local prevDiameter = layerIndex > 1 and zones[layerIndex - 1].diameter or 0
	local labelRadius  = (zone.diameter / 2 + prevDiameter / 2) / 2
	if layerIndex == 1 then
		labelRadius = zone.diameter / 2 * 0.65  -- Commun : labels à 65% du rayon max
	end

	local labelPos = Vector3.new(
		CENTER.X + labelRadius,
		GROUND_Y + LABEL_Y_ABOVE,
		CENTER.Z
	)

	makeLabel(
		(rarityData and rarityData.displayName or zone.key)
			.. "\n+" .. (rarityData and rarityData.coinsPerSec or "?") .. "/s",
		zone.color,
		labelPos,
		zoneFolder
	)
end

-- Point central (Légendaire exact) ─ petit disque blanc éclatant
do
	local bullseye = Instance.new("Part")
	bullseye.Name          = "Bullseye"
	bullseye.Anchored      = true
	bullseye.CanCollide    = false
	bullseye.CastShadow    = false
	bullseye.Size          = Vector3.new(4, DISK_HEIGHT, 4)
	bullseye.Color         = Color3.fromRGB(255, 255, 255)
	bullseye.Material      = Enum.Material.Neon
	bullseye.TopSurface    = Enum.SurfaceType.Smooth
	bullseye.BottomSurface = Enum.SurfaceType.Smooth

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Cylinder
	mesh.Scale    = Vector3.new(DISK_HEIGHT / 4, 1, 1)  -- 1 stud de diamètre
	mesh.Parent   = bullseye

	bullseye.CFrame = CFrame.new(
		CENTER.X,
		GROUND_Y + DISK_HEIGHT / 2 + #zones * (DISK_HEIGHT + 0.02),
		CENTER.Z
	) * CFrame.Angles(0, 0, math.pi / 2)

	bullseye.Parent = zoneFolder
end

-- 3. Plateforme de lancement (centre, légèrement surélevée) ───────────────────
-- Cylindre blanc opaque, CanCollide = true → le joueur peut y marcher.
do
	local platform = Instance.new("Part")
	platform.Name          = "LaunchPlatform"
	platform.Anchored      = true
	platform.CanCollide    = true
	platform.Size          = Vector3.new(4, 4, 4)
	platform.Color         = Color3.fromRGB(245, 245, 245)
	platform.Material      = Enum.Material.SmoothPlastic
	platform.TopSurface    = Enum.SurfaceType.Smooth
	platform.BottomSurface = Enum.SurfaceType.Smooth

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Cylinder
	-- Hauteur = 2 studs, diamètre = 10 studs
	mesh.Scale    = Vector3.new(2 / 4, 10 / 4, 10 / 4)
	mesh.Parent   = platform

	-- Positionnée juste au-dessus des disques de zone
	local topY = GROUND_Y + #zones * (DISK_HEIGHT + 0.02) + DISK_HEIGHT + 1
	platform.CFrame = CFrame.new(CENTER.X, topY, CENTER.Z)
		* CFrame.Angles(0, 0, math.pi / 2)

	platform.Parent = mapFolder

	-- Label indicatif au-dessus
	makeLabel(
		"🥚  Lancez ici !",
		Color3.fromRGB(255, 255, 255),
		Vector3.new(CENTER.X, topY + LABEL_Y_ABOVE, CENTER.Z),
		mapFolder
	)
end

-- 4. Slots de placement (6 cylindres noirs en cercle) ─────────────────────────
local slotFolder = Instance.new("Folder")
slotFolder.Name   = "PlacementSlots"
slotFolder.Parent = mapFolder

-- Les tags "SlotIndex" permettent au CoinService de les identifier
-- quand un brainrot y est visuellement ancré (feature future).

for i = 1, SLOT_COUNT do
	local angle  = (2 * math.pi / SLOT_COUNT) * (i - 1) - math.pi / 2
	local slotX  = CENTER.X + SLOT_RING_R * math.cos(angle)
	local slotZ  = CENTER.Z + SLOT_RING_R * math.sin(angle)
	local slotY  = GROUND_Y + 1  -- légèrement au-dessus du sol

	-- Socle du slot
	local slot = Instance.new("Part")
	slot.Name          = "Slot_" .. i
	slot.Anchored      = true
	slot.CanCollide    = true
	slot.Size          = Vector3.new(4, 4, 4)
	slot.Color         = Color3.fromRGB(20, 20, 20)
	slot.Material      = Enum.Material.SmoothPlastic
	slot.TopSurface    = Enum.SurfaceType.Smooth
	slot.BottomSurface = Enum.SurfaceType.Smooth

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Cylinder
	-- Hauteur = 1 stud, diamètre = 8 studs
	mesh.Scale    = Vector3.new(1 / 4, 8 / 4, 8 / 4)
	mesh.Parent   = slot

	slot.CFrame = CFrame.new(slotX, slotY, slotZ)
		* CFrame.Angles(0, 0, math.pi / 2)
	slot.Parent = slotFolder

	-- Numérotation du slot
	local numberPos = Vector3.new(slotX, slotY + LABEL_Y_ABOVE - 2, slotZ)
	makeLabel("Slot " .. i, Color3.fromRGB(200, 200, 200), numberPos, slotFolder)

	-- Bord lumineux (anneau Neon fin pour souligner le slot)
	local rim = Instance.new("Part")
	rim.Name          = "SlotRim_" .. i
	rim.Anchored      = true
	rim.CanCollide    = false
	rim.CastShadow    = false
	rim.Size          = Vector3.new(4, 4, 4)
	rim.Color         = Color3.fromRGB(255, 215, 0)
	rim.Material      = Enum.Material.Neon
	rim.Transparency  = 0.4
	rim.TopSurface    = Enum.SurfaceType.Smooth
	rim.BottomSurface = Enum.SurfaceType.Smooth

	local rimMesh = Instance.new("SpecialMesh")
	rimMesh.MeshType = Enum.MeshType.Cylinder
	rimMesh.Scale    = Vector3.new(0.1 / 4, 8.6 / 4, 8.6 / 4)  -- légèrement plus large
	rimMesh.Parent   = rim

	rim.CFrame = CFrame.new(slotX, slotY + 0.55, slotZ)
		* CFrame.Angles(0, 0, math.pi / 2)
	rim.Parent = slotFolder

	-- Tag CollectionService pour référencement futur par CoinService
	local tag = Instance.new("StringValue")
	tag.Name   = "SlotIndex"
	tag.Value  = tostring(i)
	tag.Parent = slot
end

-- 5. Éclairage d'ambiance (SpotLight au-dessus du centre) ─────────────────────
do
	local lampPost = Instance.new("Part")
	lampPost.Name         = "LampPost"
	lampPost.Anchored     = true
	lampPost.CanCollide   = false
	lampPost.Size         = Vector3.new(0.5, 30, 0.5)
	lampPost.Color        = Color3.fromRGB(80, 80, 80)
	lampPost.Material     = Enum.Material.Metal
	lampPost.Position     = Vector3.new(CENTER.X, GROUND_Y + 15, CENTER.Z)
	lampPost.TopSurface   = Enum.SurfaceType.Smooth
	lampPost.BottomSurface = Enum.SurfaceType.Smooth
	lampPost.Parent       = mapFolder

	local light = Instance.new("SpotLight")
	light.Face        = Enum.NormalId.Bottom
	light.Range       = 80
	light.Brightness  = 4
	light.Angle       = 90
	light.Color       = Color3.fromRGB(255, 250, 230)
	light.Shadows     = true
	light.Parent      = lampPost
end

print("[MapSetup] Map générée avec succès —", SLOT_COUNT, "slots,", #zones, "zones de rareté.")
