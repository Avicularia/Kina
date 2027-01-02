-- Kina







local _, C = ...
local GetItemInfo, GetItemIcon = C.GetItemInfo, C.GetItemIcon
local GP = {}
C.GatherPicker = GP

local PROFS = { herbs = "Herbalism", ores = "Mining" }
local W, H, ROWS = 780, 680, 14
local f, fly
local tab, sortBy = "herbs", "skill"

local function MN() return C.MinimapNodes end
local function txt(parent, size, layer)
  local s = C.Text(parent, layer or "OVERLAY", "GameFontHighlight")
  if size and C.Cos and C.Cos.Font then pcall(C.Cos.Font, s, size) end
  return s
end
local function hex(c) return string.format("%02x%02x%02x", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255)) end
local function money(cp)
  if not cp then return "|cff9d9d9dnever listed|r" end
  local g, s, c = math.floor(cp / 10000), math.floor(cp / 100) % 100, cp % 100
  if g > 0 then return string.format("|cffffd100%dg|r |cffd6d6de%02ds|r", g, s) end
  if s > 0 then return string.format("|cffd6d6de%ds|r |cffe0915a%02dc|r", s, c) end
  return string.format("|cffe0915a%dc|r", c)
end
local function btn(parent, label, w, h, fn)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, h or 24); b:SetText(label)
  b:SetScript("OnClick", fn)
  if C.Skin and C.Skin.Button then pcall(C.Skin.Button, b) end
  return b
end


local function recipesUsing(item)
  local cp = C.CraftPrices
  local cat = C.RecipeCatalog and C.RecipeCatalog() or {}
  local out = {}
  for spell, r in pairs(cat) do
    if type(r) == "table" and type(r.reagents) == "table" and r.reagents[item] and r.out then
      local ok, x = pcall(cp.Recipe, r)
      if ok and x then
        local sl = x.sells and x.sells[1]
        out[#out + 1] = { name = (GetItemInfo and GetItemInfo(r.out)) or r.name or ("item " .. r.out), out = r.out,
          profit = (sl and x.cost) and (sl.net - x.cost) or nil, price = sl and sl.price or nil }
      end
    end
  end
  return out
