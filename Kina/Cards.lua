-- Kina 2.1.14: hot mob cards (Taylor, Nov 30: "Every mob that's ever been hot gets one. It
-- needs to follow the rpg standard, common white, uncommon green, rare blue, epic purple,
-- legendary gold"; "The cards tab should be under You so others can see your cards on your
-- profile. Sortable based on level, rarity level, clickable to show the same info on the
-- mobs hot farm details.")
--
-- Every mob that has ever been on your Hot Farms list (C.db.hotSeen) has a card. You earn
-- it at 30 of your own kills (the moment its Hot Farms logo lights up), and it climbs five
-- rarities: Common 30, Uncommon 100, Rare 250, Epic 500, Legendary 1,000 kills. The border
-- is the Renown ring art wrapped around the card, in the rarity's color; the window shows
-- the mob's live 3D model, turning slowly.
--
-- Your earned cards are shared on request (CQ / CR) so a profile can show anyone's cards.
local _, C = ...
local CD = {}
C.Cards = CD

local MEDIA = "Interface\\AddOns\\Kina\\Media\\"
CD.TIERS = {
  { at = 30, name = "Common", col = { 1, 1, 1 }, hex = "ffffffff", glow = 0 },
  { at = 100, name = "Uncommon", col = { 0.12, 1, 0 }, hex = "ff1eff00", glow = 0.35 },
  { at = 250, name = "Rare", col = { 0.0, 0.44, 0.87 }, hex = "ff0070dd", glow = 0.55 },
  { at = 500, name = "Epic", col = { 0.64, 0.21, 0.93 }, hex = "ffa335ee", glow = 0.75 },
  { at = 1000, name = "Legendary", col = { 1, 0.5, 0 }, hex = "ffff8000", glow = 1.0 },
}
local ROMAN = { "I", "II", "III", "IV", "V" }
local GREY, GOLD = "|cff9d9d9d", "|cffffc54a"

function CD.TierOf(kills)
  local t = 0
  for i, x in ipairs(CD.TIERS) do if (kills or 0) >= x.at then t = i end end
  return t
end
function CD.Hex(tier) local x = CD.TIERS[tier]; return x and ("|c" .. x.hex) or GREY end

------------------------------------------------------------------ your cards
local function bestDrop(npc)
  local own = C.db.loot and C.db.loot[npc]
  local H = C.Hot
  if type(own) ~= "table" or not H then return nil end
  local bestId, bestV, bestN = nil, 0, 0
  for id, n in pairs(own.items or {}) do
    local v = (H.ItemValue and H.ItemValue(id) or 0) * n
    if v > bestV then bestId, bestV, bestN = id, v, n end
  end
  return bestId, bestN
end
function CD.BestDrop(npc) return bestDrop(npc) end

-- every card: { npc, name, lvl, zone, kills, tier, gold, hot, removed }
function CD.Mine()
  local H = C.Hot
  local out = {}
  if not H then return out end
  if H.List then pcall(H.List) end
  for npc, s in pairs(C.db.hotSeen or {}) do
    if type(s) == "table" then
      local r = H.byNpc and H.byNpc[npc]
      -- (Taylor, Dec 3: card kills count only while the mob is hot)
      local k = s.hk or 0
      out[#out + 1] = { npc = npc, name = s.nm or ("mob " .. npc), lvl = s.lvl, elite = s.elite,
        zone = (s.area and H.ZoneName and H.ZoneName(s.area)) or "?", kills = k, tier = CD.TierOf(k),
        gold = H.HotGold and H.HotGold(npc, s) or 0, hot = r and r.tier == "hot" or false, removed = s.removed }
    end
  end
  return out
end
function CD.Count(list)
  local got = 0
  for _, c in ipairs(list) do if c.tier > 0 then got = got + 1 end end
  return got, #list
end

------------------------------------------------------------------ sharing (CQ / CR)
local function b36(n)
  n = math.floor(math.max(0, n or 0))
  local s, d = "", "0123456789abcdefghijklmnopqrstuvwxyz"
  repeat local r = n % 36; s = d:sub(r + 1, r + 1) .. s; n = math.floor(n / 36) until n == 0
  return s
end
local function clean(s) return (tostring(s or ""):gsub("[|;,]", ""):sub(1, 40)) end
local function theirs()
  local d = C.db
  if type(d.theirCards) ~= "table" then d.theirCards = {} end
  return d.theirCards
end
local function key(n) return (tostring(n or ""):match("^([^%-]+)") or ""):lower() end

-- what you'd show: your earned cards, most kills first (at most 120)
function CD.ShareList()
  local list = {}
  for _, c in ipairs(CD.Mine()) do if c.tier > 0 then list[#list + 1] = c end end
  table.sort(list, function(a, b) return a.kills > b.kills end)
  while #list > 120 do table.remove(list) end
  return list
end
local function answer(to)
  local N = C.Net
  if not (N and N.Tell) then return end
  if C.ShareData and not C.ShareData() then N.Tell(to, "CR|0|0|", true); return end
  local parts, cur = {}, ""
  for _, c in ipairs(CD.ShareList()) do
    local e = table.concat({ b36(c.npc), b36(c.kills), b36(c.lvl), clean(c.name) }, ",")
    if #cur + #e + 1 > 220 then parts[#parts + 1] = cur; cur = "" end
    cur = cur .. (cur ~= "" and ";" or "") .. e
  end
  parts[#parts + 1] = cur
  for i, p in ipairs(parts) do N.Tell(to, string.format("CR|%d|%d|%s", i, #parts, p), true) end
end
local asked = {}
function CD.Ask(who)
  local N = C.Net
  if not (N and N.Tell and who) then return false end
  local k = key(who)
  if asked[k] and C.Now() - asked[k] < 60 then return false end
  asked[k] = C.Now()
  return N.Tell(who, "CQ|1")
end
function CD.Theirs(who) return theirs()[key(who)] end
local pending = {}
local function onCR(from, f)
  local i, n = tonumber(f[2]) or 1, tonumber(f[3]) or 1
  local k = key(from)
  local p = pending[k]
  if not p or i == 1 then p = { got = {}, n = n }; pending[k] = p end
  p.got[i] = f[4] or ""
  for j = 1, p.n do if not p.got[j] then return end end
  local list = {}
  for j = 1, p.n do
    for e in tostring(p.got[j]):gmatch("[^;]+") do
      local a, b, c, d = e:match("^(%w+),(%w+),(%w+),(.*)$")
      if a then
        local kills = tonumber(b, 36) or 0
        list[#list + 1] = { npc = tonumber(a, 36), kills = kills, lvl = tonumber(c, 36) or 1, name = d, tier = CD.TierOf(kills) }
      end
    end
  end
  pending[k] = nil
  theirs()[k] = { t = C.Now(), list = list }
  if CD.onTheirs then pcall(CD.onTheirs, from) end
end
do
  local N = C.Net
  if N and N.On then
    N.On("CQ", function(from) answer(from) end)
    N.On("CR", onCR)
  end
end

------------------------------------------------------------------ the page
local CW, CH = 140, 199       -- a card, in page units (the page is 848 x 534, scaled)
local PAD = 13 * CW / 148     -- the border texture reaches this far outside the card
local COLS, ROWS = 5, 2
local SORTS = { { "rarity", "Rarity" }, { "level", "Level" }, { "kills", "Kills" }, { "name", "Name" }, { "zone", "Zone" } }
local FILTERS = { { "all", "All" }, { "earned", "Earned" }, { "notyet", "Not yet" }, { "hot", "Hot now" } }

local function sorter(by, desc)
  local function v(c)
    if by == "rarity" then return c.tier * 100000 + c.kills end
    if by == "level" then return c.lvl or 0 end
    if by == "kills" then return c.kills or 0 end
    if by == "zone" then return tostring(c.zone or "") end
    return tostring(c.name or "")
  end
  return function(a, b)
    local x, y = v(a), v(b)
    if x == y then return tostring(a.name) < tostring(b.name) end
    if desc then return x > y end
    return x < y
  end
end

local function makeCard(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(CW, CH)
  b.glow = b:CreateTexture(nil, "BACKGROUND", nil, -8)
  b.glow:SetTexture(MEDIA .. "Cards\\card_glow"); b.glow:SetPoint("TOPLEFT", -CW * 0.55, CH * 0.45); b.glow:SetPoint("BOTTOMRIGHT", CW * 0.55, -CH * 0.45)
  b.glow:SetBlendMode("ADD")
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(0.08, 0.06, 0.045, 1)
  b.tex = b:CreateTexture(nil, "BORDER"); b.tex:SetAllPoints(); b.tex:SetTexture(MEDIA .. "Cos\\bg_texture"); b.tex:SetAlpha(0.45)
  -- the mob, live
  local ok, m = pcall(CreateFrame, "PlayerModel", nil, b)
  if ok and m then
    m:SetPoint("TOPLEFT", 5, -5); m:SetPoint("TOPRIGHT", -5, -5); m:SetHeight(CH * 0.56)
    b.model = m
  end
  -- everything over the model
  local o = CreateFrame("Frame", nil, b); o:SetAllPoints(); o:SetFrameLevel(b:GetFrameLevel() + 5); b.over = o
  local shade = o:CreateTexture(nil, "BACKGROUND"); shade:SetPoint("TOPLEFT", 5, -5); shade:SetPoint("TOPRIGHT", -5, -5); shade:SetHeight(34)
  shade:SetColorTexture(0, 0, 0, 0.55)
  if shade.SetGradient and CreateColor then pcall(shade.SetGradient, shade, "VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0.75)) end
  local fade = o:CreateTexture(nil, "BACKGROUND"); fade:SetPoint("TOPLEFT", 5, -5 - CH * 0.56 + 26); fade:SetPoint("TOPRIGHT", -5, -5 - CH * 0.56 + 26); fade:SetHeight(26)
  fade:SetColorTexture(0.08, 0.06, 0.045, 1)
  if fade.SetGradient and CreateColor then pcall(fade.SetGradient, fade, "VERTICAL", CreateColor(0.08, 0.06, 0.045, 1), CreateColor(0.08, 0.06, 0.045, 0)) end
  b.q = C.Text(o, "OVERLAY", "GameFontNormalHuge"); b.q:SetPoint("CENTER", b, "TOP", 0, -CH * 0.3); b.q:SetText("?"); b.q:SetTextColor(0.6, 0.55, 0.48)
  b.name = C.Text(o, "OVERLAY", "GameFontNormal"); b.name:SetPoint("TOP", 0, -9); b.name:SetWidth(CW - 18)
  if b.name.SetWordWrap then b.name:SetWordWrap(false) end
  if C.Cos and C.Cos.Font then C.Cos.Font(b.name, 11, "OUTLINE") end
  b.sub = C.Text(o, "OVERLAY", "GameFontHighlightSmall"); b.sub:SetPoint("TOP", b.name, "BOTTOM", 0, -1); b.sub:SetWidth(CW - 14)
  if b.sub.SetWordWrap then b.sub:SetWordWrap(false) end
  b.sub:SetTextColor(0.9, 0.84, 0.63)
  local plateY = -5 - CH * 0.50 -- (2.2.2: 12px higher, so the gold and best-drop lines fit inside the border)
  b.plate = o:CreateTexture(nil, "ARTWORK"); b.plate:SetTexture(MEDIA .. "Cos\\level_plate"); b.plate:SetSize(30, 30); b.plate:SetPoint("CENTER", b, "TOP", 0, plateY)
  b.num = C.Text(o, "OVERLAY", "GameFontHighlight"); b.num:SetPoint("CENTER", b.plate, "CENTER", 0, 1)
  if C.Cos and C.Cos.Font then C.Cos.Font(b.num, 10, "OUTLINE") end
  b.tier = C.Text(o, "OVERLAY", "GameFontNormal"); b.tier:SetPoint("TOP", b, "TOP", 0, plateY - 18)
  if C.Cos and C.Cos.Font then C.Cos.Font(b.tier, 12, "OUTLINE") end
  b.tray = o:CreateTexture(nil, "ARTWORK"); b.tray:SetColorTexture(0, 0, 0, 0.7); b.tray:SetHeight(6)
  b.tray:SetPoint("TOPLEFT", b, "TOPLEFT", 16, plateY - 36); b.tray:SetPoint("TOPRIGHT", b, "TOPRIGHT", -16, plateY - 36)
  b.fill = o:CreateTexture(nil, "OVERLAY"); b.fill:SetHeight(4); b.fill:SetPoint("LEFT", b.tray, "LEFT", 1, 0)
  b.kills = C.Text(o, "OVERLAY", "GameFontHighlightSmall"); b.kills:SetPoint("TOP", b.tray, "BOTTOM", 0, -4)
  b.kills:SetTextColor(0.9, 0.84, 0.63)
  -- 2.2.2 (Taylor: "the text formatting is off"): label and value collided on a 140-wide card and
  -- the second line ran under the border. Now two centered lines: "48s 16c earned", "Best: Strider Meat".
  b.gold = C.Text(o, "OVERLAY", "GameFontHighlightSmall"); b.gold:SetPoint("TOP", b.kills, "BOTTOM", 0, -3); b.gold:SetWidth(CW - 24)
  if b.gold.SetWordWrap then b.gold:SetWordWrap(false) end
  b.drop = C.Text(o, "OVERLAY", "GameFontHighlightSmall"); b.drop:SetPoint("TOP", b.gold, "BOTTOM", 0, -2); b.drop:SetWidth(CW - 24)
  if b.drop.SetWordWrap then b.drop:SetWordWrap(false) end
  b.goldL, b.dropL = b.gold, b.drop -- (old names)
  b.drop:SetTextColor(0.56, 0.83, 1)
  b.flame = o:CreateTexture(nil, "OVERLAY"); b.flame:SetTexture(MEDIA .. "UI\\hot_fire"); b.flame:SetTexCoord(0.25, 0.5, 0, 0.25)
  b.flame:SetSize(22, 22); b.flame:SetPoint("TOPRIGHT", -6, -5); b.flame:SetBlendMode("ADD")
  -- the ring art as the border
  local bo = CreateFrame("Frame", nil, b); bo:SetAllPoints(); bo:SetFrameLevel(b:GetFrameLevel() + 7)
  b.border = bo:CreateTexture(nil, "OVERLAY")
  b.border:SetPoint("TOPLEFT", b, "TOPLEFT", -PAD, PAD)
  b.border:SetSize(CW * 352 / 300, CH * 478 / 426)
  b.border:SetTexCoord(0, 352 / 512, 0, 478 / 512)
  b:SetScript("OnEnter", function(self)
    local c = self.card
    if not (c and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(c.name, 1, 0.82, 0.3)
    local t = CD.TIERS[c.tier]
    GameTooltip:AddLine(t and (CD.Hex(c.tier) .. t.name .. " card|r") or (GREY .. "Not earned yet|r"))
    local nxt = CD.TIERS[c.tier + 1]
    GameTooltip:AddLine(string.format("%d kills%s", c.kills or 0, nxt and string.format(": %d more for %s%s|r", nxt.at - (c.kills or 0), CD.Hex(c.tier + 1), nxt.name) or ": Legendary"), 1, 1, 1)
    if c.hot then GameTooltip:AddLine("|cffff7a1aHot right now|r") end
    if self.clickable then GameTooltip:AddLine("Click for its Hot Farms details.", 0.5, 0.8, 1) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  b:SetScript("OnClick", function(self) if self.card and C.ShowHotMob then C.ShowHotMob(self.card.npc) end end)
  return b
end

-- 2.4.0 (Taylor: "the mob models aren't populating correctly on the cards"): three ways the
-- old code went wrong, all fixed here:
--  * a model frame drops its model when its window is hidden; reopening showed blank cards
--    because the card thought its mob was still loaded -> load again every time it's shown
--  * the game may not have the mob's look ready the first time (it fetches it) -> try again a
--    moment later, and a second time after that
--  * one mob's zoom and position carried over to the next -> reset the camera each load
local function loaded(m)
  if m.GetModelFileID then
    local ok, f = pcall(m.GetModelFileID, m)
    return ok and f ~= nil and f ~= 0
  end
  return true -- (can't tell: trust it)
end
local function loadModel(b)
  local m, npc = b.model, b.npcShown
  if not (m and npc) then return false end
  if m.ClearModel then pcall(m.ClearModel, m) end
  local ok = pcall(m.SetCreature, m, npc)
  if m.SetPortraitZoom then pcall(m.SetPortraitZoom, m, 0) end
  if m.SetCamDistanceScale then pcall(m.SetCamDistanceScale, m, 1) end
  if m.SetPosition then pcall(m.SetPosition, m, 0, 0, 0) end
  pcall(m.SetFacing, m, m.facing or 0)
  b.hasModel = ok
  return ok
end
-- the game fetches a mob's look it doesn't have yet: try again a moment later if it's still empty
local function retryLater(b, npc)
  if not C.After then return end
  for _, wait in ipairs({ 0.3, 1.5, 4 }) do
    C.After(wait, function()
      if b.npcShown == npc and b:IsVisible() and b.model and not loaded(b.model) then loadModel(b) end
    end)
  end
end
local function setModel(b, npc, earned)
  local m = b.model
  if not m then b.q:Show(); return end
  b.earnedNow = earned
  if b.npcShown ~= npc or not b.hasModel then
    b.npcShown = npc
    m.facing = math.random() * 6.28
    loadModel(b)
    retryLater(b, npc)
  end
  if not b.modelHooked then
    b.modelHooked = true
    b:HookScript("OnShow", function(self)
      if self.npcShown then loadModel(self); retryLater(self, self.npcShown) end
      if self.model then self.model:SetShown(self.hasModel and true or false) end
    end)
  end
  if b.hasModel then m:Show() else m:Hide() end
  -- unearned: a dark shape behind a question mark. (2.4.0: the old fade didn't work in this
  -- client, so unearned mobs showed in full colour; black fog makes a real silhouette.)
  if m.SetModelAlpha then pcall(m.SetModelAlpha, m, earned and 1 or 0.25) end
  if earned then
    if m.ClearFog then pcall(m.ClearFog, m) end
  elseif m.SetFogColor then
    pcall(m.SetFogColor, m, 0.05, 0.04, 0.03); pcall(m.SetFogNear, m, 0); pcall(m.SetFogFar, m, 0.1)
  end
  if earned or not b.hasModel then b.q:SetShown(not earned) else b.q:Show() end
end

local function paint(b, c, clickable)
  b.card, b.clickable = c, clickable
  local earned = c.tier > 0
  local t = CD.TIERS[c.tier]
  b.name:SetText(earned and (CD.Hex(c.tier) .. c.name .. "|r") or (GREY .. "? ? ?|r"))
  b.sub:SetText(string.format("Lvl %s%s", (c.lvl and c.lvl > 1) and tostring(c.lvl) or "?", c.zone and c.zone ~= "?" and ("  ·  " .. c.zone) or ""))
  b.border:SetTexture(MEDIA .. "Cards\\card_border_" .. (earned and c.tier or 0))
  if earned and t.glow > 0 then b.glow:Show(); b.glow:SetVertexColor(t.col[1], t.col[2], t.col[3]); b.glow:SetAlpha(t.glow * 0.9) else b.glow:Hide() end
  setModel(b, c.npc, earned)
  if earned then
    b.plate:Show(); b.num:Show(); b.num:SetText(ROMAN[c.tier])
    b.tier:SetText(CD.Hex(c.tier) .. t.name .. "|r")
  else
    b.plate:Hide(); b.num:Hide(); b.tier:SetText(GREY .. "Not earned yet|r")
  end
  local lo = t and t.at or 0
  local nxt = CD.TIERS[c.tier + 1]
  local frac = nxt and math.max(0, math.min(1, ((c.kills or 0) - lo) / (nxt.at - lo))) or 1
  local col = (nxt and not earned) and { 0.6, 0.6, 0.65 } or (t and t.col or { 0.6, 0.6, 0.65 })
  b.fill:SetColorTexture(col[1], col[2], col[3], 0.95)
  local w = CW - 34
  if frac <= 0.01 then b.fill:Hide() else b.fill:Show(); b.fill:SetWidth(math.max(1, w * frac)) end
  b.kills:SetText(nxt and string.format("%d / %d kills", c.kills or 0, nxt.at) or string.format("%d kills  ·  mastered", c.kills or 0))
  local mine = c.gold ~= nil
  b.goldL:SetShown(mine and earned); b.gold:SetShown(mine and earned); b.dropL:SetShown(mine and earned); b.drop:SetShown(mine and earned)
  if mine and earned then
    b.gold:SetText(GOLD .. C.Money(math.floor((c.gold or 0) + 0.5)) .. "|r" .. GREY .. " earned|r")
    local id = bestDrop(c.npc)
    local nm = id and C.ItemName and C.ItemName(id)
    if not nm and id and GetItemInfo then nm = GetItemInfo(id) end
    b.drop:SetText(nm and (GREY .. "Best: |r" .. nm) or (GREY .. "Best: -|r"))
  end
  b.flame:SetShown(c.hot and true or false)
  b:Show()
end

local function build(p, them)
  local K = C.SheetKit
  local L = K.box(p); L:SetAllPoints(p)
  local title = K.heading(L, them and "Their hot mob cards" or "Hot mob cards", true); title:SetPoint("TOPLEFT", 16, -12)
  local count = K.text(L, "GameFontHighlight"); count:SetPoint("LEFT", title, "RIGHT", 12, 0)
  local state = { sort = "rarity", desc = true, filter = "all", page = 1 }
  local sortBtns, filtBtns = {}, {}
  local function btn(label, w, fn)
    local b = CreateFrame("Button", nil, L, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(b) end
    b:SetSize(w, 20); b:SetText(label); b:SetScript("OnClick", fn); return b
  end
  local sl = K.text(L, "GameFontDisableSmall"); sl:SetPoint("TOPLEFT", 16, -40); sl:SetText("Sort:")
  local prev
  for i, s in ipairs(SORTS) do
    local b = btn(s[2], 58, function()
      if state.sort == s[1] then state.desc = not state.desc else state.sort = s[1]; state.desc = (s[1] ~= "name" and s[1] ~= "zone") end
      state.page = 1; p.refresh()
    end)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("LEFT", sl, "RIGHT", 6, 0) end
    prev = b; sortBtns[s[1]] = b
  end
  local fl = K.text(L, "GameFontDisableSmall"); fl:SetPoint("LEFT", prev, "RIGHT", 18, 0); fl:SetText("Show:")
  prev = nil
  for _, f in ipairs(FILTERS) do
    local b = btn(f[2], 62, function() state.filter = f[1]; state.page = 1; p.refresh() end)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("LEFT", fl, "RIGHT", 6, 0) end
    prev = b; filtBtns[f[1]] = b
  end
  local nextB = btn(">", 26, function() state.page = state.page + 1; p.refresh() end); nextB:SetPoint("TOPRIGHT", -16, -38)
  local pageT = K.text(L, "GameFontHighlightSmall", "CENTER"); pageT:SetPoint("RIGHT", nextB, "LEFT", -6, 0); pageT:SetWidth(70)
  local prevB = btn("<", 26, function() state.page = math.max(1, state.page - 1); p.refresh() end); prevB:SetPoint("RIGHT", pageT, "LEFT", -6, 0)
  local empty = K.text(L, "GameFontHighlight", "CENTER"); empty:SetPoint("CENTER", 0, 0); empty:SetWidth(600)
  if empty.SetWordWrap then empty:SetWordWrap(true) end
  local cards = {}
  local gapX = (848 - 32 - COLS * CW) / (COLS - 1)
  for i = 1, COLS * ROWS do
    local b = makeCard(L)
    local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
    b:SetPoint("TOPLEFT", 16 + col * (CW + gapX), -74 - row * (CH + 26))
    b:Hide(); cards[i] = b
  end
  -- the models turn slowly
  local acc = 0
  L:SetScript("OnUpdate", function(_, el)
    acc = acc + el
    if acc < 0.03 then return end
    for _, b in ipairs(cards) do
      local m = b.model
      if m and b:IsShown() and b.hasModel then m.facing = ((m.facing or 0) + acc * 0.5) % 6.2832; pcall(m.SetFacing, m, m.facing) end
    end
    acc = 0
  end)
  function p.refresh()
    local list
    local who = them and C.UI and C.UI.profileWho
    if them then
      local th = who and CD.Theirs(who)
      if who and (not th or C.Now() - (th.t or 0) > 600) then CD.Ask(who) end
      list = {}
      for _, c in ipairs(th and th.list or {}) do
        local s = C.db.hotSeen and C.db.hotSeen[c.npc]
        local r = C.Hot and C.Hot.byNpc and C.Hot.byNpc[c.npc]
        list[#list + 1] = { npc = c.npc, name = c.name ~= "" and c.name or (s and s.nm) or ("mob " .. c.npc), lvl = c.lvl,
          zone = s and s.area and C.Hot.ZoneName and C.Hot.ZoneName(s.area) or nil, kills = c.kills, tier = c.tier, hot = r and r.tier == "hot" or false }
      end
      title:SetText((C.FullName and C.FullName(who) or tostring(who or "")) .. "'s hot mob cards")
      count:SetText(GREY .. (th and string.format("%d earned", #list) or "asking their Kina...") .. "|r")
    else
      list = CD.Mine()
      local got, all = CD.Count(list)
      count:SetText(string.format("%s%d|r of %d hot mobs collected", GOLD, got, all))
    end
    local shown = {}
    -- 2.2.3 (Taylor: "The search bar does nothing on the cards page"): match the mob's
    -- name, zone, level and rarity
    local q = C.SearchText and C.SearchText()
    if q ~= state.q then state.q = q; state.page = 1 end
    for _, c in ipairs(list) do
      local ok = state.filter == "all" or (state.filter == "earned" and c.tier > 0) or (state.filter == "notyet" and c.tier == 0) or (state.filter == "hot" and c.hot)
      if ok and q then
        local t = CD.TIERS[c.tier]
        ok = C.LooseMatch(q, table.concat({ tostring(c.name or ""), tostring(c.zone or ""), "level " .. tostring(c.lvl or ""),
          t and t.name or "", c.hot and "hot" or "" }, " "))
      end
      if ok then shown[#shown + 1] = c end
    end
    table.sort(shown, sorter(state.sort, state.desc))
    local per = COLS * ROWS
    local pages = math.max(1, math.ceil(#shown / per))
    state.page = math.min(state.page, pages)
    pageT:SetText(string.format("Page %d / %d", state.page, pages))
    prevB:SetEnabled(state.page > 1); nextB:SetEnabled(state.page < pages)
    for k, b in pairs(sortBtns) do local fs = b:GetFontString(); if fs then if k == state.sort then fs:SetTextColor(1, 0.75, 0.2) else fs:SetTextColor(0.85, 0.85, 0.85) end end end
    for k, b in pairs(filtBtns) do local fs = b:GetFontString(); if fs then if k == state.filter then fs:SetTextColor(0.49, 0.99, 0) else fs:SetTextColor(0.85, 0.85, 0.85) end end end
    for i, b in ipairs(cards) do
      local c = shown[(state.page - 1) * per + i]
      if c then paint(b, c, true) else b:Hide() end
    end
    if #shown == 0 then
      empty:Show()
      empty:SetText(them and (GREY .. "No cards to show yet. Their Kina answers when it's online and you've heard from it.|r")
        or (#list == 0 and (GREY .. "Every mob that shows up on Hot Farms gets a card here. Earn one with 30 kills.|r") or (GREY .. "Nothing matches.|r")))
    else empty:Hide() end
  end
  if them then CD.onTheirs = function() if p:IsShown() then p.refresh() end end end
end

if C.RegisterPanel then
  C.RegisterPanel("youCards", function(p) build(p, false) end)
  C.RegisterPanel("themCards", function(p) build(p, true) end)
end
