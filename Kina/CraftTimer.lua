local _, C = ...
-- Kina: the Create All timer (2.5.23).
-- Taylor: "when crafting using "create all", pop up a really cool, profession themed timer ... on how
-- long the particular craft they just did is going to take through the entire batch", and "Make sure
-- the art is art from the game files".
-- A batch is: the game's Create All (or a count above 1), or the same recipe started again right after
-- one finished. The total is the count asked for when Kina sees it, otherwise what you've made plus
-- what your bags can still make. Art: Kina's iron frame, the profession's own icon, the cast bar's
-- spark as the lit fuse, and the item being made at the end of the fuse (all from the game's files).
local CT = {}
C.CraftTimer = CT
local CP = C.CraftPrices
local GOLD, GREY, GREEN = "|cffffc54a", "|cff9d9d9d", "|cff7cfc00"

local THEME = {
  Engineering = { icon = "Interface\\Icons\\Trade_Engineering", r = 0.55, g = 0.40, b = 0.22, verb = "fuse" },
  Alchemy = { icon = "Interface\\Icons\\Trade_Alchemy", r = 0.36, g = 0.79, b = 0.65 },
  Blacksmithing = { icon = "Interface\\Icons\\Trade_BlackSmithing", r = 0.94, g = 0.55, b = 0.15 },
  Tailoring = { icon = "Interface\\Icons\\Trade_Tailoring", r = 0.69, g = 0.66, b = 0.93 },
  Leatherworking = { icon = "Interface\\Icons\\Trade_LeatherWorking", r = 0.62, g = 0.45, b = 0.28 },
  Enchanting = { icon = "Interface\\Icons\\Trade_Engraving", r = 0.62, g = 0.42, b = 0.95 },
  Cooking = { icon = "Interface\\Icons\\INV_Misc_Food_15", r = 0.94, g = 0.62, b = 0.15 },
  ["First Aid"] = { icon = "Interface\\Icons\\Spell_Holy_SealOfSacrifice", r = 0.85, g = 0.3, b = 0.3 },
  Mining = { icon = "Interface\\Icons\\Trade_Mining", r = 0.6, g = 0.6, b = 0.62 },
}
local DEFAULT = { icon = "Interface\\Icons\\INV_Misc_Gear_01", r = 0.8, g = 0.65, b = 0.3 }

local function now() return GetTime and GetTime() or 0 end
function CT.On() return not (C.settings and C.settings.craftTimer == false) end

-- what your bags can still make of a recipe
function CT.CanMake(r)
  if not (r and r.reagents and GetItemCount) then return nil end
  local n
  for id, q in pairs(r.reagents) do
    local have = GetItemCount(id) or 0
    local k = math.floor(have / math.max(1, q))
    if not n or k < n then n = k end
  end
  return n
end

local batch -- { r, spell, total, done, secs, started, castAt, net, stopped }
local f
local function fmt(t)
  t = math.max(0, math.floor(t + 0.5))
  if t >= 3600 then return string.format("%d:%02d:%02d", math.floor(t / 3600), math.floor(t / 60) % 60, t % 60) end
  return string.format("%d:%02d", math.floor(t / 60), t % 60)
end
local function clock(secsFromNow)
  local t = math.floor((time and time() or 0) + secsFromNow)
  return date and date("%I:%M %p", t):gsub("^0", "") or "?"
end

local function build()
  if f then return f end
  f = CreateFrame("Frame", "KinaCraftTimer", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(330, 150); f:SetFrameStrata("HIGH"); f:SetClampedToScreen(true)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local x, y = self:GetCenter(); local ux, uy = UIParent:GetCenter()
    if x and ux and C.settings then C.settings.craftTimerPos = { math.floor(x - ux + 0.5), math.floor(y - uy + 0.5) } end
  end)
  if C.Skin and C.Skin.Panel then pcall(C.Skin.Panel, f, 6)
  elseif f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.07, 0.06, 0.05, 0.95); f:SetBackdropBorderColor(0.6, 0.48, 0.3, 1)
  end
  f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(22, 22); f.icon:SetPoint("TOPLEFT", 14, -12)
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); f.title:SetPoint("LEFT", f.icon, "RIGHT", 8, 0); f.title:SetPoint("RIGHT", f, "RIGHT", -34, 0)
  f.title:SetJustifyH("LEFT"); f.title:SetWordWrap(false)
  f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); f.close:SetPoint("TOPRIGHT", 2, 2); f.close:SetScale(0.8)
  f.close:SetScript("OnClick", function() CT.Hide(true) end)
  f.big = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge"); f.big:SetPoint("TOPLEFT", 16, -42)
  if C.Cos and C.Cos.Font then pcall(C.Cos.Font, f.big, 26, "") end
  f.big:SetTextColor(1, 0.91, 0.69)
  f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); f.sub:SetPoint("LEFT", f.big, "RIGHT", 10, -2); f.sub:SetTextColor(0.7, 0.6, 0.42)
  -- the fuse: a bar that burns from right to left toward the item, with the cast bar's spark
  f.bar = CreateFrame("StatusBar", nil, f)
  f.bar:SetPoint("TOPLEFT", 16, -78); f.bar:SetPoint("TOPRIGHT", -48, -78); f.bar:SetHeight(10)
  f.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  f.bar:SetMinMaxValues(0, 1); f.bar:SetValue(1)
  -- (the unburnt fuse is the part between the spark and the item: it fills from the right)
  if f.bar.SetReverseFill then f.bar:SetReverseFill(true) end
  f.bar.bg = f.bar:CreateTexture(nil, "BACKGROUND"); f.bar.bg:SetAllPoints(); f.bar.bg:SetColorTexture(0.12, 0.1, 0.08, 0.9)
  f.spark = f.bar:CreateTexture(nil, "OVERLAY"); f.spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
  f.spark:SetSize(26, 34); if f.spark.SetBlendMode then f.spark:SetBlendMode("ADD") end
  f.goal = f:CreateTexture(nil, "ARTWORK"); f.goal:SetSize(26, 26); f.goal:SetPoint("LEFT", f.bar, "RIGHT", 8, 0)
  f.rows = {}
  for i = 1, 3 do
    local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); l:SetPoint("TOPLEFT", 16, -96 - (i - 1) * 15); l:SetJustifyH("LEFT")
    local r = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r:SetPoint("TOPRIGHT", -16, -96 - (i - 1) * 15); r:SetJustifyH("RIGHT")
    f.rows[i] = { l = l, r = r }
  end
  local acc = 0
  f:SetScript("OnUpdate", function(_, el)
    acc = acc + (el or 0)
    if acc < 0.1 then return end
    acc = 0
    CT.Draw()
  end)
  f:Hide()
  return f
