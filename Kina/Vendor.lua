-- Kina



local _, C = ...
local GetItemInfo = C.GetItemInfo

local function learn()
  if not GetNumBuybackItems then return end
  local now = C.Now()
  for i = 1, GetNumBuybackItems() or 0 do
    local _, _, price, qty = GetBuybackItemInfo(i)
    local link = GetBuybackItemLink and GetBuybackItemLink(i)
    local id = C.ItemIDFromLink(link)
    if id and price and qty and qty > 0 then
      local each = math.floor(price / qty + 0.5)
      local r = C.Item(id)
      local client = r and r.vend


      local damaged = C.IsGear(r) and client and each < client or nil
      C.db.vendor[id] = { p = each, t = now, c = client, maybeDamaged = damaged }
    end
  end
end
C.On("MERCHANT_SHOW", learn)
C.On("MERCHANT_UPDATE", learn)






function C.NoteNoValue(id, noValue)
  if type(id) ~= "number" or not C.db then return end
  if type(C.db.noVend) ~= "table" then C.db.noVend = {} end
  if noValue then C.db.noVend[id] = 1 elseif C.db.noVend[id] then C.db.noVend[id] = nil end
end
function C.NoVendor(id) return C.db and type(C.db.noVend) == "table" and C.db.noVend[id] ~= nil or false end




function C.NoteTipVendor(id, price)
  if type(id) ~= "number" or type(price) ~= "number" or price <= 0 or not C.db then return end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local stack = GetInfo and select(8, GetInfo(id))
  if stack ~= 1 then return end
  if type(C.db.tipVend) ~= "table" then C.db.tipVend = {} end
  C.db.tipVend[id] = price
end
function C.VendorPrice(id, conservative)
  if C.NoVendor(id) then return nil end
  local seen = C.db.vendor[id]
  if seen then return seen.p, "seen" end
  local tv = type(C.db.tipVend) == "table" and C.db.tipVend[id]
  if tv and tv > 0 then return tv, "tooltip" end




  local fv = C.ForeverVendor and C.ForeverVendor[id]
  if fv then
    if fv <= 0 then return nil end
    if conservative then return fv, "forever" end
    return fv, "forever"
  end
  local r = C.Item(id)
  local v = r and r.vend
  if not v or v <= 0 then return nil end









  local mi = not (C.IsGear and C.IsGear(r)) and C.MarketItem and C.MarketItem(id)
  if mi and (mi.q or 0) > 0 and mi.m and mi.m > 0 and v > mi.m then return nil, "unconfirmed", v end
  if conservative then return math.floor(v * (1 - C.settings.vendorMargin)), "client" end
  return v, "client"
end







do




  local veilOf = setmetatable({}, { __mode = "k" })
  local live = {}
  local open = false
  local function veil(b)
    local v = veilOf[b]
    if not v then
      v = CreateFrame("Frame", nil, b)
      v.grey = v:CreateTexture(nil, "OVERLAY"); v.grey:SetAllPoints(); v.grey:SetColorTexture(0.10, 0.10, 0.11, 0.78)
      v.mark = v:CreateTexture(nil, "OVERLAY"); v.mark:SetSize(12, 12); v.mark:SetPoint("TOPLEFT", 1, -1)
      v.mark:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
      if v.EnableMouse then v:EnableMouse(false) end
      v:SetAllPoints(b)
      veilOf[b] = v
    end
    if b.GetFrameLevel and v.SetFrameLevel then v:SetFrameLevel((b:GetFrameLevel() or 1) + 6) end
    live[#live + 1] = v
    return v
  end
  local function clear() for i = 1, #live do live[i]:Hide() end; live = {} end
  local function onScreen(f) return f and (f.IsVisible and f:IsVisible() or false) end
  local function eachButton(fn)
    local function frame(f)
      if not onScreen(f) then return end
      if f.EnumerateValidItems then
        for _, b in f:EnumerateValidItems() do if onScreen(b) then fn(b) end end
        return
      end
      local name = f.GetName and f:GetName()
      if not name then return end
      for i = 1, 40 do
        local b = _G[name .. "Item" .. i]
        if onScreen(b) then fn(b) end
      end
    end
    frame(_G.ContainerFrameCombinedBags)
    for i = 1, 13 do frame(_G["ContainerFrame" .. i]) end
  end
  local function paint()
    clear()
    if not open or (C.settings and C.settings.vendorDim == false) then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local CT = C_Container
    if not (CT and CT.GetContainerItemInfo and C.ItemCall) then return end
    eachButton(function(b)
      local bag = (b.GetBagID and b:GetBagID()) or (b.GetParent and b:GetParent() and b:GetParent().GetID and b:GetParent():GetID())
      local slot = b.GetID and b:GetID()
      if type(bag) ~= "number" or type(slot) ~= "number" then return end
      local info = CT.GetContainerItemInfo(bag, slot)
      local id = info and info.itemID
      if type(id) ~= "number" then return end
      if type(info.hasNoValue) == "boolean" and C.NoteNoValue then C.NoteNoValue(id, info.hasNoValue) end
      local sell = (not info.hasNoValue) and C.ItemCall(id) == "VENDOR"
      local v = veil(b)
      if sell then v.grey:Hide(); v.mark:Show() else v.grey:Show(); v.mark:Hide() end
      v:Show()
    end)
  end
  local queued
  local function later()
    if queued then return end
    queued = true
    C.After(0.2, function() queued = nil; local ok = pcall(paint); if not ok then clear() end end)
  end
  C.VendorDimRefresh = later
  function C.VendorDimCount() local n, sell = 0, 0; for i = 1, #live do n = n + 1; if live[i].mark:IsShown() then sell = sell + 1 end end; return n, sell end

  local tk, acc = CreateFrame("Frame"), 0
  C.GuardScript(tk, "OnUpdate", "vendor veil", function(_, el)
    if not open then return end
    acc = acc + (el or 0); if acc < 1.5 then return end
    acc = 0; later()
  end)
  C.On("MERCHANT_SHOW", function() open = true; later() end)
  C.On("MERCHANT_CLOSED", function() open = false; clear() end)
  C.On("BAG_UPDATE_DELAYED", function() if open then later() end end)
  C.On("PLAYER_REGEN_DISABLED", function() if open then clear() end end)
  C.On("PLAYER_REGEN_ENABLED", function() if open then later() end end)
end
