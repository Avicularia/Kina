-- Kina


local _, C = ...

local function store(id, each, packQty, packCost, stock, where, who, map, x, y)
  C.db.offers = C.db.offers or {}
  local o = C.db.offers[id]

  if not o or each <= o.each or (o.where == where and o.who == who) then
    C.db.offers[id] = { each = each, pack = packQty, cost = packCost, stock = stock, where = where, who = who, t = C.Now(),
      map = map, x = x, y = y }
  end
end

local function readMerchant()
  local MF = C_MerchantFrame
  if not (MF and MF.GetItemInfo and GetMerchantNumItems) then return end
  local who = UnitName and UnitName("npc") or "?"
  local where = (GetRealZoneText and GetRealZoneText()) or "?"
  local map, px, py = C.PlayerPos()
  for i = 1, GetMerchantNumItems() or 0 do
    local ok, info = pcall(MF.GetItemInfo, i)
    if ok and type(info) == "table" and info.isPurchasable ~= false and not info.hasExtendedCost
        and type(info.price) == "number" and info.price > 0 and (info.stackCount or 0) > 0 then
      local link = GetMerchantItemLink and GetMerchantItemLink(i)
      local id = C.ItemIDFromLink(link) or info.itemID
      if id then
        store(id, info.price / info.stackCount, info.stackCount, info.price,
          info.numAvailable == -1 and "unlimited" or info.numAvailable, where, who, map, px, py)
      end
    end
  end
end
C.On("MERCHANT_SHOW", readMerchant)
C.On("MERCHANT_UPDATE", readMerchant)


local function importKinaScout()
  local ks = rawget(_G, "KinaScoutDB")
  if type(ks) ~= "table" or type(ks.contexts) ~= "table" then return end
  local n = 0
  for _, ctx in pairs(ks.contexts) do
    if type(ctx) == "table" and type(ctx.merchantOffers) == "table" then
      for id, o in pairs(ctx.merchantOffers) do
        if type(id) == "number" and type(o) == "table" and type(o.buy_unit_cp) == "number" and o.buy_unit_cp > 0 then
          local mine = C.db.offers and C.db.offers[id]
          if not mine then
            store(id, o.buy_unit_cp, o.pack_qty or 1, o.pack_cost_cp or o.buy_unit_cp, "unlimited",
              o.location or "?", "from Kina Scout"); n = n + 1
          end
        end
      end
    end
  end
  if n > 0 then C.Print(n .. " merchant prices imported from Kina Scout (read-only).") end
end
C.On("PLAYER_LOGIN", function() pcall(importKinaScout) end)


function C.MerchantPrice(id)
  local o = C.db.offers and C.db.offers[id]
  return o and o.each, o
end



function C.MerchantSteady(id)
  local o = C.db.offers and C.db.offers[id]
  if not o or type(o.stock) == "number" then return nil, o end
  return o.each, o
end



function C.VendorFlips()
  local out = {}
  for id, o in pairs(C.db.offers or {}) do
    local mi = C.MarketItem(id)


    local gear = C.IsGear and C.IsGear(C.Item and C.Item(id))
    if mi and mi.m and (mi.n or 0) >= 3 and not gear then
      local ah = mi.m
      local net = ah * (1 - C.settings.ahCut) - o.each
      if net >= 5 then
        local stockN = type(o.stock) == "number" and o.stock * (o.pack or 1) or nil
        out[#out + 1] = { id = id, buy = o.each, ah = ah, net = net, margin = net / o.each, listed = mi.q, sellers = mi.n,
          stock = stockN, where = o.where, who = o.who,

          potential = net * math.min(stockN or math.huge, math.max(1, math.floor((mi.q or 0) * 0.1))) }
      end
    end
  end
  table.sort(out, function(a, b) return a.potential > b.potential end)
  return out
end
