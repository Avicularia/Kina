-- Kina



local _, C = ...


local TOP = "FULLSCREEN"
local function setStrata(f, strata, depth)
  f:SetFrameStrata(strata)
  if depth < 4 and f.GetChildren then
    for _, ch in ipairs({ f:GetChildren() }) do
      if not (ch.GetName and ch:GetName() == "KinaMenu") then setStrata(ch, strata, depth + 1) end
    end
  end
end





local NAMES = { "KinaFrame", "KinaDetail", "KinaPrices", "KinaPriceGraph", "KinaGatherPicker", "KinaPickGoal", "KinaCosmeticsScreen", "KinaShopping", "KinaWhatsNew",


  "KinaProfile", "KinaFarmRecap", "KinaRecordPanel", "KinaRules", "KinaSkinDemo", "KinaUpdateWindow", "KinaCommend", "KinaFeedbackPop",
  "KinaNetLog", "KinaFarmRoster", "KinaWelcomePick", "KinaBlueprint", "KinaCosmeticsPanel", "KinaSettle", "KinaSyncBox", "KinaPartnerEndConfirm",


  "KinaCraftTimer", "KinaAutoPanel", "KinaHotOptions", "KinaGuideFlyout", "KinaPetFlyout", "KinaDialog1", "KinaDialog2", "KinaDialog3", "KinaDialog4", "KinaDialog5", "KinaDialog6",





  "KinaWidget", "KinaWidgetBare", "KinaWidgetBar",
  "KinaMenu" }
local HUD = { KinaWidget = true, KinaWidgetBare = true, KinaWidgetBar = true }


C.NOT_WINDOWS = { KinaTourCard = true, KinaTourShade = true, KinaPadCatcher = true, KinaTipCall = true,
  KinaEventFrame = true }
function C.WindowNames() local t = {}; for i, n in ipairs(NAMES) do t[i] = n end; return t end





