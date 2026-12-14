-- Kina 2.5.40: Pets (Taylor, Dec 13): the Pets tab under Farms, the Pets track (10 levels,
-- +1% Renown each through the season's track bonus, 10 titles), and a short celebration when
-- you learn a pet. Pets count for the whole account ("accounts are bound"): a pet any of your
-- characters has learned counts once. Pets you had before this build count too (Taylor: "1.
-- yes"), bought ones count the same as farmed ones ("3, yes"), and pets nobody has published a
-- source for yet still count once you learn one ("4. yes").
local ADDON, C = ...
local PT = {}
C.Pets = PT

PT.XP_EACH = 100
-- the Pets track's titles, one a level (Taylor: "very on-theme kina/WoW titles")
PT.TITLES = { "the Critter Whisperer", "the Pocket Zookeeper", "the Cage Collector", "the Featherfriend", "the Scarlet Rose",
  "the Menagerie Warden", "the Gilded Keeper", "the Rarefinder", "Master of a Thousand Whistles", "Scarlet's Obsession" }
PT.SRC = { vendor = { "Vendor", "7fb8ff" }, craft = { "Craft", "40c040" }, drop = { "Drop", "c58cff" }, unknown = { "Unconfirmed", "9d9d9d" },
  rare = { "Rare spawn", "ff8000" }, standing = { "Earned standing", "ffd24a" }, quest = { "Quest", "ffe066" },
  market = { "Black Market", "c58cff" }, gift = { "Holiday gift", "40c0ff" }, store = { "Real-money store", "808080" } }

local function db()
  C.db.pets = C.db.pets or {}
  local p = C.db.pets
  p.owned = p.owned or {} -- [item] = when Kina first saw it learned (any character)
  p.extra = p.extra or {} -- 2.5.49: [pet name] = { t, npc, icon }: journal pets not on Kina's list
  return p
end
-- 2.5.49 (Taylor: "the pets tab only says i have 3 pets. but i have a bunch"): every pet in your
-- Pet Journal counts, not only the ones on Kina's list. Pets Kina doesn't know yet count at x3
-- (like Unconfirmed ones); the ones below are known rarities.
-- 2.5.53 (Taylor, Dec 14: "Hunt every pet down, verify with two different sources how they are
-- obtained, and then rank the scale again"): every WoW Forever pet, weighted by how it's earned.
-- Checked against the Fextralife WoW Forever wiki, wowforever.be, Zockify and wow-forever.gg.
-- Pets bought with real money are x0 (still listed); bind-on-pickup rare spawns count most by
-- far; quest pets carry the climb. A pet nobody has a source for yet counts x1.
local W = {}
local function w(mult, src, names) for _, n in ipairs(names) do W[n] = { mult = mult, src = src } end end
w(20, "rare", { "Baby Crocolisk", "Condor Hatchling", "Tallstrider Hatchling", "Minfernal", "Spawn of Grubthor", "Bitter Baitling" })
w(10, "standing", { "Shadowgale Squirrel", "Minimule", "Spectral Bear Cub" })
w(8, "quest", { "Worg Pup", "Smolderweb Hatchling", "Mechanical Chicken", "Sprite Darter Hatchling", "Prairie Chicken",
  "Excitable Slime", "Weevil K. Neevil", "Spirit of Summer", "Jubling", "Speedy", "Mr. Wiggles", "Whiskers the Rat",
  "Frosty Lashling", "Shen'dorei Wisp", "Wild Chicken" })
w(6, "drop", { "Emerald Whelpling", "Dark Whelpling", "Hyacinth Macaw", "Azure Whelpling" })
w(4, "drop", { "Crimson Whelpling", "Black Tabby", "Corrupted Kitten" })
w(4, "quest", { "Musical Gustjumper" })
w(3, "drop", { "Siamese", "Green Wing Macaw", "Disgusting Oozeling" })
w(3, "market", { "Bronze Whelpling", "Hippogryph Hatchling", "Flowery Lashling", "Wilted Lashling" })
w(3, "craft", { "Tranquil Mechanical Yeti" })
w(2, "craft", { "Mechanical Squirrel", "Lil' Smoky", "Tiny Walking Bomb", "Lifelike Toad" })
w(2, "gift", { "Tiny Snowman", "Winter Reindeer", "Winter's Little Helper", "Father Winter's Helper", "Peddlefeet" })
w(1, "vendor", { "Bombay", "Cornish Rex", "Orange Tabby", "Silver Tabby", "White Kitten", "Great Horned Owl", "Hawk Owl",
  "Eagle Owl", "Snowshoe Rabbit", "Arctic Hare", "Brown Rabbit", "Black Kingsnake", "Brown Snake", "Crimson Snake",
  "Jungle Boa", "Cockroach", "Plagued Cockroach", "Undercity Cockroach", "Brown Prairie Dog", "Brown Ground Squirrel",
  "Red Ground Squirrel", "Prairie Wolf Pup", "Cockatiel", "Senegal", "Ancona Chicken", "Tree Frog", "Wood Frog" })
w(0, "store", { "Mini Diablo", "Panda Cub", "Zergling", "Pachimari", "Azurky", "Poley", "Terky" })
PT.WEIGHTS = W
PT.ALIAS = { ["Pet Bombling"] = "Tiny Walking Bomb", ["Prairie Dog"] = "Brown Prairie Dog", ["Lifelike Mechanical Toad"] = "Lifelike Toad" }
PT.EXTRA_MULT = 1
function PT.WeightOf(name)
  name = tostring(name or "")
  local n = PT.ALIAS[name] or name
  local x = W[n] or W[(n:gsub(" Cat$", ""))] or W[(n:gsub("^Tiny ", ""))]
  return x
end
PT.EXTRA = setmetatable({}, { __index = function(_, k) return PT.WeightOf(k) end })
-- how to get the pets that aren't plain vendor buys (sources above)
PT.HOW = {
  ["Baby Crocolisk"] = "Drops from the rare Sewer Beast in the Stormwind canals.",
  ["Condor Hatchling"] = "Shaking Egg: drops from the rare Lord Condar in south-east Loch Modan.",
  ["Tallstrider Hatchling"] = "Drops from the rare Strider Clutchmother in southern Darkshore.",
  ["Minfernal"] = "Drops from the rare elite Immolatus in Felwood. Bring help.",
  ["Spawn of Grubthor"] = "Drops from the rare Grubthor in southern Silithus (level 50 to learn).",
  ["Bitter Baitling"] = "Finish among the first 250 Master Anglers in the Stranglethorn Fishing Extravaganza, then trade the coin to Jang in Booty Bay.",
  ["Shadowgale Squirrel"] = "Revered with the Nightclaw Druids: Vayn Moongaze, Shadowgale Forest, Zephras Isle.",
  ["Minimule"] = "Revered with your faction's commerce authority: 1,500 Merchant's Favor from Tamelyn Aldridge (Redridge) or Gishah (Barrens).",
  ["Spectral Bear Cub"] = "Legacy reward at 25 Legacy points: Innkeeper Wiley in Ratchet.",
  ["Worg Pup"] = "Quest: Kibler's Exotic Pets, from Kibler in Burning Steppes: capture a pup in Lower Blackrock Spire.",
  ["Smolderweb Hatchling"] = "Quest: En-Ay-Es-Tee-Why, from Kibler in Burning Steppes: spider eggs in Lower Blackrock Spire.",
  ["Mechanical Chicken"] = "Quest: rescue the OOX robots in Feralas, Tanaris and the Hinterlands, then An OOX of Your Own in Booty Bay.",
  ["Sprite Darter Hatchling"] = "Quest chain (Alliance): Freedom for All Creatures from Kindal Moonweaver in Feralas, to Becoming a Parent.",
  ["Prairie Chicken"] = "Quest (Alliance): buy Special Chicken Feed from Farmer Saldean in Westfall, /chicken at a chicken until it offers CLUCK!",
  ["Excitable Slime"] = "Quest (Horde): buy Nutritious Slime Sludge from Boyle in Undercity, /dance at the slime in the canals until it offers WRIGGLE.",
  ["Weevil K. Neevil"] = "Quest (level 25): My Little Friends, from Amaryllis Webb in Swamp of Sorrows.",
  ["Spirit of Summer"] = "Midsummer quest (level 50): A Light in Dark Places, the dungeon bonfires.",
  ["Jubling"] = "Darkmoon Faire quest: Spawn of Jubjub from Morja; the egg hatches in seven days.",
  ["Speedy"] = "Children's Week: the orphan questline's reward (one of three).",
  ["Mr. Wiggles"] = "Children's Week: the orphan questline's reward (one of three).",
  ["Whiskers the Rat"] = "Children's Week: the orphan questline's reward (one of three).",
  ["Frosty Lashling"] = "Quest: Feeding Time! in Blackmaw Hold (one source so far).",
  ["Shen'dorei Wisp"] = "Quest: the Dawn Waker secret on Zephras Isle (one source so far).",
  ["Wild Chicken"] = "Wild Chicken Egg, found in the world on Mount Hyjal (one source so far).",
  ["Musical Gustjumper"] = "The frogs above the waterfall on Zephras Isle (about 51, 72): target one, /sing, talk to the frog that appears.",
  ["Azure Whelpling"] = "Drops from Cobalt Whelps and Broodlings around Mazthoril, Winterspring.",
  ["Corrupted Kitten"] = "Drops from Ashen Acolytes at the cultist camp in southern Mount Hyjal.",
  ["Bronze Whelpling"] = "Madam Swyndle's Black Market auctions, Powderfuse Port, the Riverglades.",
  ["Hippogryph Hatchling"] = "Madam Swyndle's Black Market auctions, Powderfuse Port, the Riverglades.",
  ["Flowery Lashling"] = "Madam Swyndle's Black Market auctions, Powderfuse Port, the Riverglades.",
  ["Wilted Lashling"] = "Madam Swyndle's Black Market auctions; also reported from Feeding Time! seed pods.",
  ["Disgusting Oozeling"] = "Inside Oozing Bags from high-level oozes (Felwood, Un'Goro, Eastern Plaguelands).",
  ["Mini Diablo"] = "Bought with real money (Skyborne Epic Pack): listed, but it doesn't count.",
  ["Panda Cub"] = "Bought with real money (Skyborne Epic Pack): listed, but it doesn't count.",
  ["Zergling"] = "Bought with real money (Skyborne Epic Pack): listed, but it doesn't count.",
  ["Pachimari"] = "Bought with real money (Skyborne Epic Pack): listed, but it doesn't count.",
  ["Azurky"] = "Comes with a real-money subscription offer: listed, but it doesn't count.",
}
PT.SRC_NAME = { rare = "rare spawn", standing = "reputation / Legacy", quest = "quest", drop = "drop", market = "Black Market",
  craft = "crafted", gift = "holiday gift", vendor = "vendor", store = "bought with real money", unknown = "source not confirmed" }
-- 2.5.53 (Taylor: "I hit level 10 very fast and very cheap"): Forever's journal names some pets
-- differently from Kina's list ("Bombay" for "Bombay Cat"), so they were counted twice: once from
-- the list and again as an unknown journal pet. A journal pet is matched to the list by its
-- creature first, then by name with or without " Cat".
local function dataByName(name, npc)
  npc = tonumber(npc)
  for _, d in ipairs(PT.Data()) do
    if (npc and d.npc == npc) or d.pet == name or d.pet == tostring(name) .. " Cat" then return d end
  end
end
PT._dataByName = dataByName
-- drop doubles saved by 2.5.49 - 2.5.52
function PT.CleanExtras()
  local p = db()
  for name, e in pairs(p.extra) do
    if type(e) ~= "table" or dataByName(name, e.npc) then p.extra[name] = nil end
  end
end
function PT.ExtraList()
  PT.CleanExtras()
  local out = {}
  for name, e in pairs(db().extra) do
    local x = PT.EXTRA[name] or {}
    out[#out + 1] = { pet = name, npc = e.npc, icon = e.icon, mult = x.mult or PT.EXTRA_MULT, src = x.src or "unknown", extra = true }
  end
  table.sort(out, function(a, b) return a.pet < b.pet end)
  return out
end
local weighed
function PT.Data()
  local d = C.Data and C.Data.pets or {}
  if not weighed and #d > 0 then
    weighed = true
    for _, p in ipairs(d) do
      local x = PT.WeightOf(p.pet)
      if x then p.mult = x.mult; p.wsrc = x.src else p.mult = 1; p.wsrc = "unknown" end
    end
  end
  return d
end
function PT.Get(item)
  for _, p in ipairs(PT.Data()) do if p.item == item then return p end end
end
function PT.Owned(item) return db().owned[item] ~= nil end
function PT.XPOf(p) return PT.XP_EACH * math.max(0, tonumber(p.mult) or 1) end

-- the track: XP from every pet the account has learned
function PT.XP()
  local n = 0
  for _, p in ipairs(PT.Data()) do if PT.Owned(p.item) then n = n + PT.XPOf(p) end end
  for _, e in ipairs(PT.ExtraList()) do n = n + PT.XPOf(e) end
  return n
end
-- 2.5.53 (Taylor: "5 achievable with cheap vendor bought pets (20 gold or so max investment),
-- and level 10 being almost all vendor pets, quest pets, and a couple drop pets")
PT.TIERS_S1 = { 200, 500, 900, 1200, 1500, 2400, 3500, 4800, 6300, 8000 }
function PT.Tiers()
  for _, tr in ipairs(C.Season and C.Season.tracks or {}) do if tr.id == "pets" then return tr.tiers end end
  return PT.TIERS_S1
end
function PT.Level(xp)
  xp = xp or PT.XP()
  local lv = 0
  for i, at in ipairs(PT.Tiers()) do if xp >= at then lv = i end end
  return lv
end
function PT.Count()
  local have, all = 0, 0
  for _, p in ipairs(PT.Data()) do all = all + 1; if PT.Owned(p.item) then have = have + 1 end end
  for _ in pairs(db().extra) do all = all + 1; have = have + 1 end
  return have, all
end
-- titles earned (forever: Taylor, "Titles and all earned cosmetics from any track stays yours
-- forever"): the best level ever reached is kept
-- 2.5.53 (Taylor: "If a cosmetic was not achieved by season end, they lose the ability to get
-- the higher cosmetics forever. All tracks that have cosmetics work this way"): the best level is
-- kept per season. This season's titles, rings and skins come from this season's best; when the
-- season changes, the last one's best is frozen, so what you reached stays yours and what you
-- didn't is gone. Pet XP itself never resets: next season's goals are just higher.
PT.COS_SEASON = "S1" -- the season the ten titles, Scarlet Rose and Scarlet Obsession belong to
local function seasonId() return tostring(C.Season and C.Season.id or "S1") end
function PT.BestIn(sid)
  local p = db()
  p.bestBy = type(p.bestBy) == "table" and p.bestBy or {}
  -- (Taylor, Dec 14: "My rings do not stay, they follow the new track"): once, on 2.5.53, season 1's
  -- best is set to the level the rebuilt track gives, so cosmetics reached only by the old
  -- weights or the old double count are taken back
  if not p.rescaled2553 then
    p.rescaled2553 = true; p.bestBy.S1 = nil
    -- (and the level-up lines start again from there, so reaching 9 and 10 again is announced)
    local ms = C.db and C.db.milestones
    if type(ms) == "table" then ms.petTitles = nil; for k in pairs(ms) do if type(k) == "string" and k:find("pets") then ms[k] = nil end end end
  end
  local cur = seasonId()
  local lv = PT.Level()
  if lv > (tonumber(p.bestBy[cur]) or 0) then p.bestBy[cur] = lv end
  return tonumber(p.bestBy[sid or cur]) or 0
end
function PT.BestLevel() return PT.BestIn(PT.COS_SEASON) end
function PT.TitlesEarned()
  local out = {}
  for i = 1, PT.BestLevel() do out[#out + 1] = { key = "pet" .. i, title = PT.TITLES[i] } end
  return out
end
function PT.TitleOf(key)
  local i = tonumber(tostring(key or ""):match("^pet(%d+)$"))
  return i and PT.TITLES[i] or nil
end

-- the title you show (Taylor: "Title and the rest of the cosmetics selectable in the drop down
-- menu on the profile screen"): nil = your Renown title. Account-wide, like the pets.
function C.TitleText(key)
  return PT.TitleOf(key)
end
function C.ChosenTitleKey()
  local k = C.db and C.db.title
  if not k then return nil end
  local i = tonumber(tostring(k):match("^pet(%d+)$"))
  if i and i <= PT.BestLevel() then return k end
  return nil
end
function C.ChosenTitle() local k = C.ChosenTitleKey(); return k and PT.TitleOf(k) or nil end
PT.TITLE_COLOR = "|cffff6a3c"

------------------------------------------------------------------ knowing what you have
-- "Already known" on the pet's item, the pet journal, or the companion list: any one is enough
local scanTip
local function knownByTooltip(item)
  if not CreateFrame then return false end
  if not scanTip then
    scanTip = CreateFrame("GameTooltip", "KinaPetScanTip", UIParent, "GameTooltipTemplate")
    if scanTip.SetOwner then scanTip:SetOwner(UIParent, "ANCHOR_NONE") end
  end
  if not scanTip.SetItemByID then return false end
  scanTip:ClearLines()
  if scanTip.SetOwner then scanTip:SetOwner(UIParent, "ANCHOR_NONE") end
  local ok = pcall(scanTip.SetItemByID, scanTip, item)
  if not ok then return false end
  local known = ITEM_SPELL_KNOWN or "Already known"
  for i = 2, math.min(12, scanTip:NumLines() or 0) do
    local fs = _G["KinaPetScanTipTextLeft" .. i]
    local t = fs and fs.GetText and fs:GetText()
    if t and t:find(known, 1, true) then return true end
  end
  return false
end
local function knownByJournal(p)
  if C_PetJournal and C_PetJournal.FindPetIDByName then
    local ok, species, guid = pcall(C_PetJournal.FindPetIDByName, p.pet)
    if ok and guid then return true end
  end
  if GetNumCompanions and GetCompanionInfo then
    local ok, n = pcall(GetNumCompanions, "CRITTER")
    if ok and n then
      for i = 1, n do
        local ok2, cid, name = pcall(GetCompanionInfo, "CRITTER", i)
        if ok2 and (name == p.pet or (p.npc and cid == p.npc)) then return true end
      end
    end
  end
  return false
end
PT._knownByTooltip = knownByTooltip

-- check every pet; new ones get their moment (not on the very first check: those you had already)
function PT.Scan(quiet)
  if InCombatLockdown and InCombatLockdown() then return end
  local p = db()
  local first = not p.baseline
  local fresh = {}
  local beforeLv = PT.Level()
  for _, pet in ipairs(PT.Data()) do
    if not p.owned[pet.item] then
      local ok1, a = pcall(knownByJournal, pet)
      local ok2, b = pcall(knownByTooltip, pet.item)
      if (ok1 and a) or (ok2 and b) then
        p.owned[pet.item] = C.Now()
        fresh[#fresh + 1] = pet
      end
    end
  end
  -- journal pets Kina's list doesn't have: kept too (the first time quietly: you already had them)
  local firstExtra = not p.extraBase
  if PT.GameList then
    local ok, list = pcall(PT.GameList)
    if ok and type(list) == "table" then
      for _, g in ipairs(list) do
        local okName = type(g.name) == "string" and #g.name > 0 and #g.name <= 60 and not g.name:find("|", 1, true)
        local count = 0; for _ in pairs(p.extra) do count = count + 1 end
        local listed = dataByName(g.name, g.npc)
        if listed and not p.owned[listed.item] then p.owned[listed.item] = C.Now() end -- (it's on Kina's list: count it there)
        if okName and count < 500 and not listed and not p.extra[g.name] then
          p.extra[g.name] = { t = C.Now(), npc = tonumber(g.npc), icon = g.icon }
          if not firstExtra then
            local x = PT.EXTRA[g.name] or {}
            fresh[#fresh + 1] = { pet = g.name, npc = g.npc, icon = g.icon, mult = x.mult or PT.EXTRA_MULT, src = x.src or "unknown", extra = true }
          end
        end
      end
      p.extraBase = true
    end
  end
  p.baseline = true
  if not first and not quiet then
    for _, pet in ipairs(fresh) do PT.Celebrate(pet, beforeLv) end
    -- 2.5.53 (Taylor: "a fanfare animation when you level up the scarlet track. Same cosmetic
    -- themes"): after the pet's card, the level-up fanfare
    local nowLv = PT.Level()
    if #fresh > 0 and nowLv > (beforeLv or nowLv) and C.After then C.After(4.2, function() PT.LevelUp(nowLv) end) end
  end
  PT.BestLevel()
  if #fresh > 0 and C.Refresh then pcall(C.Refresh) end
  return fresh
end

------------------------------------------------------------------ the model
-- (the cards' way: the game may fetch a model it doesn't have yet, so try again a moment later)
local function setModel(m, npc)
  if not (m and npc) then if m then m:Hide() end; return false end
  if m.ClearModel then pcall(m.ClearModel, m) end
  local ok = pcall(m.SetCreature, m, npc)
  if m.SetPortraitZoom then pcall(m.SetPortraitZoom, m, 0) end
  if m.SetCamDistanceScale then pcall(m.SetCamDistanceScale, m, 1.15) end
  if m.SetPosition then pcall(m.SetPosition, m, 0, 0, 0) end
  if ok then m:Show() else m:Hide() end
  if C.After then
    for _, w in ipairs({ 0.4, 1.5 }) do C.After(w, function() if m.npc == npc and m:IsVisible() then pcall(m.SetCreature, m, npc) end end) end
  end
  return ok
end
local function spinner(m)
  m.facing = 0
  m:SetScript("OnUpdate", function(self, el)
    self.facing = (self.facing + (el or 0) * 0.9) % (math.pi * 2)
    if self.SetFacing then pcall(self.SetFacing, self, self.facing) end
  end)
end

------------------------------------------------------------------ "Added to collection"
-- Taylor: "a celebration but short and sweet": the pet turning, its name, the XP it gave
-- and the track bar filling, one fanfare; gone after 4 seconds (or a click)
local pop
local function buildPop()
  pop = CreateFrame("Button", "KinaPetPop", UIParent)
  pop:SetSize(300, 300); pop:SetPoint("TOP", UIParent, "TOP", 0, -140)
  pop:SetFrameStrata("FULLSCREEN_DIALOG")
  if C.Skin and C.Skin.On and C.Skin.On() and C.Skin.Frame then pcall(C.Skin.Frame, pop) else
    local bg = pop:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.06, 0.03, 0.01, 0.94)
  end
  pop.rays = pop:CreateTexture(nil, "BORDER")
  pop.rays:SetPoint("CENTER", pop, "CENTER", 0, 30); pop.rays:SetSize(380, 380)
  pop.rays:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\fx_rays"); pop.rays:SetBlendMode("ADD"); pop.rays:SetVertexColor(1, 0.8, 0.4, 0.55)
  pop.head = pop:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  pop.head:SetPoint("TOP", pop, "TOP", 0, -22); pop.head:SetText("|cffffe3a3ADDED TO COLLECTION|r")
  if C.Cos and C.Cos.Font then C.Cos.Font(pop.head, 15, "OUTLINE") end
  local ok, m = pcall(CreateFrame, "PlayerModel", nil, pop)
  if ok and m then m:SetPoint("CENTER", pop, "CENTER", 0, 26); m:SetSize(170, 150); spinner(m); pop.model = m end
  pop.icon = pop:CreateTexture(nil, "ARTWORK"); pop.icon:SetSize(64, 64); pop.icon:SetPoint("CENTER", pop, "CENTER", 0, 26)
  pop.name = pop:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); pop.name:SetPoint("TOP", pop, "CENTER", 0, -56)
  pop.xp = pop:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); pop.xp:SetPoint("TOP", pop.name, "BOTTOM", 0, -8)
  pop.barBg = pop:CreateTexture(nil, "ARTWORK"); pop.barBg:SetColorTexture(0, 0, 0, 0.9); pop.barBg:SetSize(220, 9); pop.barBg:SetPoint("TOP", pop.xp, "BOTTOM", 0, -6)
  pop.bar = pop:CreateTexture(nil, "ARTWORK", nil, 1); pop.bar:SetColorTexture(1, 0.48, 0.2, 1); pop.bar:SetHeight(9); pop.bar:SetPoint("LEFT", pop.barBg, "LEFT")
  pop.lv = pop:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); pop.lv:SetPoint("TOP", pop.barBg, "BOTTOM", 0, -4)
  pop:SetScript("OnClick", function(self) self:Hide() end)
  pop:Hide()
end
local function frac(xp)
  local tiers = PT.Tiers()
  local lv = PT.Level(xp)
  local lo, hi = tiers[lv] or 0, tiers[lv + 1]
  if not hi then return 1, lv end
  return (xp - lo) / math.max(1, hi - lo), lv
end
function PT.Celebrate(pet, beforeLv)
  if not CreateFrame then return end
  if not pop then buildPop() end
  local xpNow = PT.XP()
  local gain = PT.XPOf(pet)
  local ws = pet.wsrc or pet.src
  pop.name:SetText((ws == "drop" or ws == "rare" or ws == "quest" or ws == "standing") and ("|cffc58cff" .. pet.pet .. "|r") or ("|cffffffff" .. pet.pet .. "|r"))
  pop.xp:SetText(string.format("|cffffd24a+%d Pets XP|r  |cff9d9d9dx%d|r", gain, pet.mult or 1))
  local f0 = frac(xpNow - gain)
  local f1, lv = frac(xpNow)
  local have, all = PT.Count()
  local up = lv > (beforeLv or lv)
  pop.lv:SetText(up and string.format("|cff40ff40Pets level %d!|r  %s  ·  +%d%% Renown", lv, PT.TITLES[lv] or "", lv)
    or string.format("Pets level %d  ·  +%d%% Renown  ·  %d of %d pets", lv, lv, have, all))
  if pop.model then pop.model.npc = pet.npc; local has = setModel(pop.model, pet.npc); pop.icon:SetShown(not has) else pop.icon:Show() end
  local icon = pet.icon or (pet.item and ((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(pet.item)) or (GetItemIcon and GetItemIcon(pet.item))))
  pop.icon:SetTexture(icon or "Interface\\Icons\\INV_Box_PetCarrier_01")
  pop:SetAlpha(0); pop:Show()
  if PlaySound then pcall(PlaySound, 888) end -- (the level-up fanfare, from the game)
  local t = 0
  pop:SetScript("OnUpdate", function(self, el)
    t = t + (el or 0)
    -- in (0.3 s), hold, out (last 0.5 s of 4 s)
    local a = t < 0.3 and t / 0.3 or (t > 3.5 and math.max(0, (4 - t) / 0.5) or 1)
    self:SetAlpha(a)
    if self.rays.SetRotation then pcall(self.rays.SetRotation, self.rays, t * 0.35) end
    local k = math.min(1, math.max(0, (t - 0.8) / 1.2))
    local f = (up and k < 1) and (f0 + (1 - f0) * k) or (up and f1 or (f0 + (f1 - f0) * k))
    self.bar:SetWidth(math.max(1, 220 * math.min(1, f)))
    if t >= 4 then self:Hide(); self:SetScript("OnUpdate", nil) end
  end)
end

------------------------------------------------------------------ the level-up fanfare
-- The Scarlet look: the track's ring round your portrait (Scarlet Obsession at level 10, Scarlet
-- Rose below), red rays turning behind it, rose petals falling, a heartbeat flash on the ring,
-- then the level, the title and what it unlocked. Six seconds, or a click.
local fan
local COS = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\"
local function buildFan()
  fan = CreateFrame("Button", "KinaScarletFanfare", UIParent)
  fan:SetSize(440, 400); fan:SetPoint("TOP", UIParent, "TOP", 0, -110)
  fan:SetFrameStrata("FULLSCREEN_DIALOG")
  local bg = fan:CreateTexture(nil, "BACKGROUND"); bg:SetPoint("CENTER", 0, 40); bg:SetSize(520, 520)
  bg:SetTexture(COS .. "fx_rays"); bg:SetBlendMode("ADD"); bg:SetVertexColor(0.85, 0.08, 0.1, 0.75); fan.rays = bg
  local bg2 = fan:CreateTexture(nil, "BACKGROUND", nil, 1); bg2:SetPoint("CENTER", 0, 40); bg2:SetSize(380, 380)
  bg2:SetTexture(COS .. "fx_rays"); bg2:SetBlendMode("ADD"); bg2:SetVertexColor(1, 0.7, 0.35, 0.35); fan.rays2 = bg2
  fan.port = fan:CreateTexture(nil, "ARTWORK"); fan.port:SetSize(120, 120); fan.port:SetPoint("CENTER", 0, 40)
  if fan.port.SetMask then pcall(fan.port.SetMask, fan.port, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
  fan.ring = fan:CreateTexture(nil, "OVERLAY"); fan.ring:SetSize(156, 156); fan.ring:SetPoint("CENTER", fan.port, "CENTER")
  fan.flash = fan:CreateTexture(nil, "OVERLAY", nil, 1); fan.flash:SetAllPoints(fan.ring); fan.flash:SetBlendMode("ADD")
  fan.petals = {}
  for i = 1, 16 do
    local pt = fan:CreateTexture(nil, "OVERLAY", nil, 2)
    pt:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\UI\\obsession\\petal"); pt:SetSize(14, 14)
    fan.petals[i] = { t = pt, x = (i * 53) % 400 - 200, d = (i * 0.37) % 1, s = 0.6 + (i % 5) * 0.12, r = (i % 7) - 3 }
  end
  local function fs(size, y, flags)
    local f = fan:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); f:SetPoint("TOP", fan, "CENTER", 0, y)
    if C.Cos and C.Cos.Font then C.Cos.Font(f, size, flags or "OUTLINE") end
    return f
  end
  fan.kicker = fs(13, -48); fan.big = fs(34, -66, "THICKOUTLINE"); fan.title = fs(16, -108); fan.unlock = fs(12, -132)
  fan:SetScript("OnClick", function(self) self:Hide() end)
  fan:Hide()
end
function PT.LevelUp(lv)
  if not CreateFrame then return end
  lv = tonumber(lv) or PT.Level()
  if not fan then buildFan() end
  local tex = lv >= 10 and "ring_scarlet_obsession" or "ring_scarlet_rose"
  fan.ring:SetTexture(COS .. tex); fan.flash:SetTexture(COS .. tex .. "_flash")
  if SetPortraitTexture then pcall(SetPortraitTexture, fan.port, "player") end
  fan.kicker:SetText("|cffffc9a3SCARLET TRACK|r")
  fan.big:SetText("|cffff3b3bLEVEL " .. lv .. "|r")
  fan.title:SetText(PT.TITLES[lv] and ("|cffffe3a3Title: " .. PT.TITLES[lv] .. "|r") or "")
  local un = lv == 5 and "Scarlet Rose ring and window skin unlocked" or (lv == 10 and "Scarlet Obsession ring and window skin unlocked") or string.format("+%d%% Renown on every farm", lv)
  fan.unlock:SetText("|cffffd24a" .. un .. "|r")
  fan:SetAlpha(0); fan:Show()
  if PlaySound then pcall(PlaySound, 888); if lv == 5 or lv >= 10 then pcall(PlaySound, 12867) end end
  local t = 0
  fan:SetScript("OnUpdate", function(self, el)
    t = t + (el or 0)
    self:SetAlpha(t < 0.35 and t / 0.35 or (t > 5.4 and math.max(0, (6 - t) / 0.6) or 1))
    if self.rays.SetRotation then pcall(self.rays.SetRotation, self.rays, t * 0.25); pcall(self.rays2.SetRotation, self.rays2, -t * 0.4) end
    -- the ring lands (scale 1.6 -> 1 in 0.45 s), then beats
    local k = math.min(1, t / 0.45)
    local sc = 1.6 - 0.6 * (1 - (1 - k) * (1 - k))
    self.ring:SetSize(156 * sc, 156 * sc)
    local ph = (t * 0.8) % 1
    local beat = math.exp(-((ph - 0.05) / 0.07) ^ 2) + 0.6 * math.exp(-((ph - 0.25) / 0.07) ^ 2)
    self.flash:SetAlpha(math.min(1, (t < 0.5 and 1 or 0) + 0.9 * beat))
    -- the big number punches in
    local kb = math.min(1, math.max(0, (t - 0.25) / 0.3))
    self.big:SetAlpha(kb); if self.big.SetScale then self.big:SetScale(1 + 0.5 * (1 - kb)) end
    -- petals drift down and sway
    for _, p in ipairs(self.petals) do
      local y = ((t * 60 * p.s + p.d * 400) % 420)
      p.t:ClearAllPoints(); p.t:SetPoint("CENTER", self, "TOP", p.x + 18 * math.sin(t * 1.6 + p.d * 6), -y)
      if p.t.SetRotation then pcall(p.t.SetRotation, p.t, t * p.r * 0.6) end
      p.t:SetAlpha(math.min(1, y / 40, (420 - y) / 60) * math.min(1, t * 2))
    end
    if t >= 6 then self:Hide(); self:SetScript("OnUpdate", nil) end
  end)
end

------------------------------------------------------------------ the flyout
local fly
local function buildFly()
  fly = CreateFrame("Frame", "KinaPetFlyout", UIParent)
  fly:SetSize(430, 300); fly:SetFrameStrata("FULLSCREEN_DIALOG"); fly:SetToplevel(true); fly:EnableMouse(true)
  if C.Skin and C.Skin.On and C.Skin.On() and C.Skin.Frame then pcall(C.Skin.Frame, fly) else
    local bg = fly:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.05, 0.04, 0.03, 0.96)
  end
  local mb = fly:CreateTexture(nil, "ARTWORK"); mb:SetPoint("TOPLEFT", 14, -14); mb:SetSize(150, 180); mb:SetColorTexture(0, 0, 0, 0.55)
  local ok, m = pcall(CreateFrame, "PlayerModel", nil, fly)
  if ok and m then m:SetPoint("TOPLEFT", 14, -14); m:SetSize(150, 180); spinner(m); fly.model = m end
  fly.icon = fly:CreateTexture(nil, "OVERLAY"); fly.icon:SetSize(56, 56); fly.icon:SetPoint("CENTER", mb, "CENTER")
  fly.title = fly:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); fly.title:SetPoint("TOPLEFT", 178, -16); fly.title:SetPoint("RIGHT", -14, 0); fly.title:SetJustifyH("LEFT")
  fly.body = fly:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); fly.body:SetPoint("TOPLEFT", fly.title, "BOTTOMLEFT", 0, -6); fly.body:SetPoint("RIGHT", -14, 0)
  fly.body:SetJustifyH("LEFT"); fly.body:SetJustifyV("TOP"); if fly.body.SetSpacing then fly.body:SetSpacing(3) end
  local function btn(label, w, fn)
    local b = CreateFrame("Button", nil, fly, "UIPanelButtonTemplate"); b:SetSize(w, 22); b:SetText(label); b:SetScript("OnClick", fn)
    if C.Skin and C.Skin.On and C.Skin.On() and C.Skin.Button then pcall(C.Skin.Button, b) end
    return b
  end
  fly.close = btn("Close", 70, function() fly:Hide() end); fly.close:SetPoint("BOTTOMRIGHT", -12, 12)
  fly.way = btn("Waypoint", 90, function() local p = fly.p; if p and p.way and C.Waypoint then C.Waypoint(p.way[1], p.way[2], p.way[3], p.who) end end)
  fly.way:SetPoint("RIGHT", fly.close, "LEFT", -6, 0)
  fly.foot = fly:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); fly.foot:SetPoint("BOTTOMLEFT", 14, 18); fly.foot:SetPoint("RIGHT", fly.way, "LEFT", -8, 0); fly.foot:SetJustifyH("LEFT")
  fly:Hide()
  table.insert(UISpecialFrames or {}, "KinaPetFlyout")
end

-- the steps to get a pet, as lines
function PT.Steps(p)
  local L = {}
  local mi = C.MarketItem and C.MarketItem(p.item)
  local ah = mi and mi.m
  local myFaction = UnitFactionGroup and UnitFactionGroup("player")
  local mine = myFaction == "Alliance" and "A" or myFaction == "Horde" and "H" or nil
  local how = PT.HOW[p.pet] or PT.HOW[(tostring(p.pet):gsub(" Cat$", ""))] or PT.HOW[(tostring(p.pet):gsub("^Tiny ", ""))]
  if how and p.src ~= "vendor" and p.src ~= "craft" then
    L[#L + 1] = how
    if ah then L[#L + 1] = string.format("|cff9d9d9dOr on the AH: %s|r", C.Money(ah)) end
    return L
  end
  if p.src == "vendor" then
    local priceTxt = p.price and (C.Money(p.price) .. (p.classic and " |cff9d9d9d(the original game's price)|r" or "")) or "?"
    if p.faction and mine and p.faction ~= mine then
      L[#L + 1] = string.format("|cffff9f1a%s sells it to the other faction only.|r", p.who or "The vendor")
      L[#L + 1] = ah and string.format("Buy it on the AH: |cffffd24a%s|r (%d listed)", C.Money(ah), mi.q or mi.n or 1) or "Buy it on the AH or from a friend: none listed in your last scan."
    else
      L[#L + 1] = string.format("Go to |cffffffff%s|r in %s%s", p.who or "the vendor", p.zone or "?", (p.where and p.where ~= "") and (", " .. p.where) or "")
      L[#L + 1] = "Buy it for |cffffd24a" .. priceTxt .. "|r"
      if ah then L[#L + 1] = string.format("|cff9d9d9dOr on the AH: %s|r", C.Money(ah)) end
    end
  elseif p.src == "craft" then
    local eng = C.char and C.char.prof and tonumber(C.char.prof.Engineering)
    L[#L + 1] = string.format("Learn %s (%s)", p.zone or "the schematic", p.who or "")
    if eng then L[#L + 1] = eng >= (p.skill or 0) and string.format("|cff40ff40You have Engineering %d: you can make it|r", eng) or string.format("|cffff9f1aYou have Engineering %d: it needs %d|r", eng, p.skill or 0) end
    L[#L + 1] = "Craft it" .. (ah and string.format(", or buy one on the AH: |cffffd24a%s|r", C.Money(ah)) or "")
  elseif p.src == "drop" then
    L[#L + 1] = string.format("Go to %s%s", p.zone or "?", (p.where and p.where ~= "") and (": " .. p.where) or "")
    L[#L + 1] = string.format("Kill |cffffffff%s|r (level %s)", p.mob or "?", p.lvl or "?")
    if p.chance then
      local n = math.floor(100 / p.chance + 0.5)
      L[#L + 1] = string.format("Drops about |cffff9f1a%s%%|r of the time: about 1 in %s kills |cff9d9d9d(LFCarry's figure)|r", p.chance, BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n))
    end
    if ah then L[#L + 1] = string.format("|cff9d9d9dOr on the AH: %s|r", C.Money(ah)) end
  else
    L[#L + 1] = "|cff9d9d9dNobody has published where this comes from on Forever yet.|r"
    if p.hint then L[#L + 1] = "|cff9d9d9dIt was " .. p.hint .. ".|r" end
    if ah then L[#L + 1] = string.format("On the AH: |cffffd24a%s|r", C.Money(ah)) end
    L[#L + 1] = "Learn it and it counts for your Pets track all the same."
  end
  return L
end

function PT.Show(item)
  local p = PT.Get(item)
  if not (p and CreateFrame) then return end
  if not fly then buildFly() end
  fly.p = p
  local kina = C.ui and C.ui.frame
  fly:ClearAllPoints()
  if kina and kina:IsShown() then fly:SetPoint("TOPLEFT", kina, "TOPRIGHT", 6, 0) else fly:SetPoint("CENTER") end
  local s = PT.SRC[p.wsrc or p.src] or PT.SRC[p.src] or PT.SRC.unknown
  local own = PT.Owned(p.item)
  fly.title:SetText((own and "|cff40ff40" or "|cffffffff") .. p.pet .. "|r" .. (own and "  |cff40ff40(you have it)|r" or ""))
  local lines = { string.format("|cff%s%s|r  ·  |cffffd24a+%d Pets XP|r |cff9d9d9d(x%d)|r", s[2], s[1], PT.XPOf(p), p.mult or 1), "" }
  for i, ln in ipairs(PT.Steps(p)) do lines[#lines + 1] = string.format("|cffffd24a%d.|r %s", i, ln) end
  fly.body:SetText(table.concat(lines, "\n"))
  fly.way:SetShown(p.way ~= nil)
  local has, all = PT.Count()
  fly.foot:SetText(string.format("Pets level %d  ·  %d of %d pets", PT.Level(), has, all))
  local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(p.item)) or (GetItemIcon and GetItemIcon(p.item))
  fly.icon:SetTexture(icon or "Interface\\Icons\\INV_Box_PetCarrier_01")
  local shown = false
  if fly.model then fly.model.npc = p.npc; shown = setModel(fly.model, p.npc) end
  fly.icon:SetShown(not shown)
  fly:Show(); if fly.Raise then fly:Raise() end
end

------------------------------------------------------------------ wiring
C.On("PLAYER_LOGIN", function()
  if C.After then
    C.After(12, function() pcall(PT.Scan) end)
    if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(60, function() pcall(PT.Scan) end) end
  end
end)
for _, ev in ipairs({ "NEW_PET_ADDED", "COMPANION_LEARNED", "COMPANION_UPDATE", "PET_JOURNAL_LIST_UPDATE" }) do
  C.On(ev, function() if C.After then C.After(1, function() pcall(PT.Scan) end) else pcall(PT.Scan) end end)
end

------------------------------------------------------------------ every pet you have
-- 2.5.43 (Taylor: "it's not letting me use all my pets, just two of them"): the game's own list
-- of your pets (with each one's model), not only the ones in Kina's list
function PT.GameList()
  local out, seen = {}, {}
  local function add(name, npc, icon)
    if not name or name == "" then return end
    local k = npc or name
    if seen[k] then return end
    seen[k] = true
    out[#out + 1] = { name = name, npc = npc, icon = icon }
  end
  if GetNumCompanions and GetCompanionInfo then
    local ok, n = pcall(GetNumCompanions, "CRITTER")
    if ok and n then
      for i = 1, n do
        local ok2, cid, name, _, icon = pcall(GetCompanionInfo, "CRITTER", i)
        if ok2 then add(name, tonumber(cid), icon) end
      end
    end
  end
  if C_PetJournal and C_PetJournal.GetNumPets and C_PetJournal.GetPetInfoByIndex then
    local ok, n = pcall(C_PetJournal.GetNumPets)
    if ok and n then
      for i = 1, n do
        local ok2, _, _, owned, custom, _, _, _, species, icon, _, cid = pcall(C_PetJournal.GetPetInfoByIndex, i)
        if ok2 and owned then add(species or custom, tonumber(cid), icon) end
      end
    end
  end
  -- Kina's own list: what it knows you have, with its model
  for _, p in ipairs(PT.Data()) do
    if PT.Owned(p.item) and not seen[p.npc or p.pet] and not seen[p.pet] then
      local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(p.item)) or (GetItemIcon and GetItemIcon(p.item))
      add(p.pet, p.npc, icon)
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end
function PT.GameCount() local ok, l = pcall(PT.GameList); return ok and #l or 0 end
-- the pet on your profile (its creature, and its name)
function PT.Shown()
  local p = db()
  if p.shownNpc then return p.shownNpc, p.shownName end
  local old = p.shown and PT.Get(p.shown) -- (2.5.41's choice, by item)
  if old and old.npc then return old.npc, old.pet end
end
function PT.SetShown(entry)
  local p = db()
  p.shown = nil
  p.shownNpc, p.shownName = entry and entry.npc or nil, entry and entry.name or nil
end

------------------------------------------------------------------ pet drops on nameplates
-- 2.5.43 (Taylor: "find an icon to use for the PETS that float above (but not interfering)
-- with hot mobs logo if both are present for mobs that have a drop chance of a pet"):
-- the game's pet-carrier icon, round, softly breathing; above the Hot Mob logo and its flames
-- when that's there, beside the name otherwise. Hover the mob: its tooltip names the pet.
local petMobs
local function petMobOf(name)
  if not petMobs then
    petMobs = {}
    for _, p in ipairs(PT.Data()) do if p.src == "drop" and p.mob then petMobs[p.mob] = p end end
  end
  return name and petMobs[name]
end
PT.PetMobOf = petMobOf
local plateBadges, badgePool = {}, {}
local PET_ICON = "Interface\\Icons\\INV_Box_PetCarrier_01"
local function badge()
  local f = table.remove(badgePool)
  if f then return f end
  f = CreateFrame("Frame")
  f:SetSize(18, 18)
  f.glow = f:CreateTexture(nil, "BACKGROUND"); f.glow:SetPoint("CENTER"); f.glow:SetSize(34, 34)
  f.glow:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\fx_round"); f.glow:SetBlendMode("ADD"); f.glow:SetVertexColor(0.85, 0.55, 1, 0.7)
  f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetAllPoints(); f.icon:SetTexture(PET_ICON); f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  if f.icon.SetMask then pcall(f.icon.SetMask, f.icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
  -- (the game's tracking-button rim: it sits down and right of its icon, the way the minimap's does)
  f.ring = f:CreateTexture(nil, "OVERLAY"); f.ring:SetSize(49, 49); f.ring:SetPoint("TOPLEFT", f, "TOPLEFT", -6, 5)
  f.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  local t = 0
  f:SetScript("OnUpdate", function(self, el)
    t = t + (el or 0)
    self.glow:SetAlpha(0.45 + 0.35 * math.sin(t * 2.6))
  end)
  return f
end
local function placeBadge(f, unit, plate)
  f:ClearAllPoints()
  local hot = C.Hot and C.Hot.ActiveFor and C.Hot.ActiveFor(unit)
  if hot and hot:IsShown() then
    f:SetPoint("BOTTOM", hot, "TOP", 0, 16) -- (clear of the flames)
  elseif C.Hot and C.Hot.Anchor then
    pcall(C.Hot.Anchor, f, plate, unit)
  else
    f:SetPoint("BOTTOM", plate, "TOP", 0, 4)
  end
end
local function dropBadge(unit)
  local f = plateBadges[unit]
  if f then plateBadges[unit] = nil; f:Hide(); f:ClearAllPoints(); f:SetParent(nil); badgePool[#badgePool + 1] = f end
end
local function addBadge(unit)
  dropBadge(unit)
  if C.settings and C.settings.hotPlates == false then return end
  if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) or (UnitIsPlayer and UnitIsPlayer(unit)) then return end
  local p = petMobOf(UnitName and UnitName(unit))
  if not p then return end
  local plate = C_NamePlate.GetNamePlateForUnit(unit)
  if not plate then return end
  local f = badge()
  f:SetParent(plate)
  f:SetFrameLevel(math.min(9000, (plate:GetFrameLevel() or 0) + 52))
  f.icon:SetDesaturated(PT.Owned(p.item) and true or false) -- (grey: you have it already)
  placeBadge(f, unit, plate)
  f:Show()
  plateBadges[unit] = f
  -- (the Hot Mob logo is placed a moment later on some plates: sit above it once it's there)
  if C.After then C.After(0.3, function() if plateBadges[unit] == f then placeBadge(f, unit, plate) end end) end
end
C.On("NAME_PLATE_UNIT_ADDED", function(_, unit) pcall(addBadge, unit) end)
C.On("NAME_PLATE_UNIT_REMOVED", function(_, unit) pcall(dropBadge, unit) end)
-- the mob's tooltip names the pet
-- (2.5.46: this client has no OnTooltipSetUnit; hooking it stopped the rest of this file from
-- loading, the Cosmetics panel with it. The game's tooltip data hook, as Pockets.lua does.)
local function petTip(tip)
  if not (tip and tip.GetUnit) then return end
  local ok, _, unit = pcall(tip.GetUnit, tip)
  if not (ok and unit) then return end
  local ok2, nm = pcall(UnitName, unit)
  local p = ok2 and petMobOf(nm)
  if p then
    tip:AddLine(string.format("|TInterface\\Icons\\INV_Box_PetCarrier_01:14:14|t |cffc58cffDrops %s|r%s%s", p.pet,
      p.chance and string.format(" |cff9d9d9d(~%s%%)|r", p.chance) or "", PT.Owned(p.item) and " |cff40ff40(you have it)|r" or ""))
    if tip.Show then tip:Show() end
  end
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit, function(tip) pcall(petTip, tip) end)
elseif GameTooltip and GameTooltip.HasScript and GameTooltip:HasScript("OnTooltipSetUnit") then
  GameTooltip:HookScript("OnTooltipSetUnit", function(tip) pcall(petTip, tip) end)
end

------------------------------------------------------------------ your cosmetics
-- 2.5.43 (Taylor: "the pet / title / try tabs are overlapping the banner and look super low
-- budget"; "a selection arrow at the top of your profile can show you all of your unlocked
-- cosmetics along with the actual graphic next to them"): one panel: titles, your pet (its
-- icon), window skins (a swatch of each)
local cosP
local GOLDC, GREY = "|cffffd24a", "|cff9d9d9d"
local function iron(f)
  if C.Skin and C.Skin.On and C.Skin.On() and C.Skin.Frame then pcall(C.Skin.Frame, f) else
    local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.06, 0.045, 0.03, 0.97)
  end
end
local function heading(parent, txt, y)
  local h = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal"); h:SetPoint("TOPLEFT", 16, y); h:SetText(GOLDC .. txt .. "|r")
  if C.Cos and C.Cos.Font then C.Cos.Font(h, 13, "") end
  local ln = parent:CreateTexture(nil, "ARTWORK"); ln:SetColorTexture(0.85, 0.62, 0.22, 0.55); ln:SetHeight(1)
  ln:SetPoint("LEFT", h, "RIGHT", 8, 0); ln:SetPoint("RIGHT", parent, "RIGHT", -16, 0)
  return h
end
local SWATCH = {
  rose = { { 0.42, 0.06, 0.06 }, { 0.16, 0.02, 0.02 }, { 0.85, 0.62, 0.24 } },
  obsession = { { 0.55, 0.05, 0.12 }, { 0.18, 0.01, 0.04 }, { 0.95, 0.75, 0.35 } },
}
function PT.CosPanel() return cosP end
function PT.OpenCosmetics(anchor, onChange)
  if not CreateFrame then return end
  if cosP and cosP:IsShown() then cosP:Hide(); return end
  if not cosP then
    cosP = CreateFrame("Frame", "KinaCosmeticsPanel", UIParent)
    -- (2.5.45: above the Kina window: in the same strata it opened behind it, unseen)
    cosP:SetSize(380, 420); cosP:SetFrameStrata("FULLSCREEN_DIALOG"); cosP:SetToplevel(true); cosP:EnableMouse(true); cosP:SetClampedToScreen(true)
    iron(cosP)
    cosP.title = cosP:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); cosP.title:SetPoint("TOP", 0, -14); cosP.title:SetText(GOLDC .. "Your cosmetics|r")
    if C.Cos and C.Cos.Font then C.Cos.Font(cosP.title, 17, "OUTLINE") end
    local x = CreateFrame("Button", nil, cosP, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -4, -4)
    cosP.titles, cosP.pets, cosP.skins = {}, {}, {}
    table.insert(UISpecialFrames or {}, "KinaCosmeticsPanel")
  end
  local P = cosP
  P:ClearAllPoints()
  local kina = C.ui and C.ui.frame
  if kina and kina:IsShown() then P:SetPoint("TOPLEFT", kina, "TOPRIGHT", 6, 0) else P:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 6) end
  for _, r in ipairs(P.titles) do r:Hide() end
  for _, r in ipairs(P.pets) do r:Hide() end
  for _, r in ipairs(P.skins) do r:Hide() end
  local y = -44
  P.h1 = P.h1 or heading(P, "Title", y); P.h1:ClearAllPoints(); P.h1:SetPoint("TOPLEFT", 16, y)
  y = y - 20
  local list = { { label = "Your Renown title", key = false } }
  for _, t in ipairs(PT.TitlesEarned()) do list[#list + 1] = { label = t.title, key = t.key } end
  for i, it in ipairs(list) do
    local r = P.titles[i]
    if not r then
      r = CreateFrame("Button", nil, P); r:SetSize(170, 20)
      r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 0.8, 0.4, 0.14)
      r.on = r:CreateTexture(nil, "BACKGROUND"); r.on:SetAllPoints(); r.on:SetColorTexture(1, 0.42, 0.24, 0.22)
      r.t = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.t:SetPoint("LEFT", 8, 0)
      P.titles[i] = r
    end
    local col = (i - 1) % 2
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 16 + col * 176, y - math.floor((i - 1) / 2) * 22)
    local now = (C.db.title or false) == it.key
    r.on:SetShown(now)
    r.t:SetText((it.key and "|cffff6a3c" or "|cffd8d8d8") .. it.label .. "|r" .. (now and "  |TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t" or ""))
    r:SetScript("OnClick", function() C.db.title = it.key or nil; if C.Board and C.Board.SendMine then pcall(C.Board.SendMine) end; PT.OpenCosmetics(anchor, onChange); PT.OpenCosmetics(anchor, onChange); if onChange then onChange() end end)
    r:Show()
  end
  y = y - math.ceil(#list / 2) * 22 - 14
  -- your pet: every pet you have, as its icon
  P.h2 = P.h2 or heading(P, "Pet on your profile", y); P.h2:ClearAllPoints(); P.h2:SetPoint("TOPLEFT", 16, y)
  y = y - 22
  local pets = PT.GameList()
  table.insert(pets, 1, { name = "No pet", none = true })
  local shownNpc, shownName = PT.Shown()
  local PER = 9
  for i, pe in ipairs(pets) do
    local b = P.pets[i]
    if not b then
      b = CreateFrame("Button", nil, P); b:SetSize(32, 32)
      b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetPoint("TOPLEFT", 3, -3); b.ic:SetPoint("BOTTOMRIGHT", -3, 3); b.ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
      b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetAllPoints(); b.edge:SetColorTexture(0.35, 0.25, 0.1, 1)
      b.sel = b:CreateTexture(nil, "OVERLAY"); b.sel:SetPoint("TOPLEFT", -3, 3); b.sel:SetPoint("BOTTOMRIGHT", 3, -3)
      b.sel:SetTexture("Interface\\Buttons\\CheckButtonHilight"); b.sel:SetBlendMode("ADD")
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.85, 0.4, 0.25)
      b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
      P.pets[i] = b
    end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", 16 + ((i - 1) % PER) * 38, y - math.floor((i - 1) / PER) * 38)
    b.ic:SetTexture(pe.none and "Interface\\Buttons\\UI-GroupLoot-Pass-Up" or (pe.icon or "Interface\\Icons\\INV_Box_PetCarrier_01"))
    local now = pe.none and not shownNpc or (not pe.none and ((pe.npc and pe.npc == shownNpc) or (not pe.npc and pe.name == shownName)))
    b.sel:SetShown(now and true or false)
    b:SetScript("OnEnter", function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(pe.name)
      if not pe.none and not pe.npc then GameTooltip:AddLine("Kina has no model for this one yet.", 1, 0.6, 0.3, true) end
      GameTooltip:Show()
    end)
    b:SetScript("OnClick", function() PT.SetShown(not pe.none and pe or nil); PT.OpenCosmetics(anchor, onChange); PT.OpenCosmetics(anchor, onChange); if onChange then onChange() end end)
    b:Show()
  end
  y = y - math.ceil(#pets / PER) * 38 - 10
  -- window skins and rings: the real thing in a demo window, earned or not; yours to use when earned
  P.h3 = P.h3 or heading(P, "Window skin and ring", y); P.h3:ClearAllPoints(); P.h3:SetPoint("TOPLEFT", 16, y)
  y = y - 22
  local lv = PT.BestLevel()
  local SK = C.Skin and C.Skin.SKINS or {}
  local skins = { { "Forged Iron", nil, 0 }, { "Scarlet Rose", "rose", 5 }, { "Scarlet Obsession", "obsession", 10 } }
  for i, sk in ipairs(skins) do
    local t = P.skins[i]
    if not t then
      t = CreateFrame("Frame", nil, P); t:SetSize(112, 138)
      t.img = t:CreateTexture(nil, "ARTWORK"); t.img:SetPoint("TOP", 0, -2); t.img:SetSize(104, 58)
      t.ring = t:CreateTexture(nil, "OVERLAY"); t.ring:SetSize(30, 30); t.ring:SetPoint("BOTTOMRIGHT", t.img, "BOTTOMRIGHT", 4, -6)
      t.n = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); t.n:SetPoint("TOP", t.img, "BOTTOM", 0, -6)
      t.state = t:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); t.state:SetPoint("TOP", t.n, "BOTTOM", 0, -2)
      t.demo = CreateFrame("Button", nil, t, "UIPanelButtonTemplate"); t.demo:SetSize(36, 18); t.demo:SetPoint("BOTTOMLEFT", 0, 0)
      t.try = CreateFrame("Button", nil, t, "UIPanelButtonTemplate"); t.try:SetSize(36, 18); t.try:SetPoint("BOTTOM", 0, 0)
      t.use = CreateFrame("Button", nil, t, "UIPanelButtonTemplate"); t.use:SetSize(54, 18); t.use:SetPoint("BOTTOMLEFT", 0, 0)
      t.useR = CreateFrame("Button", nil, t, "UIPanelButtonTemplate"); t.useR:SetSize(54, 18); t.useR:SetPoint("BOTTOMRIGHT", 0, 0)
      t.demo:ClearAllPoints(); t.demo:SetPoint("BOTTOMLEFT", 0, 22); t.demo:SetSize(54, 18)
      t.try:ClearAllPoints(); t.try:SetPoint("BOTTOMRIGHT", 0, 22); t.try:SetSize(54, 18)
      for _, b in ipairs({ t.demo, t.try, t.use, t.useR }) do if C.Skin and C.Skin.Button then pcall(C.Skin.Button, b) end; local fs = b:GetFontString(); if fs then fs:SetFont(STANDARD_TEXT_FONT, 10, "") end end
      P.skins[i] = t
    end
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", 12 + (i - 1) * 120, y)
    local key = sk[2]
    t.img:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\UI\\" .. (key and (key .. "\\") or "") .. "frame")
    t.img:SetTexCoord(0, 1, 0, 0.56)
    t.ring:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Cos\\" .. (key and ("ring_scarlet_" .. key) or "ring_base"))
    t.n:SetText((key and "|cffff6a3c" or "|cffd8d8d8") .. sk[1] .. "|r")
    local earned = not key or lv >= sk[3]
    -- 2.5.51 (Taylor: "can i try / use the skin and ring separately?"): the window skin and the
    -- portrait ring are chosen on their own, so any earned skin goes with any earned ring
    local inUse = (C.db.skin or nil) == key
    local ringUse = (C.db.ring or nil) == key
    local st = {}
    if inUse then st[#st + 1] = "skin" end
    if ringUse then st[#st + 1] = "ring" end
    t.state:SetText(#st > 0 and ("|cff40ff40" .. table.concat(st, " + ") .. " in use|r") or (earned and "|cffffd24ayours|r" or string.format("|cffbfbfbfPets level %d|r", sk[3])))
    t.demo:SetText("Try skin"); t.demo:SetShown(key ~= nil)
    t.demo:SetScript("OnClick", function() if C.Skin and C.Skin.Preview then C.Skin.Preview(key) end end)
    -- 2.5.47 (Taylor: "I also can't try the rings"): wear the ring on your portrait to see it
    -- (a preview: it comes off when you click it again or close Kina)
    local pv = C.Cos and C.Cos.preview or {}
    local ringName = key and (key == "rose" and "ScarletRose" or "ScarletObsession") or nil
    local trying = ringName and pv.ring == ringName
    t.try:SetText(trying and "Ring off" or "Try ring"); t.try:SetShown(key ~= nil)
    t.try:SetScript("OnClick", function()
      if C.Cos and C.Cos.preview then C.Cos.preview.ring = (C.Cos.preview.ring ~= ringName) and ringName or nil end
      PT.OpenCosmetics(anchor, onChange); PT.OpenCosmetics(anchor, onChange); if onChange then onChange() end
    end)
    t.use:SetText(inUse and "Skin on" or "Use skin"); t.use:SetShown(earned)
    t.useR:SetText(ringUse and "Ring on" or "Use ring"); t.useR:SetShown(earned)
    t.use:SetScript("OnClick", function()
      C.db.skin = key
      if C.settings and C.settings.look == "classic" and key then C.settings.look = nil end
      -- 2.5.52 (Taylor: "Use Skin isn't swapping the skin on the ui"): the windows are built with
      -- their skin, so it goes on with a reload: ask for it right here
      if StaticPopupDialogs and StaticPopup_Show then
        StaticPopupDialogs.KINA_SKIN_RELOAD = StaticPopupDialogs.KINA_SKIN_RELOAD or {
          text = "%s\n\nReload now to put it on every Kina window?", button1 = "Reload now", button2 = "Later",
          OnAccept = function() if ReloadUI then ReloadUI() end end, timeout = 0, whileDead = true, hideOnEscape = true }
        StaticPopup_Show("KINA_SKIN_RELOAD", (key and SK[key] and SK[key].name or "Forged Iron") .. " window skin chosen.")
      elseif C.Print then C.Print((key and SK[key] and SK[key].name or "Forged Iron") .. " window skin: type /reload to put it on every Kina window.") end
      PT.OpenCosmetics(anchor, onChange); PT.OpenCosmetics(anchor, onChange); if onChange then onChange() end
    end)
    t.useR:SetScript("OnClick", function()
      C.db.ring = key
      if C.Print then C.Print(key and ((SK[key] and SK[key].name or key) .. " ring is on your portrait.") or "Your Renown ring is back on your portrait.") end
      PT.OpenCosmetics(anchor, onChange); PT.OpenCosmetics(anchor, onChange); if onChange then onChange() end
    end)
    t:Show()
  end
  y = y - 146
  P:SetHeight(-y + 10)
  P:Show(); if P.Raise then P:Raise() end
end
