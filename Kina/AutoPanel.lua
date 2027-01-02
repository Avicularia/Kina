local _, C = ...






local AP = {}
C.AutoPanel = AP
local GOLD, GREY, GREEN, WHITE = "|cffffc857", "|cff9d9d9d", "|cff7cfc00", "|cffffffff"
local W, PAD = 304, 12

AP.GAP = 28
local MAX_STEPS = 8
local LOOK = {
  g = { 0.44, 0.86, 0.23, 0.10, 0.20, 0.07 },
  y = { 1.00, 0.78, 0.34, 0.30, 0.20, 0.04 },
  r = { 1.00, 0.38, 0.38, 0.26, 0.07, 0.06 },
  a = { 1.00, 0.72, 0.29, 0.26, 0.16, 0.04 },
}
local f
local function PL() return C.CraftPlan end
local function A() return C.CraftPlan and C.CraftPlan.Auto end
local function now() return GetTime and GetTime() or 0 end
local function mmss(t)
  t = math.max(0, math.floor((t or 0) + 0.5))
  return string.format("%d:%02d", math.floor(t / 60), t % 60)
end
local function clockAt(secs)
  if not (date and time) then return "" end
  return (date("%I:%M %p", math.floor(time() + secs)):gsub("^0", ""))
end
local function text(parent, size, font)
  local s = C.Text(parent, "OVERLAY", font or "GameFontHighlight")
  if size then local file, _, flags = s:GetFont(); if file then s:SetFont(file, size, flags or "") end end
  s:SetJustifyH("LEFT")
  return s
end
local function fitLine(fs, s, w) fs:SetText(s); if C.Shrink then C.Shrink(fs, w, 8) else fs:SetWidth(w) end end


function AP.State()
  local a = A()
  if not (a and a.on) then return nil end
  local x = a.cur
  local name = x and a.Name and a.Name(x) or "the next batch"
  local n = x and PL().CanMake and PL().CanMake(x) or nil
  local many = n and n > 0 and (" x" .. n) or ""
  if a.wait == "press" and a.needOpen then
    return { look = "y", tag = "AUTO  ·  YOUR PRESS", head = "Click to open " .. tostring(a.needOpen), why = "then one more click starts " .. name .. many, press = true }
  elseif a.wait == "press" then
    return { look = "y", tag = "AUTO  ·  YOUR PRESS", head = "Click to start " .. name .. many, why = a.note and ("The game said: " .. tostring(a.note)) or "The game starts a batch only on a press of yours.", press = true }
  elseif a.wait == "tool" then
    return { look = "r", tag = "AUTO  ·  WAITING FOR A TOOL", head = "You need " .. a.AnA(a.note or "a tool"), why = "in your bags, to make " .. name .. ". Auto goes on when you have one." }
  elseif a.wait == "place" then

    return { look = "a", tag = "AUTO  ·  WAITING FOR YOU", head = "Stand next to " .. a.AnA(a.note or "it"),
      why = "to make " .. name .. many .. (a.Free() == false and ". Then click here to start it." or ". It starts the moment you're there.") }
  elseif a.wait == "still" then
    return { look = "a", tag = "AUTO  ·  WAITING FOR YOU", head = "Stand still", why = a.Free() == false and ("Then click here to go on with " .. name .. ".") or ("Auto goes on with " .. name .. " when you stop moving.") }
  elseif a.open then
    return { look = "g", tag = "AUTO  ·  OPENING", head = "Opening " .. tostring(a.open.prof or "the profession"), why = "for " .. name .. many }
  elseif a.batch then
    local b = a.batch
    return { look = "g", tag = "AUTO  ·  CRAFTING", head = b.name, why = "making " .. math.min(b.done + 1, b.n) .. " of " .. b.n .. (x and x.r and x.r.prof and ("  ·  " .. x.r.prof) or ""), batch = b, icon = x and x.id }
  end
  return { look = "g", tag = "AUTO  ·  ON", head = name, why = "getting the next batch ready" }
end


function AP.Times()
  local a, CP = A(), C.CraftPrices
  local p = PL().Solve()
  local whole = p.secs or 0
  local b, x = a and a.batch, a and a.cur
  if not (b and x and x.r and CP and CP.CraftSecs) then return nil, nil, whole end
  local each = CP.CraftSecs(x.r) or 0
  local into = b.castAt and math.min(each, math.max(0, now() - b.castAt)) or 0
  local left = math.max(0, (b.n - b.done) * each - into)
  return left, b.n * each, math.max(0, whole - into)
end