local GROUP = { KinaDetail = "KinaFrame", KinaAutoPanel = "KinaShopping" }
local onTop = true
local function leaderOf(f) return _G[GROUP[(f.GetName and f:GetName()) or ""] or ""] or f end
local function members(f)
  local L = leaderOf(f)
  local t = { L }
  for m, l in pairs(GROUP) do if _G[l] == L and _G[m] then t[#t + 1] = _G[m] end end
  return t
end





local known = {}
local function adopt(f)
  if known[f] then return end
  known[f] = true
  if f.SetToplevel then pcall(f.SetToplevel, f, false) end
  if f.HookScript and f:GetName() ~= "KinaMenu" and not HUD[f:GetName()] then
    pcall(f.HookScript, f, "OnShow", function(self)
      if not (C.ready and C.RaiseKina) or (C.Tour and C.Tour.active) then return end


      if self:GetName() == "KinaShopping" and self.docked and not self.moved and C.FrontKina then return C.FrontKina(self) end
      C.RaiseKina(self)
    end)
  end
end
local function frames()
  local list = {}
  for _, n in ipairs(NAMES) do
    local f = _G[n]





    if f then adopt(f); list[#list + 1] = f end
  end
  return list
end

function C.Window(f) if f and f.GetName and f:GetName() then for _, n in ipairs(NAMES) do if n == f:GetName() then adopt(f) end end end end


C.SetStrata = setStrata
local function isKina(f)
  local mine = {}
  for _, k in ipairs(frames()) do mine[k] = true end
  local depth, found, own = 0, nil, nil
  while f and depth < 30 do
    if mine[f] then found = f end


    if f.IsForbidden and f:IsForbidden() then return false end


    if f.kinaCP or f.kinaOwn or (f.GetName and tostring(f:GetName() or ""):find("^Kina")) then own = true end
    local ok, p = pcall(function() return f.GetParent and f:GetParent() or nil end)
    f = ok and p or nil
    depth = depth + 1
  end
  return found, own
end




local SLAB = 200



local BASE = 120
C.LAYER_BASE = BASE
local stack = {}
local function depth(f, lv) if f.GetFrameLevel and f:GetFrameLevel() ~= lv then pcall(f.SetFrameLevel, f, lv) end end
local function restack()

  local inStack = {}
  for _, f in ipairs(stack) do inStack[f] = true end
  for _, f in ipairs(frames()) do
    local n = f:GetName()
    if not inStack[f] and f:IsShown() and n ~= "KinaMenu" and not GROUP[n] then stack[#stack + 1] = f end
  end
  local at = 0
  for _, f in ipairs(stack) do
    if f:IsShown() then
      depth(f, BASE + at * SLAB); at = at + 1

      for m, l in pairs(GROUP) do
        local w = _G[m]
        if _G[l] == f and w and w:IsShown() then depth(w, BASE + (at - 1) * SLAB + 100) end
      end
    end
  end
end
local function toFront(f)
  if not f then return end
  f = _G[GROUP[f:GetName() or ""] or ""] or f
  if f:GetName() == "KinaMenu" then return end
  for i = #stack, 1, -1 do if stack[i] == f then table.remove(stack, i) end end
  stack[#stack + 1] = f
  restack()
end
C.KinaStack = function() local t = {}; for _, f in ipairs(stack) do if f:IsShown() then t[#t + 1] = f:GetName() end end return t end

function C.OpenWindows()
  local t = {}
  for _, f in ipairs(frames()) do if f:IsShown() and f:GetName() ~= "KinaMenu" and f:GetName() ~= "KinaDetail" and f:GetName() ~= "KinaWhatsNew" and not HUD[f:GetName()] then t[#t + 1] = f end end
  return t
end






local function layer(f, st)
  for _, w in ipairs(members(f)) do setStrata(w, st, 0) end
end
function C.RaiseKina(f)
  if f then
    if f:GetName() == "KinaMenu" then setStrata(f, "TOOLTIP", 0) else layer(f, TOP) end
    toFront(f)
    return
  end

  onTop = true
  for _, w in ipairs(frames()) do

    if not HUD[w:GetName()] then setStrata(w, (w:GetName() == "KinaMenu") and "TOOLTIP" or TOP, 0) end
  end
  restack()
end



function C.KeepOnTop() return not (C.settings and C.settings.keepOnTop == false) end
function C.ApplyKeepOnTop()
  local w = _G.KinaWidget
  if w then setStrata(w, C.KeepOnTop() and "HIGH" or "MEDIUM", 0) end
end






local RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local function rootOf(f)
  local depth = 0
  while f and depth < 30 do
    local ok, p = pcall(function() return f:GetParent() end)
    if not ok then return nil end
    if not p or p == UIParent or p == WorldFrame then return f end
    f, depth = p, depth + 1
  end
end
local function edges(f)
  local ok, l, r, t, b, s = pcall(function() return f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom(), f:GetEffectiveScale() end)
  if ok and l and r and t and b then s = s or 1; return l * s, r * s, t * s, b * s end
end
local function touches(f)
  local l, r, t, b = edges(f)
  if not l then return true end
  for _, k in ipairs(frames()) do
    if k:IsShown() and k:GetName() ~= "KinaMenu" then
      local l2, r2, t2, b2 = edges(k)
      if not l2 or (l < r2 and l2 < r and b < t2 and b2 < t) then return true end
    end
  end
  return false
end
function C.LowerKina(other)
  local root = other and rootOf(other)
  local ok, st = pcall(function() return root and root:GetFrameStrata() end)
  st = ok and RANK[st or ""] and st or "MEDIUM"
  if RANK[st] < RANK.MEDIUM then return end

  local l, r, t, b
  if root then l, r, t, b = edges(root) end
  local hit = {}
  for _, f in ipairs(frames()) do
    local n = f:GetName()
    if n ~= "KinaMenu" and not GROUP[n] then
      local on = false
      for _, w in ipairs(members(f)) do
        if w:IsShown() then
          local l2, r2, t2, b2 = edges(w)
          if not (root and l) or not l2 or (l < r2 and l2 < r and b < t2 and b2 < t) then on = true end
        end
      end
      if on then hit[#hit + 1] = f end
    end
  end
  if root and #hit == 0 then return end
  if RANK[st] < RANK[TOP] then
    onTop = false
    for _, f in ipairs(hit) do layer(f, st) end
  end
  if root and root.Raise and not (InCombatLockdown and InCombatLockdown()) then pcall(root.Raise, root) end
end



if hooksecurefunc then
  pcall(hooksecurefunc, "ShowUIPanel", function(fr)
    if not C.ready or C.dragging then return end
    local ok, mine = pcall(function() return fr and fr.GetName and tostring(fr:GetName() or ""):find("^Kina") end)
    if ok and not mine then C.LowerKina(fr) end
  end)
end
do
  local ev2 = CreateFrame("Frame")
  for _, e in ipairs({ "TRADE_SKILL_SHOW", "CRAFT_SHOW" }) do pcall(ev2.RegisterEvent, ev2, e) end
  ev2:SetScript("OnEvent", function()
    if not C.ready then return end
    for _, n in ipairs({ "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" }) do
      local p = _G[n]
      if p and p.IsShown and p:IsShown() then return C.LowerKina(p) end
    end


    if C.After then
      C.After(0.4, function()
        local CP = C.CraftPrices
        local ok, w = pcall(function() return CP and CP.Frame and CP.Frame() end)
        if ok and w then C.LowerKina(w) end
      end)
    end
  end)
end

function C.FrontDocked(sh)
  if C.FrontKina then C.FrontKina(sh) end
  C.dockedFront = (C.dockedFront or 0) + 1
end
local function focus()
  if GetMouseFoci then local t = GetMouseFoci(); return t and t[1] end
  if GetMouseFocus then return GetMouseFocus() end
end




local clicks, frontAt = 0, -1
function C.FrontKina(f)
  if not f then return end
  layer(f, TOP)
  toFront(f)
  frontAt = clicks
end
local front = toFront



local pendingRaise, clicked = false, nil
local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "GLOBAL_MOUSE_DOWN")
pcall(ev.RegisterEvent, ev, "GLOBAL_MOUSE_UP")
ev:SetScript("OnEvent", function(_, event)
  if not C.ready then return end
  if event == "GLOBAL_MOUSE_UP" then
    pendingRaise = false
    local w = clicked; clicked = nil
    if w and frontAt < clicks then

      if C.dragging and C.After then C.After(0.05, function() if not C.dragging then C.RaiseKina(w) end end)
      elseif not C.dragging then C.RaiseKina(w) end
    end
    return
  end
  clicks = clicks + 1
  local f = focus()
  if not f or f == WorldFrame then return end
  local w, own = isKina(f)
  if own and not w then return end
  if w then
    if not onTop then pendingRaise = true end
    clicked = w
  elseif not C.dragging then
    C.LowerKina(f)
  end
end)
