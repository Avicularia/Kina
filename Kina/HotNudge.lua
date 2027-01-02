-- Kina







local _, C = ...
local N = {}
C.HotNudge = N
N.NEAR_YD = 350
N.SHOW_FOR = 120
N.RECENT = 20

local GOLD, GREY, ORANGE = "|cffffc54a", "|cff9d9d9d", "|cffff7a1a"

local function db()
  C.db.hotNudge = type(C.db.hotNudge) == "table" and C.db.hotNudge or {}
  local d = C.db.hotNudge
  local today = date and date("%Y-%m-%d") or "?"
  if d.day ~= today then d.day, d.kills, d.gold = today, 0, 0 end
  d.recent = type(d.recent) == "table" and d.recent or {}
  return d
end
local function enabled() return not (C.settings and C.settings.hotNudgeOff) end





function N.NoteKill(npc)
  local H = C.Hot
  if not (H and npc) then return end
  local r = H.Info(npc)
  local v = r and not r.hideValue and r.value
  if not v then return end
  local d = db()
  table.insert(d.recent, math.floor(v + 0.5))
  while #d.recent > N.RECENT do table.remove(d.recent, 1) end
  if r.tier and not r.hideValue then d.kills = (d.kills or 0) + 1; d.gold = (d.gold or 0) + v end
end
function N.RecentAverage()
  local d = db()
  if #d.recent < 5 then return nil end
  local s = 0
  for _, v in ipairs(d.recent) do s = s + v end
  return s / #d.recent, #d.recent
end
function N.Today()
  local d = db()
  return d.kills or 0, d.gold or 0
end
function N.TodayText()
  local k, g = N.Today()
  if k == 0 then return nil end
  return string.format("Today: %d kill%s, %s", k, k == 1 and "" or "s", C.Money(math.floor(g + 0.5)))
end


local function yardsBetween(map, x1, y1, x2, y2)
  if C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
    local ok, _, a = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x1, y1))
    local ok2, _, b = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x2, y2))
    if ok and ok2 and a and b and a.GetXY and b.GetXY then
      local ax, ay = a:GetXY(); local bx, by = b:GetXY()
      return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
    end
  end

  return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2) * 1000
end
local DIRS = { "E", "NE", "N", "NW", "W", "SW", "S", "SE" }
local function direction(px, py, x, y)
  local a = math.atan2(-(y - py), x - px)
  local i = math.floor(((a / (2 * math.pi)) * 8 + 0.5)) % 8
  return DIRS[i + 1]
end

local function quiet()
  if InCombatLockdown and InCombatLockdown() then return true end
  if UnitAffectingCombat and UnitAffectingCombat("player") then return true end
  if IsInInstance then local inI = IsInInstance(); if inI then return true end end
  if IsResting and IsResting() then return true end
  if UnitOnTaxi and UnitOnTaxi("player") then return true end
  return false
end

local seen = {}
local hidden = {}
local zoneKey

function N.Nearest()
  local H = C.Hot
  if not H then return nil end
  local map, px, py = C.PlayerPos()
  if not (map and px) then return nil end
  local L = (UnitLevel and UnitLevel("player")) or 1
  local best, bd
  for _, r in ipairs(H.List()) do
    if r.tier == "hot" and r.lvl >= L - 3 and r.lvl <= L + 3 and not hidden[r.npc] and H.Shown(r) then
      local s = H.Spot(r.npc)
      if s and s.map == map and s.x then
        local d = yardsBetween(map, px, py, s.x, s.y)
        if d <= N.NEAR_YD and (not bd or d < bd) then best, bd = { row = r, spot = s, yd = d, dir = direction(px, py, s.x, s.y) }, d end
      end
    end
  end
  return best
end