local function build()
  if f then return f end
  f = CreateFrame("Frame", "KinaAutoPanel", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(W, 300); f:SetFrameStrata("HIGH"); f:SetClampedToScreen(true); f:EnableMouse(true)
  if C.Skin and C.Skin.On and C.Skin.On() and C.Skin.Frame then C.Skin.Frame(f, 20)
  elseif f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.04, 0.035, 0.03, 0.97); f:SetBackdropBorderColor(0.86, 0.6, 0.2, 1)
  end



  if C.IronGrab and C.Shop and C.Shop.StartMove then
    C.IronGrab(f, function()
      local l = C.Shop.Frame(); if not l then return end
      C.Shop.StartMove(l); C.dragging = f
    end, function()
      local l = C.Shop.Frame(); if l and C.Shop.StopMove then C.Shop.StopMove(l) end
      C.dragging = nil
    end, { outset = 14, grip = 0, xgap = 0 })
  end

  local b = CreateFrame("Button", nil, f); b:SetPoint("TOPLEFT", PAD, -PAD); b:SetSize(W - 2 * PAD, 124)
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
  b.edge = {}
  for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local x = b:CreateTexture(nil, "BORDER"); x:SetPoint(e[1]); x:SetPoint(e[2]); if e[3] then x:SetHeight(2) else x:SetWidth(2) end
    b.edge[#b.edge + 1] = x
  end
  local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
  b.glow = b:CreateTexture(nil, "BACKGROUND", nil, -1); b.glow:SetPoint("TOPLEFT", -10, 10); b.glow:SetPoint("BOTTOMRIGHT", 10, -10)
  b.glow:SetTexture("Interface\\AddOns\\Kina\\Media\\Cos\\fx_halo"); b.glow:SetBlendMode("ADD"); b.glow:Hide()
  local IW = W - 2 * PAD - 20
  b.tag = text(b, 10, "GameFontNormalSmall"); b.tag:SetPoint("TOPLEFT", 10, -8)
  b.stepn = text(b, 10, "GameFontDisableSmall"); b.stepn:SetPoint("TOPRIGHT", -10, -8); b.stepn:SetJustifyH("RIGHT")
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(34, 34); b.icon:SetPoint("TOPLEFT", 10, -26)
  b.head = text(b, 15); b.why = text(b, 11)
  if b.head.SetWordWrap then b.head:SetWordWrap(true) end; if b.head.SetMaxLines then b.head:SetMaxLines(2) end
  if b.why.SetWordWrap then b.why:SetWordWrap(true) end; if b.why.SetMaxLines then b.why:SetMaxLines(2) end
  b.bar = CreateFrame("StatusBar", nil, b); b.bar:SetSize(IW, 14); b.bar:SetPoint("BOTTOMLEFT", 10, 26)
  b.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar"); b.bar:SetMinMaxValues(0, 1)
  b.barBg = b.bar:CreateTexture(nil, "BACKGROUND"); b.barBg:SetAllPoints(); b.barBg:SetColorTexture(0, 0, 0, 0.55)
  b.barText = text(b.bar, 10); b.barText:SetPoint("CENTER", 0, 0); b.barText:SetJustifyH("CENTER")
  b.spark = b.bar:CreateTexture(nil, "OVERLAY"); b.spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
  b.spark:SetSize(20, 28); b.spark:SetBlendMode("ADD"); b.spark:Hide()
  b.left = text(b, 11); b.left:SetPoint("BOTTOMLEFT", 10, 8)
  b.right = text(b, 11); b.right:SetPoint("BOTTOMRIGHT", -10, 8); b.right:SetJustifyH("RIGHT")
  b.IW = IW
  b:SetScript("OnClick", function() local a = A(); if a and a.on then a.Box() end end)
  b:SetScript("OnEnter", function(self)
    local a = A()
    if not (GameTooltip and a) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local st = AP.State() or {}
    GameTooltip:AddLine(st.press and "Click: your press" or st.batch and "Auto is crafting" or "Auto is waiting", 1, 0.82, 0.35)
    GameTooltip:AddLine(st.press and "The game starts this step only on a press of yours. Click anywhere on this box." or st.batch and "Nothing to click. Stop turns Auto off." or "Click here once what it's waiting for is done. Stop turns Auto off.", 0.9, 0.9, 0.9, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  f.big = b

  f.next = text(f, 11)
  f.steps = {}
  for i = 1, MAX_STEPS do
    local r = CreateFrame("Frame", nil, f); r:SetSize(W - 2 * PAD, 16)
    r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, 0.07)
    r.name = text(r, 11); r.name:SetPoint("LEFT", 4, 0)
    r.n = text(r, 11); r.n:SetPoint("RIGHT", -4, 0); r.n:SetJustifyH("RIGHT")
    f.steps[i] = r
  end
  f.more = text(f, 10, "GameFontDisableSmall")
  f.profit = text(f, 11)
  f.stop = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); f.stop:SetSize(56, 20); f.stop:SetText("Stop")
  if C.Skin and C.Skin.Button then C.Skin.Button(f.stop) end
  f.stop:SetScript("OnClick", function() local a = A(); if a then a.Stop("off.") end end)

  f.x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); f.x:SetPoint("TOPRIGHT", -2, -2); f.x:SetSize(24, 24)
  if C.Skin and C.Skin.CornerX then C.Skin.CornerX(f, f.x) end
  f.x:SetScript("OnClick", function() local a = A(); if a then a.Stop("off.") end; if f:IsShown() then f:Hide() end end)
  local acc, beat = 0, 0
  if C.GuardScript then
    C.GuardScript(f, "OnUpdate", "AutoPanel:140", function(self, el)
      beat = beat + (el or 0)
      AP.Bar()
      if self.big.glow:IsShown() then self.big.glow:SetAlpha(0.35 + 0.3 * math.sin(beat * 5)) end
      acc = acc + (el or 0)
      if acc < 0.2 then return end
      acc = 0; AP.Tick()
    end)
  end
  f:Hide()
  return f
