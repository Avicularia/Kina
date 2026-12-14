-- Kina 2.5.40: companion pets (Taylor, Dec 13: "a tab under farms that is for pet farms").
-- Item ids and names are from the game itself (Taylor's own Kina data); sources from the
-- LFCarry Forever pet guide (Nov 14, 2026). Classic vendor prices where Forever's aren't
-- published (marked classic = true). A pet whose Forever source nobody has published yet is
-- src = "unknown": it's listed, and learning it still counts.
--  item  = the pet's item (what you learn it from); pet = the companion's name
--  src   = vendor / drop / craft / unknown; mult = track XP multiplier (100 XP x mult)
--  npc   = the companion's creature id (its model); faction = A / H (vendor pets)
--  price = copper at the vendor; chance = drop chance %; mob, lvl = who drops it
local _, C = ...
C.Data = C.Data or {}
C.Data.pets = {
  -- vendors (x1; harder to reach: x2)
  { item = 8485, pet = "Bombay Cat", src = "vendor", mult = 1, npc = 7385, faction = "A", price = 4000, classic = true,
    who = "Donni Anthania", zone = "Elwynn Forest", where = "the cottage east of Goldshire", way = { 1429, 44.2, 53.4 } },
  { item = 8486, pet = "Cornish Rex Cat", src = "vendor", mult = 1, npc = 7384, faction = "A", price = 4000, classic = true,
    who = "Donni Anthania", zone = "Elwynn Forest", where = "the cottage east of Goldshire", way = { 1429, 44.2, 53.4 } },
  { item = 8487, pet = "Orange Tabby Cat", src = "vendor", mult = 1, npc = 7382, faction = "A", price = 4000, classic = true,
    who = "Donni Anthania", zone = "Elwynn Forest", where = "the cottage east of Goldshire", way = { 1429, 44.2, 53.4 } },
  { item = 8488, pet = "Silver Tabby Cat", src = "vendor", mult = 1, npc = 7381, faction = "A", price = 4000, classic = true,
    who = "Donni Anthania", zone = "Elwynn Forest", where = "the cottage east of Goldshire", way = { 1429, 44.2, 53.4 } },
  { item = 8489, pet = "White Kitten", src = "vendor", mult = 2, npc = 7386, faction = "A", price = 6000, classic = true,
    who = "Lil Timmy", zone = "Stormwind City", where = "walks the canals; not always there" },
  { item = 8500, pet = "Great Horned Owl", src = "vendor", mult = 1, npc = 7553, faction = "A", price = 5000, classic = true,
    who = "Shylenai", zone = "Darnassus", where = "by the city entrance" },
  { item = 8501, pet = "Hawk Owl", src = "vendor", mult = 1, npc = 7555, faction = "A", price = 5000, classic = true,
    who = "Shylenai", zone = "Darnassus", where = "by the city entrance" },
  { item = 8497, pet = "Snowshoe Rabbit", src = "vendor", mult = 1, npc = 7560, faction = "A", price = 2000, classic = true,
    who = "Yarlyn Amberstill", zone = "Dun Morogh", where = "Amberstill Ranch" },
  { item = 10360, pet = "Black Kingsnake", src = "vendor", mult = 1, npc = 7565, faction = "H", price = 5000, classic = true,
    who = "Xan'tish", zone = "Orgrimmar", where = "Valley of Spirits", way = { 1454, 37.8, 74.4 } },
  { item = 10361, pet = "Brown Snake", src = "vendor", mult = 1, npc = 7562, faction = "H", price = 5000, classic = true,
    who = "Xan'tish", zone = "Orgrimmar", where = "Valley of Spirits", way = { 1454, 37.8, 74.4 } },
  { item = 10392, pet = "Crimson Snake", src = "vendor", mult = 1, npc = 7567, faction = "H", price = 5000, classic = true,
    who = "Xan'tish", zone = "Orgrimmar", where = "Valley of Spirits", way = { 1454, 37.8, 74.4 } },
  { item = 277508, pet = "Prairie Wolf Pup", src = "vendor", mult = 1, faction = "H", price = 6000,
    who = "Mayhoa Skyhoof", zone = "Orgrimmar", where = "the streets and the Valley of Honor" },
  { item = 10394, pet = "Prairie Dog", src = "vendor", mult = 1, npc = 14421, faction = "H", price = 5000, classic = true,
    who = "Halpa", zone = "Thunder Bluff", where = "on the upper rises", way = { 1456, 62.2, 58.4 } },
  { item = 10393, pet = "Cockroach", src = "vendor", mult = 1, npc = 7395, faction = "H", price = 5000, classic = true,
    who = "Jeremiah Payson", zone = "Undercity", where = "the Trade Quarter, by the bank stairs", way = { 1458, 67.6, 44.0 } },
  { item = 8496, pet = "Cockatiel", src = "vendor", mult = 1, npc = 7390, price = 4000, classic = true,
    who = "Narkk", zone = "Stranglethorn Vale", where = "Booty Bay", way = { 1434, 28.2, 74.6 } },
  { item = 8495, pet = "Senegal", src = "vendor", mult = 1, npc = 7389, price = 4000, classic = true,
    who = "Narkk", zone = "Stranglethorn Vale", where = "Booty Bay", way = { 1434, 28.2, 74.6 } },
  { item = 11023, pet = "Ancona Chicken", src = "vendor", mult = 1, npc = 7394, price = 10000, classic = true,
    who = "Magus Tirth", zone = "Thousand Needles", where = "the Shimmering Flats raceway" },
  { item = 11026, pet = "Tree Frog", src = "vendor", mult = 2, npc = 7549, price = 10000, classic = true,
    who = "Flik", zone = "Darkmoon Faire", where = "runs around the Faire grounds" },
  { item = 11027, pet = "Wood Frog", src = "vendor", mult = 2, npc = 7550, price = 10000, classic = true,
    who = "Flik", zone = "Darkmoon Faire", where = "runs around the Faire grounds; small stock" },
  -- crafts (Engineering)
  { item = 4401, pet = "Mechanical Squirrel", src = "craft", mult = 2, npc = 2671, skill = 75,
    who = "Engineering 75", zone = "Schematic: Mechanical Squirrel", where = "the schematic is a world drop" },
  { item = 11826, pet = "Lil' Smoky", src = "craft", mult = 3, npc = 9657, skill = 205,
    who = "Engineering 205", zone = "Schematic: Lil' Smoky", where = "" },
  { item = 11825, pet = "Pet Bombling", src = "craft", mult = 3, npc = 9656, skill = 205,
    who = "Engineering 205", zone = "Schematic: Pet Bombling", where = "" },
  -- drops (rate from the guide)
  { item = 8490, pet = "Siamese Cat", src = "drop", mult = 4, npc = 7380, chance = 4.80,
    mob = "Cookie", lvl = "20, elite", zone = "The Deadmines", where = "Cookie, on the ship" },
  { item = 8492, pet = "Green Wing Macaw", src = "drop", mult = 5, npc = 7387, chance = 1.37,
    mob = "Defias Pirate", lvl = "19-20, elite", zone = "The Deadmines", where = "the pirates on the ship in Ironclad Cove" },
  { item = 11474, pet = "Sprite Darter Hatchling", src = "drop", mult = 4, npc = 9662, chance = 2.71,
    mob = "Sprite Darter", lvl = "43-45", zone = "Feralas", where = "the western shores" },
  { item = 11903, pet = "Corrupted Kitten", src = "drop", mult = 6, chance = 1.26,
    mob = "Ashen Acolyte", lvl = "56-57", zone = "Mount Hyjal", where = "" },
  { item = 8498, pet = "Tiny Emerald Whelpling", src = "drop", mult = 10, npc = 7545, chance = 0.13,
    mob = "Dreaming Whelp", lvl = "35-36", zone = "Swamp of Sorrows", where = "" },
  -- in the game, but nobody has published where they come from on Forever yet
  { item = 8491, pet = "Black Tabby Cat", src = "unknown", mult = 8, npc = 7383, hint = "a rare drop in Hillsbrad in the original game" },
  { item = 8494, pet = "Hyacinth Macaw", src = "unknown", mult = 12, npc = 7391, hint = "a very rare drop from Stranglethorn pirates in the original game" },
  { item = 10822, pet = "Dark Whelpling", src = "unknown", mult = 8, npc = 7543, hint = "a rare drop from black whelps in the original game" },
  { item = 8499, pet = "Tiny Crimson Whelpling", src = "unknown", mult = 8, npc = 7544, hint = "a rare drop from Wetlands whelps in the original game" },
  { item = 268503, pet = "Tiny Azure Whelpling", src = "unknown", mult = 3 },
  { item = 280803, pet = "Eagle Owl", src = "unknown", mult = 3 },
  { item = 280697, pet = "Plagued Cockroach", src = "unknown", mult = 3 },
  { item = 280699, pet = "Undercity Cockroach", src = "unknown", mult = 3 },
  { item = 280797, pet = "Arctic Rabbit", src = "unknown", mult = 3 },
  { item = 280801, pet = "Brown Rabbit", src = "unknown", mult = 3 },
}