end
local function zonesFor(item)
  local pts = C.Data and C.Data.nodePoints or {}
  local t = {}
  for area, items in pairs(pts) do
    local n = 0
    for k, s in pairs(items) do
      if C.Gather.KeyOf(k) == item then for _ in s:gmatch("%d+,%d+") do n = n + 1 end end
    end
    if n > 0 then
      local name = C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(area)
      t[#t + 1] = { name = name or ("zone " .. area), n = n }
    end
  end
  table.sort(t, function(a, b) return a.n > b.n end)
  return t
end
function GP.Flyout(item)
  if not f then return end
  if not fly then
    fly = CreateFrame("Frame", "KinaGatherFlyout", f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    fly:SetSize(300, H); fly:SetPoint("TOPLEFT", f, "TOPRIGHT", 6, 0)
    if C.Skin and C.Skin.Frame then pcall(C.Skin.Frame, fly, 20) end
    fly.icon = fly:CreateTexture(nil, "ARTWORK"); fly.icon:SetSize(40, 40); fly.icon:SetPoint("TOPLEFT", 22, -24)
    fly.name = txt(fly, 16); fly.name:SetPoint("TOPLEFT", fly.icon, "TOPRIGHT", 10, -2)
    fly.sub = txt(fly, 11); fly.sub:SetPoint("TOPLEFT", fly.name, "BOTTOMLEFT", 0, -3)
    fly.body = txt(fly, 12); fly.body:SetPoint("TOPLEFT", 22, -78); fly.body:SetWidth(256); fly.body:SetJustifyH("LEFT")
    if fly.body.SetSpacing then fly.body:SetSpacing(3) end
    fly.chart = btn(fly, "Price chart", 120, 24, function() if C.PriceHist and C.PriceHist.Show and fly.item then pcall(C.PriceHist.Show, fly.item, { anchor = fly }) end end)
    fly.chart:SetPoint("BOTTOMLEFT", 22, 22)
    fly.close = btn(fly, "Close", 80, 24, function() fly:Hide(); if C.PriceHist and C.PriceHist.Hide then pcall(C.PriceHist.Hide) end end)
    fly.close:SetPoint("BOTTOMRIGHT", -22, 22)
  end
  fly.item = item
  local prof = PROFS[tab]
  local it
  for _, x in ipairs(MN().ItemsOf(prof)) do if x.item == item then it = x end end
  local sk = MN().Skill(prof)
  local col = MN().COLORS[MN().Color(sk, it and it.skill or 0)]
  fly.icon:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)) or (GetItemIcon and GetItemIcon(item)) or nil)
  fly.name:SetText("|cffffe1a1" .. ((GetItemInfo and GetItemInfo(item)) or (it and it.name) or "?") .. "|r")
  fly.sub:SetText(string.format("%s |cff%s%d|r", prof, hex(col), it and it.skill or 0))
  local L = {}
  local p, where, old = MN().Price(item)
  L[#L + 1] = "|cffc9963fPRICE|r"
  L[#L + 1] = string.format("Sells for %s %s", money(p), where == "vendor" and "|cff7fb8ff(vendor)|r" or (old and "|cffc9963f(AH, last seen)|r" or "|cff9d9d9d(AH)|r"))
  local v = GetItemInfo and select(11, GetItemInfo(item))
  if tonumber(v) and v > 0 and where ~= "vendor" then L[#L + 1] = "Vendor pays " .. money(v) end
  local rs = recipesUsing(item)
  table.sort(rs, function(a, b) return (a.profit or -1e12) > (b.profit or -1e12) end)
  L[#L + 1] = " "; L[#L + 1] = "|cffc9963fTURN IT INTO: MOST PROFIT|r"
  local n = 0
  for _, r in ipairs(rs) do
    if r.profit and n < 3 then n = n + 1
      L[#L + 1] = string.format("%s  %s", r.name, r.profit >= 0 and ("|cff4fe03a+" .. C.Money(r.profit) .. "|r") or ("|cffff5050-" .. C.Money(-r.profit) .. "|r"))
    end
  end
  if n == 0 then L[#L + 1] = "|cff9d9d9dno recipe with prices yet|r" end
  table.sort(rs, function(a, b) return (a.price or -1) > (b.price or -1) end)
  L[#L + 1] = " "; L[#L + 1] = "|cffc9963fTURN IT INTO: SELLS FOR THE MOST|r"
  n = 0
  for _, r in ipairs(rs) do if r.price and n < 3 then n = n + 1; L[#L + 1] = string.format("%s  %s", r.name, money(r.price)) end end
  if n == 0 then L[#L + 1] = "|cff9d9d9dno recipe with prices yet|r" end
  L[#L + 1] = " "; L[#L + 1] = "|cffc9963fWHERE IT " .. (tab == "herbs" and "GROWS" or "SPAWNS") .. "|r"
  local zs = zonesFor(item)
  for i = 1, math.min(3, #zs) do L[#L + 1] = string.format("%s |cff9d9d9d%d spots|r", zs[i].name, zs[i].n) end
  if #zs == 0 then L[#L + 1] = "|cff9d9d9dno known spots|r" end
  fly.body:SetText(table.concat(L, "\n"))
  fly:Show()
end


local rows = {}
local dirty = false
local function build()
  f = CreateFrame("Frame", "KinaGatherPicker", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(W, H); f:SetFrameStrata("DIALOG")
  if C.Skin and C.Skin.Frame then pcall(C.Skin.Frame, f, 24) end
  if not (C.Skin and C.Skin.On and C.Skin.On()) and f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32, insets = { left = 8, right = 8, top = 8, bottom = 8 } })
  end
  if UISpecialFrames then table.insert(UISpecialFrames, "KinaGatherPicker") end



  local handle = CreateFrame("Frame", nil, f)
  handle:SetPoint("TOPLEFT", 4, -2); handle:SetPoint("TOPRIGHT", -56, -2); handle:SetHeight(48)
  handle:SetFrameLevel(f:GetFrameLevel() + 20)
  if C.RestorePos then pcall(C.RestorePos, f, "gatherPick", "CENTER", -120, 20) end
  C.MakeDraggable(f, "gatherPick", handle)
  local function edge(p1, p2, w, h)
    local e = CreateFrame("Frame", nil, f)
    e:SetPoint(p1, f, p1, 0, 0); e:SetPoint(p2, f, p2, 0, 0)
    if w then e:SetWidth(w) end; if h then e:SetHeight(h) end
    e:SetFrameLevel(f:GetFrameLevel() + 20)
    C.DragBy(f, e)
  end
  edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 10); edge("TOPLEFT", "BOTTOMLEFT", 10, nil); edge("TOPRIGHT", "BOTTOMRIGHT", 10, nil)

  f.title = txt(f, 18); f.title:SetPoint("TOPLEFT", 28, -24); f.title:SetText("|cffffe1a1KINA GATHERING NODES|r")
  if f.title.SetWordWrap then f.title:SetWordWrap(false) end
  f.x = btn(f, "X", 28, 26, function() GP.Close() end); f.x:SetPoint("TOPRIGHT", -20, -18); f.x:SetFrameLevel(f:GetFrameLevel() + 50)

  f.tabs = {}
  for i, k in ipairs({ "herbs", "ores" }) do
    local b = btn(f, k == "herbs" and "Herbs" or "Ores", 110, 26, function() tab = k; if fly then fly:Hide() end; GP.Refresh() end)
    b:SetPoint("TOPLEFT", 28 + (i - 1) * 116, -58)
    if C.Skin and C.Skin.Tab then pcall(C.Skin.Tab, b) end
    f.tabs[k] = b
  end
  f.count = txt(f, 12); f.count:SetPoint("LEFT", f.tabs.ores, "RIGHT", 16, 0); f.count:SetPoint("RIGHT", f, "RIGHT", -28, 0)
  f.count:SetJustifyH("RIGHT"); if f.count.SetWordWrap then f.count:SetWordWrap(false) end

  f.modes = {}
  local ml = { { "level", "Auto: level", 100 }, { "price", "Auto: price", 100 }, { "manual", "Manual", 80 } }
  local x = 28
  for _, m in ipairs(ml) do
    local b = btn(f, m[2], m[3], 26, function() MN().SetMode(PROFS[tab], m[1]); dirty = true end)
    b:SetPoint("TOPLEFT", x, -92); x = x + m[3] + 4
    f.modes[m[1]] = b
  end
  x = x + 8
  f.showAll = btn(f, "Show all", 80, 26, function() MN().SetAll(PROFS[tab], true); dirty = true end); f.showAll:SetPoint("TOPLEFT", x, -92); x = x + 84
  f.hideAll = btn(f, "Hide all", 80, 26, function() MN().SetAll(PROFS[tab], false); dirty = true end); f.hideAll:SetPoint("TOPLEFT", x, -92); x = x + 92
  f.sortSkill = btn(f, "Sort: skill", 86, 26, function() sortBy = "skill"; GP.Refresh() end); f.sortSkill:SetPoint("TOPLEFT", x, -92); x = x + 90
  f.sortPrice = btn(f, "Sort: price", 86, 26, function() sortBy = "price"; GP.Refresh() end); f.sortPrice:SetPoint("TOPLEFT", x, -92)

  f.banner = txt(f, 12); f.banner:SetPoint("TOPLEFT", 30, -128); f.banner:SetWidth(W - 60); f.banner:SetJustifyH("LEFT")
  if f.banner.SetMaxLines then f.banner:SetMaxLines(2) end
  local colW = (W - 56 - 14) / 2
  for i = 1, ROWS * 2 do
    local col, r = math.floor((i - 1) / ROWS), (i - 1) % ROWS
    local row = CreateFrame("Button", nil, f)
    row:SetSize(colW, 28); row:SetPoint("TOPLEFT", 28 + col * (colW + 14), -170 - r * 30)
    local line = row:CreateTexture(nil, "BACKGROUND"); line:SetHeight(1); line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT")
    line:SetColorTexture(0.79, 0.59, 0.25, 0.25)
    row.hl = row:CreateTexture(nil, "BACKGROUND"); row.hl:SetAllPoints(); row.hl:SetColorTexture(1, 0.8, 0.4, 0.08); row.hl:Hide()
    row.ck = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate"); row.ck:SetSize(22, 22); row.ck:SetPoint("LEFT", 0, 0)
    row.ck:SetScript("OnClick", function(self) if row.item then MN().Toggle(PROFS[tab], row.item, IsShiftKeyDown and IsShiftKeyDown()); dirty = true end end)
    row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(22, 22); row.icon:SetPoint("LEFT", 26, 0)
    row.skill = txt(row, 12); row.skill:SetPoint("RIGHT", -4, 0); row.skill:SetWidth(34); row.skill:SetJustifyH("RIGHT")
    row.price = txt(row, 11); row.price:SetPoint("RIGHT", row.skill, "LEFT", -6, 4); row.price:SetWidth(90); row.price:SetJustifyH("RIGHT")
    if row.price.SetWordWrap then row.price:SetWordWrap(false) end
    row.age = txt(row, 9); row.age:SetPoint("TOPRIGHT", row.price, "BOTTOMRIGHT", 0, -1)
    row.name = txt(row, 12); row.name:SetPoint("LEFT", 54, 0); row.name:SetPoint("RIGHT", row.price, "LEFT", -6, -4); row.name:SetJustifyH("LEFT")
    if row.name.SetWordWrap then row.name:SetWordWrap(false) end
    row:SetScript("OnClick", function() if row.item then GP.Flyout(row.item) end end)
    row:SetScript("OnEnter", function() row.hl:Show() end); row:SetScript("OnLeave", function() row.hl:Hide() end)
    rows[i] = row
  end

  f.refresh = btn(f, "Refresh minimap icons", 180, 26, function() GP.Apply() end)
  f.refresh:SetPoint("BOTTOMRIGHT", -28, 24)
  f.legend = txt(f, 11); f.legend:SetPoint("BOTTOMLEFT", 30, 24); f.legend:SetPoint("BOTTOMRIGHT", f.refresh, "BOTTOMLEFT", -14, 0)
  f.legend:SetJustifyH("LEFT"); if f.legend.SetMaxLines then f.legend:SetMaxLines(3) end
  f.legend:SetText(string.format("Skill: |cff%salways a skill-up|r  |cff%susually|r  |cff%ssometimes|r  |cff%snone|r  |cff%stoo high|r\n|cff9d9d9dPrice: AH or vendor, whichever pays more. Click a name for its uses.|r",
    hex(MN().COLORS.o), hex(MN().COLORS.y), hex(MN().COLORS.g), hex(MN().COLORS.gr), hex(MN().COLORS.r)))
  f:SetScript("OnHide", function() if dirty then GP.Apply() end; if fly then fly:Hide() end end)
  f:Hide()
end


function GP.Apply()
  dirty = false
  if MN() and MN().RefreshNow then MN().RefreshNow() end
  if f and f.refresh then f.refresh:SetText("Minimap refreshed"); if C.After then C.After(1.5, function() if f and f.refresh then f.refresh:SetText("Refresh minimap icons") end end) end end
end
function GP.MarkDirty() dirty = true end
function GP.Close() if f then f:Hide() end; if dirty then GP.Apply() end end

function GP.Refresh()
  if not (f and f:IsShown()) then return end
  local M = MN()
  local prof = PROFS[tab]
  local g = M.Cfg(prof)
  local sk = M.Skill(prof)
  local allowed = M.Allowed(prof)
  for k, b in pairs(f.tabs) do if k == tab then b:LockHighlight() else b:UnlockHighlight() end end
  for k, b in pairs(f.modes) do if k == g.mode then b:LockHighlight() else b:UnlockHighlight() end end
  if sortBy == "skill" then f.sortSkill:LockHighlight(); f.sortPrice:UnlockHighlight() else f.sortPrice:LockHighlight(); f.sortSkill:UnlockHighlight() end
  f.refresh:SetText(dirty and "|cff9dff7aRefresh minimap icons|r" or "Refresh minimap icons")
  local items = M.ItemsOf(prof)
  for _, it in ipairs(items) do it.p, it.where, it.old = M.Price(it.item) end
  if sortBy == "price" then table.sort(items, function(a, b) return (a.p or 0) > (b.p or 0) end) end
  local on = 0
  for i, row in ipairs(rows) do
    local it = items[i]
    row.item = it and it.item
    if it then
      local shown = allowed[it.item] and true or false
      if shown then on = on + 1 end
      row.ck:SetChecked(shown)
      row.icon:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(it.item)) or (GetItemIcon and GetItemIcon(it.item)) or nil)
      local nm = (GetItemInfo and GetItemInfo(it.item)) or it.name:gsub(" Mineral Vein$", ""):gsub(" Vein$", ""):gsub(" Deposit$", "")
      row.name:SetText(shown and nm or ("|cff9d9d9d" .. nm .. "|r"))
      row.price:SetText(money(it.p))
      row.age:SetText(it.where == "vendor" and "|cff7fb8ffvendor|r" or (it.old and "|cffc9963fAH · last seen|r" or (it.p and "|cff9d9d9dAH|r" or "")))
      local c = M.COLORS[M.Color(sk, it.skill)]
      row.skill:SetText(string.format("|cff%s%d|r", hex(c), it.skill))
      row:Show()
    else row:Hide() end
  end
  local noun = tab == "herbs" and "herbs" or "ores"
  f.count:SetText(string.format("|cffffd24a%d of %d|r on your minimap · %s |cffffd24a%s|r", on, #items, prof, sk and tostring(sk) or "not on this character"))
  local b
  if not sk then b = "|cffff9f1aThis character doesn't have " .. prof .. ",|r so nothing from this list shows on its minimap. Your picks are saved and apply on any character that has it."
  elseif M.HandedOver(prof) then b = "|cffffd24a" .. prof .. " " .. sk .. ": you've maxed it.|r Auto: level has nothing left to show, so tick the " .. noun .. " you want, or switch to Auto: price for the ten most valuable."
  elseif g.mode == "level" then b = "|cff9dff7aAuto: level.|r Showing the " .. noun .. " that can still raise your " .. prof .. " (orange, yellow, green), up to your skill. It moves with you: one joins when your skill reaches it and leaves when it turns grey. Tick any to choose by hand."
  elseif g.mode == "price" then b = "|cff9dff7aAuto: price.|r Showing the ten most valuable " .. noun .. " your " .. prof .. " can gather, re-picked as prices move and your skill grows. Works at max skill too."
  else b = "|cffffd24aManual.|r Only the " .. noun .. " you tick show. Shift-click one to show just that one." end
  f.banner:SetText(b)
  if fly and fly:IsShown() and fly.item then GP.Flyout(fly.item) end
end

function GP.Open(which)
  if not f then build() end
  if which == "herbs" or which == "ores" then tab = which
  else
    local M = MN()
    if not M.Skill("Herbalism") and M.Skill("Mining") then tab = "ores" end
  end
  f:Show(); if C.RaiseKina then C.RaiseKina(f) end
  if C.NetPrices and C.NetPrices.AskProf then pcall(C.NetPrices.AskProf, true) end
  GP.Refresh()
end
function GP.Shown() return f and f:IsShown() or false end


local told = {}
function GP.CheckMaxed()
  local M = MN()
  if not (M and C.db) then return end
  for k, prof in pairs(PROFS) do
    if M.HandedOver(prof) and not next(M.Cfg(prof).pick) and not told[prof] then
      told[prof] = true
      if C.Print then C.Print(prof .. " is maxed: choose which " .. k .. " show on your minimap with /kina gather (or the widget's side button).") end
    end
  end
end