end
AP.Build = build
function AP.Frame() return f end


function AP.Bar()
  if not (f and f:IsShown()) then return end
  local st, CT = f.state, C.CraftTimer
  local cb = CT and CT.Batch and CT.Batch()
  if not (st and st.batch and cb and cb.spell == st.batch.spell and not cb.stopped) then f.big.spark:Hide(); return end
  local share = CT.Share() or 0
  f.big.bar:SetValue(share)
  f.big.spark:ClearAllPoints(); f.big.spark:SetPoint("CENTER", f.big.bar, "LEFT", (f.big.bar:GetWidth() or 0) * share, 0)
  f.big.spark:Show()
end

function AP.Tick()
  if not (f and f:IsShown()) then return end
  local a = A()
  if not (a and a.on) then return AP.Refresh() end
  local b, st = f.big, f.state
  if f.flash and not (a.nopeAt and now() - a.nopeAt < 0.45) then return AP.Refresh() end
  local left, all, whole = AP.Times()
  local CT = C.CraftTimer
  local cb = CT and CT.Batch and CT.Batch()
  if st and st.batch and cb and cb.spell == st.batch.spell and not cb.stopped then



    local lft = CT.Remaining()
    local _, into = CT.Share()
    b.barText:SetText("this batch " .. mmss(lft) .. " left")
    whole = math.max(lft, (PL().Solve().secs or 0) - (into or 0))
    b.right:SetText(GREY .. "done at |r" .. WHITE .. clockAt(whole) .. "|r")
    b.left:SetText(GREY .. "whole list |r" .. WHITE .. mmss(whole) .. "|r" .. GREY .. " left|r")
    return
  elseif st and st.batch and left and all and all > 0 then
    b.bar:SetValue(math.max(0, math.min(1, 1 - left / all)))
    b.barText:SetText("this batch " .. mmss(left) .. " left")
    b.right:SetText(GREY .. "done at |r" .. WHITE .. clockAt(whole) .. "|r")
  elseif st and st.batch then
    local bt = st.batch
    b.bar:SetValue(bt.n > 0 and bt.done / bt.n or 0)
    b.barText:SetText(bt.done .. " of " .. bt.n .. " made")
    b.right:SetText("")
  else
    b.bar:SetValue(f.doneShare or 0)
    b.barText:SetText((f.doneSteps or 0) .. " of " .. (f.allSteps or 0) .. " steps done")
    b.right:SetText("")
  end
  b.left:SetText(GREY .. "whole list |r" .. WHITE .. mmss(whole) .. "|r" .. GREY .. " left|r")
end