local f
local function build()
  if f then return f end
  f = CreateFrame("Button", "KinaHotNearby", UIParent)
  f:SetSize(260, 46); f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true)
  f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.06, 0.045, 0.03, 0.72)
  local edge = f:CreateTexture(nil, "BORDER"); edge:SetPoint("TOPLEFT"); edge:SetPoint("BOTTOMLEFT"); edge:SetWidth(2); edge:SetColorTexture(1, 0.48, 0.1, 0.9)
  local logo = f:CreateTexture(nil, "ARTWORK"); logo:SetSize(22, 22); logo:SetPoint("LEFT", 6, 0)
  logo:SetTexture("Interface\\AddOns\\Kina\\Media\\KinaLogo")
  f.l1 = C.Text(f, "OVERLAY", "GameFontNormalSmall"); f.l1:SetPoint("TOPLEFT", 34, -5); f.l1:SetPoint("TOPRIGHT", -6, -5); f.l1:SetJustifyH("LEFT")
  f.l2 = C.Text(f, "OVERLAY", "GameFontHighlightSmall"); f.l2:SetPoint("TOPLEFT", f.l1, "BOTTOMLEFT", 0, -2); f.l2:SetPoint("TOPRIGHT", f.l1, "BOTTOMRIGHT", 0, -2); f.l2:SetJustifyH("LEFT")
  f.l3 = C.Text(f, "OVERLAY", "GameFontDisableSmall"); f.l3:SetPoint("TOPLEFT", f.l2, "BOTTOMLEFT", 0, -2); f.l3:SetPoint("TOPRIGHT", f.l2, "BOTTOMRIGHT", 0, -2); f.l3:SetJustifyH("LEFT")
  for _, fs in ipairs({ f.l1, f.l2, f.l3 }) do if fs.SetWordWrap then fs:SetWordWrap(false) end end
  local hl = f:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.8, 0.4, 0.07)
  f:SetScript("OnClick", function(self, btn)
    local n = self.npc
    if not n then return end
    if btn == "RightButton" then hidden[n] = true; self:Hide(); return end
    if C.Hot then C.Hot.Waypoint(n) end
  end)
  f:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText("Hot mob nearby")
    GameTooltip:AddLine("Worth tagging on your way: it pays far more per kill than most mobs at this level.", 1, 1, 1, true)
    GameTooltip:AddLine("Click: waypoint to where it spawns thickest.  Right-click: hide it for this zone.", 0.7, 0.7, 0.7, true)
    if not self.attached then GameTooltip:AddLine("Drag to move it. With the Kina widget showing, it sits under the widget.", 0.7, 0.7, 0.7, true) end
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) if not self.attached then self.dragging = true; self:StartMoving() end end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self.dragging = nil
    if self.attached then return end
    local x, y = self:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if x and ux and C.settings then C.settings.hotNudgePos = { math.floor(x - ux + 0.5), math.floor(y - uy + 0.5) } end
  end)
  f:Hide()
  return f
end
local function anchor()
  if f.dragging then return end
  f:ClearAllPoints()



  local w = rawget(_G, "KinaWidget")
  if w and w.IsShown and w:IsShown() and w.GetBottom and w:GetBottom() then
    f.attached = true



    local drop = 2
    if C.Skin and C.Skin.On and C.Skin.On() then drop = (C.Skin.Current and C.Skin.Current()) and 24 or 16 end
    f:SetPoint("TOPLEFT", w, "BOTTOMLEFT", 0, -drop)
    f:SetPoint("TOPRIGHT", w, "BOTTOMRIGHT", 0, -drop)
  else
    f.attached = false
    f:SetWidth(260)
    local p = C.settings and C.settings.hotNudgePos
    if type(p) == "table" and tonumber(p[1]) and tonumber(p[2]) then f:SetPoint("CENTER", UIParent, "CENTER", p[1], p[2])
    else f:SetPoint("RIGHT", UIParent, "RIGHT", -40, 80) end
  end
end

function N.Update()
  if not enabled() or quiet() then if f then f:Hide() end; return end
  local z = (GetRealZoneText and GetRealZoneText()) or "?"
  if z ~= zoneKey then zoneKey = z; seen, hidden = {}, {} end
  local n = N.Nearest()
  if not n then if f then f:Hide() end; return end
  local npc = n.row.npc
  local now = C.Now()
  seen[npc] = seen[npc] or now
  if now - seen[npc] > N.SHOW_FOR then if f then f:Hide() end; return end
  build(); anchor()
  f.npc = npc
  local tag = ORANGE .. "Hot nearby|r"
  f.l1:SetText(string.format("%s: |cffffffff%s|r", tag, n.row.name))
  local per = n.row.hideValue and string.format("your kills %d/%d", math.min(n.row.kinaKills or 0, C.Hot.KINA_KILLS), C.Hot.KINA_KILLS)
    or (C.Money(math.floor(n.row.value + 0.5)) .. "/kill")
  f.l2:SetText(string.format("%s%s|r  %s·  %d yd %s|r", GOLD, per, GREY, math.floor(n.yd / 5 + 0.5) * 5, n.dir))
  local avg = N.RecentAverage()
  local today = N.TodayText()
  f.l3:SetText(avg and string.format("Your last %d kills: %s each", #db().recent, C.Money(math.floor(avg + 0.5))) or (today or ""))

  local h = 10
  for _, fs in ipairs({ f.l1, f.l2, f.l3 }) do
    if (fs:GetText() or "") ~= "" then h = h + math.max(12, (fs.GetStringHeight and fs:GetStringHeight() or 12)) + 2 end
  end
  f:SetHeight(math.max(34, h))
  f:Show()
end

local tick = CreateFrame("Frame")
local acc = 0
C.GuardScript(tick, "OnUpdate", "HotNudge:214", function(_, el)
  acc = acc + el
  if acc < 3 then return end
  acc = 0
  local ok, err = pcall(N.Update)
  if not ok and C.LogError then C.LogError("hot nearby", err) end
end)
C.On("PLAYER_REGEN_DISABLED", function() if f then f:Hide() end end)