end

local function place()
  local p = C.settings and C.settings.craftTimerPos
  f:ClearAllPoints()
  if p then f:SetPoint("CENTER", UIParent, "CENTER", p[1], p[2]) else f:SetPoint("CENTER", UIParent, "CENTER", 0, -210) end
end

function CT.Remaining()
  if not batch then return 0 end
  local left = (batch.total - batch.done) * batch.secs
  if batch.castAt and not batch.stopped then left = left - math.min(batch.secs, now() - batch.castAt) end
  return math.max(0, left)
end

function CT.Draw()
  if not (f and batch) then return end
  local th = THEME[batch.r.prof or ""] or DEFAULT
  local total, done = batch.total, batch.done
  local cur = (batch.castAt and not batch.stopped) and math.min(1, (now() - batch.castAt) / math.max(0.1, batch.secs)) or 0
  local frac = math.min(1, (done + cur) / math.max(1, total))
  f.bar:SetValue(1 - frac) -- (the fuse burns down toward the item)
  local w = f.bar:GetWidth() or 0
  f.spark:ClearAllPoints(); f.spark:SetPoint("CENTER", f.bar, "LEFT", w * frac, 0)
  f.spark:SetShown(not batch.stopped and done < total)
  if batch.stopped then
    f.big:SetText(done >= total and "Done" or "Stopped")
    f.sub:SetText(done >= total and "the whole batch is made" or "the batch stopped")
  else
    local left = CT.Remaining()
    f.big:SetText(fmt(left))
    f.sub:SetText("left in this batch")
  end
  local rows = {
    { "Made", "|cffffffff" .. done .. " of " .. total .. "|r" },
    { "Each craft", "|cffffffff" .. (CP and CP.Secs and CP.Secs(batch.secs) or (math.floor(batch.secs + 0.5) .. "s")) .. "|r"
      .. (not batch.stopped and ("   " .. GREY .. "done at|r |cffffffff" .. clock(CT.Remaining()) .. "|r") or "") },
  }
  if batch.net then
    local all = batch.net * total
    rows[3] = { "Worth when sold", GREEN .. "+" .. C.Money(math.floor(all)) .. (batch.perHour and (" · ~" .. CP.PerHour(batch.perHour) .. "/hr") or "") .. "|r" }
  end
  for i, row in ipairs(f.rows) do
    local v = rows[i]
    row.l:SetText(v and (GREY .. v[1] .. "|r") or ""); row.r:SetText(v and v[2] or "")
  end
  f.bar:SetStatusBarColor(th.r, th.g, th.b, 1)
end