function AP.Refresh()
  local a = A()
  local list = C.Shop and C.Shop.Frame and C.Shop.Frame()
  if not (a and a.on and list and list:IsShown()) then if f then f:Hide() end; return end
  build()
  local st = AP.State()
  if not st then f:Hide(); return end
  f.flash = a.nopeAt and now() - a.nopeAt < 0.45 or false
  if f.flash then st.look = "r" end
  f.state = st
  local b, L = f.big, LOOK[st.look] or LOOK.g
  b.bg:SetColorTexture(L[4], L[5], L[6], 0.95)
  for _, e in ipairs(b.edge) do e:SetColorTexture(L[1], L[2], L[3], 1) end
  b.bar:SetStatusBarColor(L[1], L[2], L[3], 1)
  b.glow:SetVertexColor(L[1], L[2], L[3], 0.5); b.glow:SetShown(st.press and true or false)
  b.tag:SetText(st.tag); b.tag:SetTextColor(L[1], L[2], L[3])

  local p = PL().Solve()
  local steps, at, done = p.steps or {}, 0, 0
  for i, x in ipairs(steps) do
    if a.cur and x.id == a.cur.id then at = i end
    if x.net <= 0 then done = done + 1 end
  end
  f.doneSteps, f.allSteps, f.doneShare = done, #steps, #steps > 0 and done / #steps or 0
  b.stepn:SetText(at > 0 and ("step " .. at .. " of " .. #steps) or "")

  local icon = st.icon and C.GetItemIcon and C.GetItemIcon(st.icon)
  b.head:ClearAllPoints(); b.why:ClearAllPoints()
  local hw = b.IW
  if icon then b.icon:SetTexture(icon); b.icon:Show(); b.head:SetPoint("TOPLEFT", 52, -24); hw = b.IW - 42
  else b.icon:Hide(); b.head:SetPoint("TOPLEFT", 10, -24) end
  b.head:SetWidth(hw); b.head:SetText(st.head or "")
  b.why:SetPoint("TOPLEFT", b.head, "BOTTOMLEFT", 0, -3); b.why:SetWidth(hw); b.why:SetText(st.why or "")

  local nxt
  for i = at + 1, #steps do if steps[i].net > 0 then nxt = nxt or steps[i] end end
  local y = -(PAD + 124 + 8)
  f.next:ClearAllPoints(); f.next:SetPoint("TOPLEFT", PAD + 4, y)
  fitLine(f.next, nxt and (GREY .. "Next: |r" .. GOLD .. a.Name(nxt) .. "|r" .. GREY .. " x" .. math.ceil(nxt.net) .. (nxt.r and nxt.r.prof and ("  ·  " .. nxt.r.prof) or "") .. "|r") or (GREY .. "This is the last step.|r"), W - 2 * PAD - 8)
  y = y - 18
  local from = math.max(0, math.min(math.max(at, 1) - 2, #steps - MAX_STEPS))
  for i = 1, MAX_STEPS do
    local r, x = f.steps[i], steps[i + from]
    if x then
      local cur, fin = (i + from) == at, x.net <= 0
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", PAD, y); y = y - 17
      r.bg:SetShown(cur)
      local col = fin and GREEN or cur and WHITE or GREY
      r.n:SetText(col .. math.floor(math.min(x.have or 0, x.need or 0)) .. " / " .. math.ceil(x.need or 0) .. "|r")
      fitLine(r.name, col .. (fin and "+ " or cur and "> " or "   ") .. a.Name(x) .. "|r", W - 2 * PAD - 70)
      r:Show()
    else r:Hide() end
  end
  if #steps > MAX_STEPS then
    f.more:ClearAllPoints(); f.more:SetPoint("TOPLEFT", PAD + 4, y); f.more:SetText((#steps - MAX_STEPS) .. " more steps on the list"); f.more:Show(); y = y - 14
  else f.more:Hide() end
  y = y - 6
  f.stop:ClearAllPoints(); f.stop:SetPoint("TOPRIGHT", -PAD, y)
  local function amount(v) return (v < 0 and "-" or "+") .. C.Money(math.floor(math.abs(v) + 0.5)) end
  local made, whole = p.made or 0, p.whole
  f.profit:ClearAllPoints(); f.profit:SetPoint("TOPLEFT", PAD + 4, y - 4)
  fitLine(f.profit, GREY .. "profit so far |r" .. (made < 0 and "|cffff6060" or GREEN) .. amount(made) .. "|r" .. (whole and math.abs(whole) >= 1 and (GREY .. " of " .. amount(whole) .. "|r") or ""), W - 2 * PAD - 70)
  f:SetHeight(-y + 20 + PAD)

  f:ClearAllPoints()
  local right, sw = list:GetRight(), UIParent:GetWidth()
  local s = list:GetScale() or 1
  f:SetScale(s)




  local GAP = AP.GAP
  if right and sw and right * s + (W + GAP + 2) * s > sw then f:SetPoint("TOPRIGHT", list, "TOPLEFT", -GAP, 0); f.side = "LEFT"
  else f:SetPoint("TOPLEFT", list, "TOPRIGHT", GAP, 0); f.side = "RIGHT" end
  if not f:IsShown() then
    f:SetFrameStrata(list:GetFrameStrata() or "HIGH")
    f:Show()
    if C.RaiseKina then pcall(C.RaiseKina, f) end
  end
  AP.Tick()
end