function CT.Start(r, total)
  if not (r and CT.On()) then return end
  local secs = CP and CP.CraftSecs and CP.CraftSecs(r) or 3
  build()
  local th = THEME[r.prof or ""] or DEFAULT
  batch = { r = r, spell = r.spell, total = math.max(1, total or 1), done = 0, secs = secs, started = now() }
  local x = CP and CP.Recipe and CP.Recipe(r)
  if x and x.verdict and x.verdict.kind == "sell" then
    batch.net = x.verdict.net * ((CP.Yield and CP.Yield(r)) or math.max(1, r.n or 1)) -- (per craft: a craft can make several)
    batch.perHour = (secs > 0) and (batch.net / secs * 3600) or nil
  end
  f.icon:SetTexture(th.icon)
  -- (the item's icon: whichever way this client offers it)
  local out
  if r.out then
    if C_Item and C_Item.GetItemIconByID then local ok, ic = pcall(C_Item.GetItemIconByID, r.out); if ok then out = ic end end
    if not out and GetItemIcon then local ok, ic = pcall(GetItemIcon, r.out); if ok then out = ic end end
    if not out and GetItemInfo then local ok, _, _, _, _, _, _, _, _, _, ic = pcall(GetItemInfo, r.out); if ok then out = ic end end
  end
  f.goal:SetTexture(out or "Interface\\Icons\\Spell_Fire_Fire")
  f.title:SetText("|TInterface\\AddOns\\Kina\\Media\\KinaLogo:14:14:0:0|t " .. GOLD .. "Create All|r  " .. (r.name or "this recipe"))
  place()
  f:SetAlpha(1)
  f:Show()
  CT.Draw()
end
function CT.Hide(now_)
  batch = nil
  if f then f:Hide() end
end
function CT.Batch() return batch end

-- the game's own Create All / craft-a-count calls, when this client has them
local asked -- { spell or index, count, at }
local function noteAsk(count) if (tonumber(count) or 0) > 1 then asked = { count = tonumber(count), at = now() } end end
if hooksecurefunc then
  if DoTradeSkill then pcall(hooksecurefunc, "DoTradeSkill", function(_, count) noteAsk(count) end) end
  if C_TradeSkillUI and C_TradeSkillUI.CraftRecipe then pcall(hooksecurefunc, C_TradeSkillUI, "CraftRecipe", function(_, count) noteAsk(count) end) end
end

local lastDone, lastSpell
C.On("UNIT_SPELLCAST_START", function(_, unit, _, spellID)
  if unit ~= "player" or not spellID then return end
  local cat = C.RecipeCatalog and C.RecipeCatalog()
  local r = cat and cat[spellID]
  if not r then return end
  r.spell = r.spell or spellID
  if batch and batch.spell == spellID and not batch.stopped then batch.castAt = now(); return end
  local t = now()
  local count
  if asked and t - asked.at < 3 then count = asked.count end
  asked = nil
  -- (no count from the game: the same recipe again right after one finished is a batch too)
  local again = lastSpell == spellID and lastDone and (t - lastDone) < 2.5
  if count then
    CT.Start(r, count)
    if batch then batch.castAt = t end
  elseif again then
    -- (one already made; the bags still hold enough for the one starting now and the rest)
    local can = CT.CanMake(r) or 1
    CT.Start(r, 1 + math.max(1, can))
    if batch then batch.castAt = t; batch.done = 1; batch.lastOk = lastDone end
  end
end)
C.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
  if unit ~= "player" then return end
  if batch and spellID == batch.spell then
    batch.done = batch.done + 1
    batch.castAt = nil
    -- (measured: the real time from one craft to the next, gaps included, beats the cast time alone)
    local t = now()
    if batch.lastOk then
      local iv = t - batch.lastOk
      if iv > 0.3 and iv < 120 then
        batch.ivN = (batch.ivN or 0) + 1
        batch.iv = (batch.iv or iv) + (iv - (batch.iv or iv)) / batch.ivN
        batch.secs = batch.iv
      end
    end
    batch.lastOk = t
    if batch.done >= batch.total then
      batch.stopped = true
      CT.Draw()
      if C.After then C.After(6, function() if batch and batch.stopped then CT.Hide() end end) end
    end
  end
  lastSpell, lastDone = spellID, now()
end)
local function stopped(_, unit, _, spellID)
  if unit ~= "player" or not batch or spellID ~= batch.spell or batch.stopped then return end
  -- (a stop between two crafts of a running batch is normal; one that doesn't pick up again ends it)
  local seen = batch.done
  if C.After then
    C.After(2.5, function()
      if batch and not batch.stopped and batch.done == seen and not batch.castAt then
        batch.stopped = true; CT.Draw()
        C.After(6, function() if batch and batch.stopped then CT.Hide() end end)
      end
    end)
  end
  batch.castAt = nil
end
C.On("UNIT_SPELLCAST_INTERRUPTED", stopped)
C.On("UNIT_SPELLCAST_FAILED", stopped)
