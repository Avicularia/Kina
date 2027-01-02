-- Kina





local _, C = ...
local GetItemInfo = C.GetItemInfo
local MAIL_DAYS = 30

local function L()
  C.db.ledger = C.db.ledger or { seen = {}, entries = {}, transfers = {} }
  return C.db.ledger
end


local nameIndex, nameIndexSize
local function idByName(name)
  if not name then return nil end
  local n = 0; for _ in pairs(C.db.items) do n = n + 1 end
  if not nameIndex or n ~= nameIndexSize then
    nameIndex, nameIndexSize = {}, n
    for id, r in pairs(C.db.items) do if r.name then nameIndex[r.name] = id end end
  end
  return nameIndex[name]
end
C.ItemIDByName = idByName

local function ownCharacter(name)
  if not name or name == "" then return nil end
  local short = name:match("^([^%-]+)") or name
  for key in pairs(C.db.chars) do
    if key:match("^([^%-]+)"):lower() == short:lower() then return key end
  end
end




local function inboxCount()
  local f = rawget(_G, "GetInboxNumItems") or rawget(_G, "GetNumInboxItems")
  return f and (f()) or nil
end
C.InboxCount = inboxCount




local function listedEach(id, before)
  local list = C.Trades and C.Trades() or {}
  for i = #list, 1, -1 do
    local e = list[i]
    if e.kind == "post" and e.id == id and (e.each or 0) > 0 and (not before or e.t <= before) then return e.each end
  end
end

function C.SingleItem(id)
  if not id then return false end
  local ms = GetItemInfo and select(8, GetItemInfo(id))
  if ms then return ms == 1 end
  return (C.IsGear and C.Item and C.IsGear(C.Item(id))) and true or false
end
local function saleCount(id, gross, count, bid, subject)
  if count and count >= 1 then return count end
  if C.SingleItem(id) then return 1 end
  local n = subject and tonumber(subject:match("%((%d+)%)%s*$"))
  if n and n >= 1 then return n end
  local each = id and listedEach(id)
  if each and gross and gross > 0 then
    local q = math.floor(gross / each + 0.5)
    if q >= 1 and math.abs(q * each - gross) <= math.max(2, gross * 0.02) then return q end
  end
  if bid and bid >= 1 and gross and gross > 0 and bid < gross and gross % bid == 0 then return bid end
  return 1
end
C.SaleCount = saleCount







local MAIL_SLACK = 30
local function mailMark(mk)
  local g, slot, n, ck = tostring(mk):match("^(.*|.*)|(%-?%d+)#(%d+)|(.*)$")
  return g, tonumber(slot), tonumber(n), ck
end
C.MailMark = mailMark

local function lastLook()
  local led = L()
  led.look = type(led.look) == "table" and led.look or {}
  local k = led.look[C.charKey or "?"]
  if type(k) ~= "table" or type(k.m) ~= "table" then return nil end
  return k
end

local function matchMails(now)
  local led = L()
  local before = lastLook()
  local groups, order, m = {}, {}, {}
  for i = 1, inboxCount() do
    local _, _, sender, subject, _, _, daysLeft = GetInboxHeaderInfo(i)
    if subject and daysLeft then
      local g = tostring(sender) .. "|" .. subject
      if not groups[g] then groups[g] = { mails = {}, count = {} }; order[#order + 1] = g; m[g] = {} end
      local e = { at = math.floor(now - (MAIL_DAYS - daysLeft) * 86400), d = string.format("%.7f", daysLeft), i = i, full = daysLeft >= MAIL_DAYS - 1e-5 }
      table.insert(groups[g].mails, e)
    end
  end
  led.look = type(led.look) == "table" and led.look or {}
  led.look[C.charKey or "?"] = { t = now, m = m }
  if #order == 0 then return {}, groups end

  led.at = type(led.at) == "table" and led.at or {}
  local function count(g, slot, n)
    local G = groups[g]
    if G and slot then G.count[slot] = math.max(G.count[slot] or 0, n or 1) end
  end
  for key in pairs(led.seen) do
    local g, slot = key:match("^(.*)|(%-?%d+)$")
    if g and groups[g] then count(g, tonumber(slot), led.seenN[key] or 1) end
  end
  local list = C.Trades and C.Trades() or {}
  for i = #list, math.max(1, #list - 3000), -1 do
    local mk = list[i].mk
    if mk then
      local g, slot, n, ck = mailMark(mk)
      if g and groups[g] and ck == tostring(C.charKey) then
        count(g, slot, n)
        if tonumber(list[i].ma) then groups[g].exact = groups[g].exact or {}; groups[g].exact[slot .. "#" .. n] = tonumber(list[i].ma) end
      end
    end
  end
  local new = {}
  for _, g in ipairs(order) do
    local G = groups[g]
    local was = before and before.m[g] or {}
    local used = {}
    local function same(x, w) x.at = tonumber(w.at) or x.at; x.rec = w.rec; x.taken = w.taken; x.known = true end
    for _, x in ipairs(G.mails) do
      for k, w in ipairs(was) do if not used[k] and w.d == x.d then used[k] = true; same(x, w); break end end
    end
    for _, x in ipairs(G.mails) do
      if not x.known then
        for k, w in ipairs(was) do
          if not used[k] and math.abs((tonumber(w.at) or 0) - x.at) <= MAIL_SLACK then used[k] = true; same(x, w); break end
        end
      end
    end


    for _, x in ipairs(G.mails) do
      if not x.known then
        for k, w in ipairs(was) do
          if not used[k] and (tonumber(w.d) or 0) >= MAIL_DAYS - 1e-5 and x.at >= (tonumber(w.at) or 0) - MAIL_SLACK then used[k] = true; same(x, w); break end
        end
      end
    end


    local rec
    for _, x in ipairs(G.mails) do
      if not x.known and not x.full then
        if not rec then
          rec = {}
          for slot, n in pairs(G.count) do
            local at = led.at[g .. "|" .. slot]
            for k = 1, n do
              local a = (type(at) == "table" and tonumber(at[k])) or (G.exact and G.exact[slot .. "#" .. k])
              rec[#rec + 1] = { lo = (a or slot * 300) - MAIL_SLACK, hi = (a or (slot * 300 + 300)) + MAIL_SLACK }
            end
          end
          table.sort(rec, function(p, q) return p.hi < q.hi end)

          for _, y in ipairs(G.mails) do
            if y.known and y.rec then
              for _, r in ipairs(rec) do if not r.used and r.lo <= y.at and y.at <= r.hi then r.used = true; break end end
            end
          end
        end
        for _, r in ipairs(rec) do if not r.used and r.lo <= x.at and x.at <= r.hi then r.used = true; x.rec = true; break end end
      end
      if not x.rec then new[x.i] = x end
      m[g][#m[g] + 1] = x
    end
    for _, x in ipairs(G.mails) do x.known, x.full = nil, nil end
  end
  return new, groups
end


local function mailTaken(i)
  local k = lastLook()
  for _, list in pairs(k and k.m or {}) do for _, x in ipairs(list) do if x.i == i then x.taken = true end end end
end
C.On("MAIL_SHOW", function()
  if not C.db then return end
  local k = lastLook()
  for g, list in pairs(k and k.m or {}) do
    for j = #list, 1, -1 do if list[j].taken then table.remove(list, j) end end
    if #list == 0 then k.m[g] = nil end
  end
end)
local function scanInbox(force)
  if not (inboxCount() and GetInboxHeaderInfo) then return end
  local led, now = L(), C.Now()
  led.seenN = led.seenN or {}






  if not led.keyNoMoney then
    local soldS = (AUCTION_SOLD_MAIL_SUBJECT or "Auction successful: %s"):gsub("%%s", "")
    local seen2, n2 = {}, {}
    for k, t in pairs(led.seen) do
      local sender, subj, money, arr = tostring(k):match("^(.-)|(.*)|(%-?%d+)|(%-?%d+)$")
      if not sender then

        seen2[k] = math.max(seen2[k] or 0, t); n2[k] = math.max(n2[k] or 0, led.seenN[k] or 1)
      else
        local lost = tonumber(money) == 0 and subj:find(soldS, 1, true)
        if not lost then
          local k2 = sender .. "|" .. subj .. "|" .. arr
          seen2[k2] = math.max(seen2[k2] or 0, t)
          n2[k2] = (n2[k2] or 0) + ((led.seenN[k] or 1))
        end
      end
    end
    led.seen, led.seenN, led.keyNoMoney = seen2, n2, true
  end
  local newMail, groups = matchMails(now)
  local sold = (AUCTION_SOLD_MAIL_SUBJECT or "Auction successful: %s"):gsub("%%s", "")
  local won = (AUCTION_WON_MAIL_SUBJECT or "Auction won: %s"):gsub("%%s", "")
  for i = 1, inboxCount() do
    local _, _, sender, subject, money, _, daysLeft = GetInboxHeaderInfo(i)
    if subject and daysLeft then
      if newMail[i] then
        local g = tostring(sender) .. "|" .. subject
        local arrived = math.floor(newMail[i].at / 300)
        local key = g .. "|" .. arrived
        local nth = (groups[g].count[arrived] or 0) + 1
        local invType, itemName, buyer, bid, buyout, deposit, cut, _, _, count = nil
        if GetInboxInvoiceInfo then invType, itemName, buyer, bid, buyout, deposit, cut, _, _, count = GetInboxInvoiceInfo(i) end

        local isAH = subject:find(sold, 1, true) or subject:find(won, 1, true)
        local wait = isAH and not invType
        local e
        local soldMail = subject:find(sold, 1, true)
        if wait and soldMail and force and force[i] and (money or 0) > 0 then


          local name = subject:sub(#sold + 1):gsub("%s*%(%d+%)%s*$", ""):match("^%s*(.-)%s*$")
          local id = idByName(name)
          local each = id and listedEach(id)
          local q = each and math.max(1, math.floor(money / (each * 0.95) + 0.5)) or saleCount(id, nil, nil, nil, subject)
          e = { kind = "sale", item = name, id = id, qty = q, gross = each and each * q, net = money, fromHeader = true }
          wait = false
        elseif invType == "seller" then

          local id = idByName(itemName)
          local gross = (money or 0) - (deposit or 0) + (cut or 0)
          if (money or 0) <= 0 or gross <= 0 then
            gross = (buyout and buyout > 0) and buyout or bid


            if (cut or 0) > 0 and (gross or 0) <= cut then
              local rate = (C.settings and C.settings.ahCut) or 0.05
              local byCut = math.floor(cut / rate + 0.5)
              local q = saleCount(id, nil, count, nil, subject)
              local each = id and listedEach(id)
              gross = (each and math.abs(each * q - byCut) <= math.max(1 / rate, byCut * 0.02)) and math.floor(each * q + 0.5) or byCut
            end
          end
          if (money or 0) <= 0 then money = math.max(0, (gross or 0) - (cut or 0) + (deposit or 0)) end
          count = saleCount(id, gross, count, bid, subject)
          e = { kind = "sale", item = itemName, id = id, qty = count,
            gross = gross, cut = cut, deposit = deposit, net = money, who = buyer }
        elseif invType == "buyer" then
          count = count or tonumber(subject:match("%((%d+)%)")) or 1


          e = { kind = "buy", item = itemName, id = idByName(itemName), qty = count, cost = (bid and bid > 0) and bid or buyout, alt = buyout }
        elseif subject:find(((AUCTION_OUTBID_MAIL_SUBJECT or "Outbid on %s"):gsub("%%s", "")), 1, true) then

          local name = subject:match("^.-[Oo]n%s+(.+)$") or subject:match(":%s*(.+)$")
          e = { kind = "outbid", item = name, id = idByName(name), money = money }
        elseif subject:find(((AUCTION_EXPIRED_MAIL_SUBJECT or "Auction expired: %s"):gsub("%%s", "")), 1, true)
          or subject:find(((AUCTION_REMOVED_MAIL_SUBJECT or "Auction cancelled: %s"):gsub("%%s", "")), 1, true) then

          local name = subject:match(":%s*(.+)$")
          e = { kind = "expired", item = name, id = idByName(name) }
        elseif ownCharacter(sender) and ownCharacter(sender) ~= C.charKey then
          e = { kind = "received", from = ownCharacter(sender), money = money }
        end
        if e and not wait then
          e.t = now; e.char = C.charKey

          e.mk = key .. "#" .. nth
          e.ma = newMail[i].at
          if C.LedgerFromMail then pcall(C.LedgerFromMail, e) end
          if e.kind == "sale" and C.OnFarmItemSold then pcall(C.OnFarmItemSold, e) end
          table.insert(led.entries, e)
          while #led.entries > 3000 do table.remove(led.entries, 1) end
        end
        if not wait then
          led.seen[key] = now; led.seenN[key] = nth; groups[g].count[arrived] = nth
          led.at[key] = type(led.at[key]) == "table" and led.at[key] or {}
          led.at[key][nth] = newMail[i].at
          newMail[i].rec = true
        end
      end
    end
  end

  for k, t in pairs(led.seen) do if now - t > (MAIL_DAYS + 1) * 86400 then led.seen[k] = nil; led.seenN[k] = nil; if led.at then led.at[k] = nil end end end
end



local function onTake(i)
  if type(i) ~= "number" then return end
  local ok, err = pcall(scanInbox, { [i] = true })
  if not ok and not C._mailErr then C._mailErr = err end
  pcall(mailTaken, i)
end
for _, fn in ipairs({ "TakeInboxMoney", "AutoLootMailItem", "TakeInboxItem" }) do
  if hooksecurefunc and type(rawget(_G, fn)) == "function" then pcall(hooksecurefunc, fn, onTake) end
end

local codSeen = {}
local function codTake(i)
  if not (GetInboxHeaderInfo and i) then return end
  local h = { GetInboxHeaderInfo(i) }
  local cod = tonumber(h[6]) or 0
  if cod <= 0 then return end
  local key = tostring(h[3]) .. "|" .. tostring(h[4]) .. "|" .. tostring(h[7])
  if codSeen[key] then return end


  local items = {}
  for j = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
    local id, n
    if GetInboxItem then local _, iid, _, cnt = GetInboxItem(i, j); id, n = tonumber(iid), tonumber(cnt) end
    if not id and GetInboxItemLink then id = C.ItemIDFromLink(GetInboxItemLink(i, j)) end
    if id then items[#items + 1] = { id = id, n = math.max(1, n or 1) } end
  end
  if #items == 0 then return end
  codSeen[key] = true
  local B = C.Batches
  local w, sum, all = {}, 0, true
  for k, it in ipairs(items) do w[k] = B and B.PriceNow and B.PriceNow(it.id); if not w[k] then all = false end end
  for k, it in ipairs(items) do w[k] = all and (w[k] * it.n) or it.n; sum = sum + w[k] end
  for k, it in ipairs(items) do
    local share = math.floor(cod * w[k] / math.max(1, sum) + 0.5)
    C.AddTrade({ kind = "ahbuy", id = it.id, qty = it.n, total = -share, each = share / it.n, via = "cod", who = h[3] })
  end
end
for _, fn in ipairs({ "AutoLootMailItem", "TakeInboxItem" }) do
  if hooksecurefunc and type(rawget(_G, fn)) == "function" then pcall(hooksecurefunc, fn, function(i) pcall(codTake, i) end) end
end
C.LedgerCODTake = codTake



local function noteMailbox()
  if not (GetInboxNumItems and GetInboxHeaderInfo and C.db and C.charKey) then return end
  local shown, total = GetInboxNumItems()
  shown = tonumber(shown) or 0
  local money, exp, soon = 0, 0, nil
  for i = 1, shown do
    local _, _, _, _, m, _, daysLeft = GetInboxHeaderInfo(i)
    m = tonumber(m) or 0
    if m > 0 then
      money = money + m
      if daysLeft and daysLeft < 3 then exp = exp + 1; soon = math.min(soon or 99, daysLeft) end
    end
  end
  total = tonumber(total) or shown
  if not C.db.mailSince then C.db.mailSince = C.Now() end
  C.db.mailbox = type(C.db.mailbox) == "table" and C.db.mailbox or {}
  C.db.mailbox[C.charKey] = { t = C.Now(), money = money, n = total, more = total > shown and (total - shown) or nil,
    exp = exp > 0 and exp or nil, soon = soon }
  if C.Widget and C.Widget.RefreshMail then pcall(C.Widget.RefreshMail) end
end
C.On("MAIL_INBOX_UPDATE", function() pcall(noteMailbox) end)




function C.MailGold()
  local now, cut = C.Now(), (C.settings and C.settings.ahCut) or 0.05
  local box = C.db and type(C.db.mailbox) == "table" and C.db.mailbox or {}
  local held = C.db and type(C.db.ahHeld) == "table" and C.db.ahHeld or {}
  local chars, byKey, onway = {}, {}, {}




  local since = C.db and tonumber(C.db.mailSince)
  if not since then
    for _, b in pairs(box) do if type(b) == "table" and tonumber(b.t) and (not since or b.t < since) then since = b.t end end
    since = since or now
    if C.db then C.db.mailSince = since end
  end
  local function charOf(ck)
    local c = byKey[ck]
    if not c then
      local rec = C.db and C.db.chars and C.db.chars[ck]
      c = { ck = ck, name = tostring(ck):match("^([^%-]+)") or tostring(ck), class = rec and rec.class,
        money = 0, est = 0, n = 0 }
      byKey[ck] = c; chars[#chars + 1] = c
    end
    return c
  end
  for ck, b in pairs(box) do
    if type(b) == "table" and b.t then
      local c = charOf(ck)
      c.money, c.n, c.read, c.exp, c.soon, c.more = tonumber(b.money) or 0, tonumber(b.n) or 0, b.t, b.exp, b.soon, b.more
    end
  end
  for ck, snap in pairs(held) do
    if type(snap) == "table" and snap.t and now - snap.t < 30 * 86400 then
      local read = type(box[ck]) == "table" and tonumber(box[ck].t) or since
      local B = C.Batches
      for _, s in ipairs(B and B.SalesOf and B.SalesOf(snap) or {}) do
        local id, n, at = s.id, tonumber(s.n) or 0, tonumber(s.at) or 0
        if n > 0 and at > read then
          local bo = tonumber(s.bo) or 0
          local each = B.SoldEach and B.SoldEach(id, bo > 0 and { bo, s.bon or bo * n } or nil, n) or nil

          local net = math.floor(n * (each or 0) * (1 - cut) + n * (B.DepositBack and B.DepositBack(id, ck) or 0))
          if at <= now then

            local c = charOf(ck); c.est = c.est + net
          else
            local same
            for _, o in ipairs(onway) do if o.ck == ck and o.id == id and math.abs(o.at - at) < 300 then same = o; break end end
            if same then same.n, same.money, same.at = same.n + n, same.money + net, math.min(same.at, at)
            else onway[#onway + 1] = { ck = ck, id = id, n = n, money = net, at = at } end
          end
        end
      end
    end
  end

  for ck, snap in pairs(held) do
    if type(snap) == "table" and snap.t and now - snap.t < 30 * 86400 and type(snap.live) == "table" then
      local read = type(box[ck]) == "table" and tonumber(box[ck].t) or since
      local B = C.Batches
      for _, a in ipairs(snap.live) do
        local bid, ends = type(a) == "table" and tonumber(a.bid) or 0, type(a) == "table" and tonumber(a.ends) or nil
        if bid > 0 and ends and ends > read then
          local q = tonumber(a.q) or 1
          local net = math.floor(bid * (1 - cut) + q * (B and B.DepositBack and B.DepositBack(a.id, ck) or 0))
          if ends <= now then local c = charOf(ck); c.est = c.est + net
          else onway[#onway + 1] = { ck = ck, id = a.id, n = q, money = net, at = ends } end
        end
      end
    end
  end
  table.sort(onway, function(a, b) return a.at < b.at end)
  table.sort(chars, function(a, b) return (a.money + a.est) > (b.money + b.est) end)
  return { chars = chars, byKey = byKey, onway = onway }
end

C.On("MAIL_INBOX_UPDATE", function()
  local ok, err = pcall(scanInbox)
  if not ok and not C._mailErr then C._mailErr = err; C.Print("Kina couldn't read your auction mail: " .. tostring(err) .. " (please send this to the Kina dev)") end
end)
function C.MailCheck()
  local n = inboxCount() or -1
  C.Print("mailcheck: " .. n .. " mails; last error: " .. tostring(C._mailErr))
  for i = 1, math.min(n, 5) do
    local a = { GetInboxHeaderInfo(i) }
    local inv = GetInboxInvoiceInfo and { GetInboxInvoiceInfo(i) } or {}
    C.Print(string.format("  %d: sender=%s subject=%s money=%s daysLeft=%s | invoice=%s item=%s", i, tostring(a[3]), tostring(a[4]), tostring(a[5]), tostring(a[7]), tostring(inv[1]), tostring(inv[2])))
  end
  local ok, err = pcall(scanInbox)
  local led = L()
  local seen = 0; for _ in pairs(led.seen or {}) do seen = seen + 1 end
  C.Print("  read: " .. (ok and "ok" or ("error " .. tostring(err))) .. "; mails recorded so far: " .. seen .. ", entries: " .. #(led.entries or {}))
end




local mailOpen, pending = false, nil
local watcher = CreateFrame("Frame")
watcher:Hide()
local acc = 0
C.GuardScript(watcher, "OnUpdate", "Ledger:95", function(_, el)
  acc = acc + el; if acc < 0.3 then return end; acc = 0
  if not mailOpen or not GetSendMailItem then return end
  local to = SendMailNameEditBox and SendMailNameEditBox:GetText()
  local items, n = {}, 0
  for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
    local name, itemID, _, count = GetSendMailItem(i)
    if name then
      itemID = itemID or idByName(name)
      if itemID then items[itemID] = (items[itemID] or 0) + (count or 1); n = n + 1 end
    end
  end
  local money = GetSendMailMoney and GetSendMailMoney() or 0
  if n > 0 or money > 0 then pending = { to = to, items = items, n = n, money = money, money0 = GetMoney() }
  elseif pending and GetMoney() >= pending.money0 then

    pending = nil
  end
end)
C.On("MAIL_SHOW", function() mailOpen = true; watcher:Show() end)
C.On("MAIL_CLOSED", function() mailOpen = false; watcher:Hide(); pending = nil end)
C.On("PLAYER_MONEY", function()
  if not (mailOpen and pending) then return end
  local spent = pending.money0 - GetMoney()
  if spent <= 0 then return end
  local p = pending; pending = nil
  local toChar = ownCharacter(p.to)
  if not toChar then

    for id, n in pairs(p.items) do C.AddTrade({ kind = "mailout", id = id, qty = n, total = 0, who = p.to }) end
    return
  end
  if toChar == C.charKey then return end
  local value = 0
  for id, n in pairs(p.items) do value = value + (select(2, C.BestRoute(id, n)) or 0) * n end
  table.insert(L().transfers, { t = C.Now(), from = C.charKey, to = toChar, items = p.items, value = value, money = p.money })
  C.Print(string.format("transfer to %s recorded: %s of items (credited to %s).", toChar, C.Money(value), C.charKey))
end)



C.LEDGER_MAX = 25000


function C.TrimTrades(list)
  local max = C.LEDGER_MAX or 25000
  if #list <= max then return end
  local target = math.floor(max * 0.95)
  local keep = {}
  for _, e in ipairs(list) do
    if e.kind == "craft" and e.id then
      keep[e.id] = true
      for mat in pairs(type(e.used) == "table" and e.used or {}) do keep[mat] = true end
    end
  end
  local out, drop = {}, #list - target
  for _, e in ipairs(list) do
    if drop > 0 and (e.kind == "vendorsale" or e.kind == "vendorbuy") and not keep[e.id] then drop = drop - 1
    else out[#out + 1] = e end
  end
  local cut = math.max(0, #out - target)
  for i = 1, #list do list[i] = nil end
  for i = cut + 1, #out do list[#list + 1] = out[i] end
end






local function T()
  local led = L(); led.trades = led.trades or {}; return led.trades
end
local function addTrade(e)
  e.t = e.t or C.Now(); e.char = e.char or C.charKey
  local list = T(); list[#list + 1] = e
  if #list > (C.LEDGER_MAX or 25000) then C.TrimTrades(list) end
  if C.OnLedger then pcall(C.OnLedger) end
  return e
end




local function pat(fmt)
  if type(fmt) ~= "string" then return nil end
  local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
  return "^" .. p .. "$"
end
local CREATE
local outIndex
local function recipeFor(id)
  if not outIndex then
    outIndex = {}
    for spell, r in pairs(C.RecipeCatalog and C.RecipeCatalog() or {}) do
      if r.out and r.reagents then
        local cur = outIndex[r.out]

        if not cur or (C.IsKnown and C.IsKnown(spell) and not (C.IsKnown(cur.spell))) then outIndex[r.out] = r end
      end
    end
  end
  return outIndex[id]
end
C.RecipeForItem = recipeFor


local profOpen, profClosedAt = false, -1e9
for _, ev in ipairs({ "TRADE_SKILL_SHOW", "CRAFT_SHOW" }) do C.On(ev, function() profOpen = true end) end
for _, ev in ipairs({ "TRADE_SKILL_CLOSE", "CRAFT_CLOSE" }) do C.On(ev, function() profOpen = false; profClosedAt = GetTime and GetTime() or 0 end) end
local function profRecent() return profOpen or ((GetTime and GetTime() or 0) - profClosedAt) < 30 end

local lastCast
C.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spell)
  if unit == "player" and spell then lastCast = { spell = spell, t = GetTime and GetTime() or 0 } end
end)
C.On("CHAT_MSG_LOOT", function(_, text)
  if type(text) ~= "string" then return end
  CREATE = CREATE or { { pat(LOOT_ITEM_CREATED_SELF_MULTIPLE or "You create: %sx%d."), true }, { pat(LOOT_ITEM_CREATED_SELF or "You create: %s.") } }
  for _, p in ipairs(CREATE) do
    local link, n; if p[1] then link, n = text:match(p[1]) end
    if link then
      local id = C.ItemIDFromLink(link)
      n = p[2] and tonumber(n) or nil



      if not n then n = tonumber(text:match("|r%s*[xX×]%s*(%d+)") or text:match("%]%s*[xX×]%s*(%d+)") or text:match("[xX×](%d+)%.?%s*$")) end
      n = n or 1
      local r
      if id and lastCast and ((GetTime and GetTime() or 0) - lastCast.t) < 5 then
        local rc = C.RecipeCatalog and C.RecipeCatalog()[lastCast.spell]
        if rc and rc.out == id and rc.reagents then r = rc end
      end
      r = r or (id and recipeFor(id))
      if r then

        if r.nMax or (r.n or 1) % 1 ~= 0 then
          C.db.yield = C.db.yield or {}
          local y = C.db.yield[id] or { n = 0, avg = 0 }
          y.n = math.min((y.n or 0) + 1, 200)
          y.avg = (y.avg or 0) + (n - (y.avg or 0)) / y.n
          C.db.yield[id] = y
        end
        local used = {}
        for mat, q in pairs(r.reagents) do used[mat] = q end

        local pr
        local pn = C.Batches and C.Batches.PriceNow
        if pn then pr = {}; for mat in pairs(used) do pr[mat] = pn(mat) end end
        addTrade({ kind = "craft", id = id, qty = n, used = used, pr = pr, y = 1 })
      elseif id and profRecent() then

        C.unknownCraftSaid = C.unknownCraftSaid or {}
        if not C.unknownCraftSaid[id] then
          C.unknownCraftSaid[id] = true
          C.Print("didn't log that craft (" .. tostring(link) .. "): open your profession window once so Kina learns the recipe and its materials.")
        end
      end
      return
    end
  end
end)
C.AddTrade = addTrade
function C.Trades() return T() end


function C.FixCraftCounts()

  if not C.db or C.db.craftCountFix2526 then return 0 end
  local cat = C.RecipeCatalog and C.RecipeCatalog()
  if not cat or not next(cat) then return 0 end
  local fixed = 0
  for _, e in ipairs(T() or {}) do
    if e.kind == "craft" and not e.y and (e.qty or 1) == 1 then
      local r = recipeFor(e.id)
      if r and (r.n or 1) > 1 then e.qty = r.n; e.y = 0; fixed = fixed + 1 end
    end
  end
  C.db.craftCountFix2525 = true; C.db.craftCountFix2526 = true
  return fixed
end


function C.FixSaleCounts()
  if not C.db or C.db.saleCountFix2526 then return 0 end
  local list, fixed, keep = T() or {}, 0, {}
  for _, e in ipairs(list) do
    local drop = false
    if e.kind == "ahsale" and (e.qty or 0) <= 0 then
      if (e.total or 0) <= 0 then drop = true
      else
        local gross = (e.total or 0) - (e.deposit or 0) + (e.cut or 0)
        local q = saleCount(e.id, gross, nil, e.gross)
        e.qty = q; e.each = (e.total or 0) / q; e.gross = gross; fixed = fixed + 1
      end
    end
    if not drop then keep[#keep + 1] = e end
  end
  for i = #list, 1, -1 do list[i] = nil end
  for i, e in ipairs(keep) do list[i] = e end
  for _, e in ipairs(C.db.ledger and C.db.ledger.entries or {}) do
    if e.kind == "sale" and (e.qty or 0) <= 0 and (e.net or 0) > 0 then
      local gross = e.net - (e.deposit or 0) + (e.cut or 0)
      e.qty = saleCount(e.id, gross, nil, e.gross); e.gross = gross
    end
  end
  C.db.saleCountFix2526 = true
  if C.Batches and C.Batches.Forget then C.Batches.Forget() end
  return fixed
end


function C.FixSingleSales()
  if not C.db or C.db.singleSaleFix2534 then return 0 end
  local fixed = 0
  for _, e in ipairs(T() or {}) do
    if e.id and (e.qty or 0) > 1 and C.SingleItem(e.id) then
      if e.kind == "post" and e.each then e.each = e.each * e.qty; fixed = fixed + 1
      elseif e.kind == "ahsale" and (e.total or 0) > 0 then e.qty = 1; e.each = e.total; fixed = fixed + 1 end
    end
  end
  C.db.singleSaleFix2534 = true
  if C.Batches and C.Batches.Forget then C.Batches.Forget() end
  return fixed
end


function C.FixTwinSales()
  if not C.db or C.db.twinSaleFix260 then return 0 end
  local list = T() or {}
  local drop, fixed = {}, 0
  local mine = {}
  for i, e in ipairs(list) do
    if e.kind == "ahsale" and not e.pc and not e.mk then mine[#mine + 1] = i end
  end
  for i, e in ipairs(list) do
    if e.kind == "ahsale" and e.pc and not e.mk then
      for _, j in ipairs(mine) do
        local m = list[j]
        if not drop[j] and m.id == e.id and m.qty == e.qty and m.gross == e.gross and m.cut == e.cut and m.deposit == e.deposit
            and (m.total or 0) == (e.total or 0) and math.abs((m.t or 0) - (e.t or 0)) <= 12 * 3600 then
          drop[i] = true; fixed = fixed + 1; break
        end
      end
    end
  end
  if fixed > 0 then
    local keep = {}
    for i, e in ipairs(list) do if not drop[i] then keep[#keep + 1] = e end end
    for i = #list, 1, -1 do list[i] = nil end
    for i, e in ipairs(keep) do list[i] = e end
  end
  C.db.twinSaleFix260 = true
  if C.Batches and C.Batches.Forget then C.Batches.Forget() end
  return fixed
end

function C.DayPrice(id, t)
  local h = id and C.market and C.market.history and C.market.history[id]
  local d = math.floor((t or (C.Now and C.Now()) or 0) / 86400)
  for b = 0, 7 do
    local pt = h and h[d - b]
    local v = type(pt) == "table" and tonumber(pt[1])
    if v and v > 0 and v < 1e10 then return v end
  end
  local mi = C.MarketItem and C.MarketItem(id)
  return mi and mi.m and mi.m > 0 and mi.m or nil
end






function C.FixZeroBuys()
  if not C.db or C.db.zeroBuyFix2815 then return 0 end
  local list = T() or {}
  local drop, fixed = {}, 0
  for i, e in ipairs(list) do
    if e.kind == "ahbuy" and (tonumber(e.qty) or 1) <= 0 then
      local cost = -(tonumber(e.total) or 0)
      if e.late then
        local placed = false
        for j = i - 1, math.max(1, i - 400), -1 do
          local x = list[j]
          if x.kind == "ahbuy" and x.id == e.id and not x.late and (tonumber(x.qty) or 0) > 0 and (e.t or 0) - (x.t or 0) <= 86400 then
            local room = -(x.total or 0) - (x.partSum or 0)
            if cost <= room + 1 then x.partSum = (x.partSum or 0) + cost; placed = true; break end
          end
        end
        if not placed then
          local p = C.DayPrice(e.id, e.t)
          if p and p > 0 and cost >= p * 0.5 then
            e.qty = math.max(1, math.floor(cost / p + 0.5)); e.each = cost / e.qty; e.qtyEst = true
          else placed = true end
        end
        if placed then drop[i] = true end
      else
        if C.SingleItem(e.id) then e.qty = 1
        else
          local p = C.DayPrice(e.id, e.t)
          e.qty = (p and p > 0) and math.max(1, math.floor(cost / p + 0.5)) or 1
          e.qtyEst = true
        end
        e.each = cost / e.qty
      end
      fixed = fixed + 1
    end
  end
  if next(drop) then
    local keep = {}
    for i, e in ipairs(list) do if not drop[i] then keep[#keep + 1] = e end end
    for i = #list, 1, -1 do list[i] = nil end
    for i, e in ipairs(keep) do list[i] = e end
  end
  C.db.zeroBuyFix2815 = true
  if C.Batches and C.Batches.Forget then C.Batches.Forget() end
  return fixed
end





function C.FixDoubleMail()
  if not C.db then return 0 end
  local list = T() or {}
  local first, drop, fixed = {}, {}, 0
  local function listedAt(i, e, pe)
    local n = 0
    for j = i, 1, -1 do
      local x = list[j]
      if (e.t or 0) - (x.t or 0) > 3 * 86400 then break end
      if x.kind == "post" and x.id == e.id and x.char == e.char and math.abs((tonumber(x.each) or 0) - pe) <= math.max(0.5, pe * 0.00001) then n = n + math.max(1, x.qty or 1) end
    end
    return n
  end
  for i, e in ipairs(list) do
    if e.kind == "ahsale" and e.mk and not e.ma then
      local g, slot, _, ck = mailMark(e.mk)
      if g then
        local k = g .. "|" .. ck
        first[k] = first[k] or {}
        for _, f in ipairs(first[k]) do
          local x = list[f.i]
          local gap = (e.t or 0) - (x.t or 0)
          if not f.twin and slot == f.slot + 1 and gap > 0 and gap <= 300
              and x.qty == e.qty and x.cut == e.cut and x.deposit == e.deposit and (tonumber(x.gross) or 0) > (tonumber(x.cut) or 0)
              and ((e.total or 0) <= 0 or x.gross == e.gross) then
            local q = math.max(1, e.qty or 1)
            local pe, sold = x.gross / q, q
            for j = i - 1, 1, -1 do
              local y = list[j]
              if (e.t or 0) - (y.t or 0) > 3 * 86400 then break end
              if y.kind == "ahsale" and y.id == e.id and y.char == e.char and not drop[j]
                  and math.abs((tonumber(y.gross) or 0) / math.max(1, y.qty or 1) - pe) <= math.max(0.5, pe * 0.00001) then sold = sold + math.max(1, y.qty or 1) end
            end
            local up = listedAt(i, e, pe)
            local copyOf = up > 0 and sold > up
            if copyOf then f.twin = true; drop[i] = true; fixed = fixed + 1; break end
          end
        end
        if not drop[i] then table.insert(first[k], { i = i, slot = slot }) end
      end
    end
  end
  if fixed > 0 then
    local gone, keep = {}, {}
    for i, e in ipairs(list) do if drop[i] then gone[tostring(e.mk)] = true else keep[#keep + 1] = e end end
    for i = #list, 1, -1 do list[i] = nil end
    for i, e in ipairs(keep) do list[i] = e end
    local ents = C.db.ledger and C.db.ledger.entries
    if type(ents) == "table" then
      for i = #ents, 1, -1 do
        local e = ents[i]
        if e.kind == "sale" and e.mk and gone[tostring(e.mk) .. "|" .. tostring(e.char or C.charKey)] then table.remove(ents, i) end
      end
    end
    if C.Batches and C.Batches.Forget then C.Batches.Forget() end
  end
  return fixed
end
C.On("PLAYER_LOGIN", function() if C.After then C.After(15, function() pcall(C.FixCraftCounts); pcall(C.FixSaleCounts); pcall(C.FixSingleSales); pcall(C.FixTwinSales); pcall(C.FixZeroBuys); pcall(C.FixDoubleMail) end) end end)

local function snap()
  local s = {}
  for id, e in pairs(C.BagItems and C.BagItems() or {}) do s[id] = e.count end
  return s
end
local function itemFromLocation(loc)
  if not (loc and C_Item and C_Item.GetItemID) then return nil end
  local ok, id = pcall(C_Item.GetItemID, loc)
  return ok and id or nil
end


local ahOpen, pending, lastKey, lastKeyAt = false, {}, nil, nil
local function hook(name, fn)
  if hooksecurefunc and C_AuctionHouse and type(C_AuctionHouse[name]) == "function" then
    pcall(hooksecurefunc, C_AuctionHouse, name, C.Safe("auction hook", fn))
  end
end
local function now() return GetTime and GetTime() or 0 end
local function remember(itemKey) if type(itemKey) == "table" and itemKey.itemID then lastKey, lastKeyAt = itemKey.itemID, now() end end
hook("SendSearchQuery", remember)
hook("SendSellSearchQuery", remember)



hook("PlaceBid", function(auctionID, amount)
  local id, guess
  local AH = C_AuctionHouse
  if AH and AH.GetAuctionInfoByID then
    local ok, info = pcall(AH.GetAuctionInfoByID, auctionID)
    if ok and type(info) == "table" then
      id = (type(info.itemKey) == "table" and info.itemKey.itemID) or (info.itemLink and C.ItemIDFromLink(info.itemLink)) or nil
    end
  end
  if not id and lastKeyAt and now() - lastKeyAt < 60 then id, guess = lastKey, true end
  pending[#pending + 1] = { kind = "ahbuy", id = id, guess = guess, qty = 1, amount = amount, at = now() }
end)
hook("ConfirmCommoditiesPurchase", function(itemID, qty)
  pending[#pending + 1] = { kind = "ahbuy", id = itemID, qty = qty or 1, at = now() }
end)
hook("PostItem", function(loc, duration, qty, bid, buyout)



  local id = itemFromLocation(loc)
  local each = (buyout and buyout > 0) and buyout or bid
  if each and not C.SingleItem(id) then each = each / math.max(1, qty or 1) end
  pending[#pending + 1] = { kind = "post", id = id, qty = qty or 1, each = each, duration = duration, at = now() }
end)
hook("PostCommodity", function(loc, duration, qty, unitPrice)
  pending[#pending + 1] = { kind = "post", id = itemFromLocation(loc), qty = qty or 1, each = unitPrice, duration = duration, at = now() }
end)
local ahMoney
C.On("AUCTION_HOUSE_SHOW", function() ahOpen = true; ahMoney = GetMoney(); pending = {} end)
C.On("AUCTION_HOUSE_CLOSED", function() ahOpen = false; pending = {} end)


local merchant, vBags, vMoney, vQueued = false, nil, nil, false
local vWait = 0
local function vendorCheck()
  vQueued = false
  if not merchant or not vBags then return end
  local nowBags, money = snap(), GetMoney()
  local delta = money - vMoney


  do
    local lostAny, gainedAny = false, false
    for id, n in pairs(vBags) do if n > (nowBags[id] or 0) then lostAny = true; break end end
    for id, n in pairs(nowBags) do if n > (vBags[id] or 0) then gainedAny = true; break end end
    local half = (lostAny and delta == 0) or (delta > 0 and not lostAny) or (delta < 0 and not gainedAny) or (gainedAny and delta == 0)
    if half and vWait < 6 then vWait = vWait + 1; C.After(0.5, vendorCheck); return end
    vWait = 0
  end
  local lost, gained, lostValue, gainedValue = {}, {}, 0, 0
  for id, n in pairs(vBags) do
    local d = n - (nowBags[id] or 0)
    if d > 0 then lost[id] = d; lostValue = lostValue + d * math.max(1, (C.Item(id) or {}).vend or 1) end
  end
  for id, n in pairs(nowBags) do
    local d = n - (vBags[id] or 0)
    if d > 0 then gained[id] = d; gainedValue = gainedValue + d * math.max(1, (C.Item(id) or {}).vend or 1) end
  end
  if delta > 0 and next(lost) then
    for id, d in pairs(lost) do
      local share = math.floor(delta * d * math.max(1, (C.Item(id) or {}).vend or 1) / lostValue + 0.5)
      addTrade({ kind = "vendorsale", id = id, qty = d, total = share, each = share / d })
    end
  elseif delta < 0 and next(gained) then
    for id, d in pairs(gained) do
      local share = math.floor(-delta * d * math.max(1, (C.Item(id) or {}).vend or 1) / gainedValue + 0.5)
      addTrade({ kind = "vendorbuy", id = id, qty = d, total = -share, each = share / d })
    end
  end
  vBags, vMoney = nowBags, money
end
local function vendorQueue() if merchant and not vQueued then vQueued = true; C.After(0.6, vendorCheck) end end
C.On("MERCHANT_SHOW", function() merchant = true; vBags = snap(); vMoney = GetMoney() end)
C.On("MERCHANT_CLOSED", function() merchant = false; vBags = nil end)
C.On("BAG_UPDATE_DELAYED", vendorQueue)


C.On("PLAYER_MONEY", function()
  vendorQueue()
  if not ahOpen then return end
  local money = GetMoney()
  local delta = money - (ahMoney or money)
  ahMoney = money
  if delta >= 0 then return end
  local t = now()
  while pending[1] and t - pending[1].at > 30 do table.remove(pending, 1) end
  if not pending[1] then return end
  local pick = 1
  for i, p in ipairs(pending) do if p.amount and p.amount == -delta then pick = i; break end end
  local p = table.remove(pending, pick)
  if p.kind == "post" then
    addTrade({ kind = "post", id = p.id, qty = p.qty, each = p.each, deposit = -delta, total = delta,
      hours = ({ 2, 8, 24 })[p.duration or 1] })

    local okf, fl = pcall(function() return C.CraftPrices.FloorFor(p.id) end)

    C.floorWarned = C.floorWarned or {}
    local wt = GetTime and GetTime() or 0
    if okf and fl and p.each and p.each > 0 and p.each < fl and (wt - (C.floorWarned[p.id] or -1e9)) > 60 then
      C.floorWarned[p.id] = wt
      local MU = C.CraftPrices.MoneyUnit
      C.Print("|cffff6a5alisted " .. tostring((C.Item(p.id) or {}).name or "that") .. " at " .. MU(p.each) .. " each, below break-even (" .. MU(fl) .. "). Each one that sells loses money: cancel and wait out the cheaper seller.|r")
    end
    if C.SessionPosted then C.SessionPosted(p.id, p.qty or 1) end
  else
    addTrade({ kind = "ahbuy", id = p.id, guess = p.guess, qty = p.qty, total = delta, each = -delta / math.max(1, p.qty) })
  end
end)


function C.LedgerFromMail(e)
  if e.kind == "outbid" then
    local mk = e.mk and (tostring(e.mk) .. "|" .. tostring(e.char or C.charKey))
    local list = T()
    if mk then for i = #list, math.max(1, #list - 3000), -1 do if list[i].mk == mk then return end end end
    addTrade({ kind = "outbid", id = e.id, item = e.item, qty = 1, total = e.money or 0, each = e.money or 0, mk = mk, ma = e.ma })
    return
  end
  if e.kind == "sale" then

    local mk = e.mk and (tostring(e.mk) .. "|" .. tostring(e.char or C.charKey))
    if mk then
      local list = T()
      for i = #list, math.max(1, #list - 3000), -1 do if list[i].mk == mk then return end end
    end
    addTrade({ kind = "ahsale", id = e.id, item = e.item, qty = e.qty, total = e.net or 0, each = (e.net or 0) / math.max(1, e.qty or 1),
      gross = e.gross, cut = e.cut, deposit = e.deposit, who = e.who, mk = mk, ma = e.ma })
    if C.SessionPosted then C.SessionPosted(e.id, -(e.qty or 1)) end
  elseif e.kind == "expired" then
    local mk = e.mk and (tostring(e.mk) .. "|" .. tostring(e.char or C.charKey))
    if mk then
      local list = T()
      for i = #list, math.max(1, #list - 3000), -1 do if list[i].mk == mk then return end end
    end
    addTrade({ kind = "expired", id = e.id, item = e.item, qty = 1, total = 0, mk = mk, ma = e.ma })


    pcall(function()
      local CP = C.CraftPrices
      local fl = e.id and CP and CP.FloorFor and CP.FloorFor(e.id)
      local mi = fl and C.MarketItem and C.MarketItem(e.id)


      local own = C.market and C.market.items and C.market.items[e.id]
      local mineN = own and (own.mine or 0) or 0
      local cheapest = mi and ((mineN > 0 and own.om) or mi.m)
      local alone = mineN > 0 and not own.om and C.market.omOK
      C.relistSaid = C.relistSaid or {}
      local t = GetTime and GetTime() or 0
      if cheapest and (t - (C.relistSaid[e.id] or -1e9)) > 600 then
        C.relistSaid[e.id] = t
        local nm = tostring(e.item or (C.Item(e.id) or {}).name or "it")
        if CP.Age and CP.STALE and CP.Age(e.id) > CP.STALE then
          C.Print("|cffffb030" .. nm .. " came back. Its price is from an old scan: scan the auction house before relisting (break-even " .. CP.MoneyUnit(fl) .. ").|r")
        elseif alone and cheapest > fl then
          C.Print("|cff7cfc00" .. nm .. " came back: relist at the same price, " .. CP.MoneyUnit(cheapest) .. " (you're the only seller).|r")
        elseif cheapest > fl then C.Print("|cff7cfc00" .. nm .. " came back: relist at " .. CP.MoneyUnit(cheapest - math.min(1, cheapest * 0.01)) .. " (still above your break-even, " .. CP.MoneyUnit(fl) .. ").|r")
        else C.Print("|cffffb030" .. nm .. " came back: hold. The cheapest is " .. CP.MoneyUnit(cheapest) .. ", below your break-even (" .. CP.MoneyUnit(fl) .. "): relisting now sells at a loss.|r") end
      end
    end)
    if C.SessionPosted then C.SessionPosted(e.id, -1e9) end
  elseif e.kind == "buy" then
    local list = T()




    local q = tonumber(e.qty)
    if q and q <= 0 then q = nil end
    local cost = tonumber(e.cost) or 0


    for pass = 1, 2 do
      for i = #list, math.max(1, #list - 400), -1 do
        local x = list[i]
        if x.kind == "ahbuy" and not x.mailed and (math.abs((x.total or 0) + (e.cost or 0)) <= 1 or (e.alt and math.abs((x.total or 0) + e.alt) <= 1))
          and ((pass == 1 and (x.id == nil or x.id == e.id)) or (pass == 2 and e.id and x.id ~= e.id)) then
          x.mailed = true
          if x.id ~= e.id then x.id, x.item, x.fixed = e.id, e.item, true end

          if q and q ~= x.qty then x.qty = q end
          x.each = -(x.total or 0) / math.max(1, x.qty or 1)
          if C.Batches and C.Batches.Forget then C.Batches.Forget() end
          return
        end
      end
    end


    if e.id then
      local nowT = C.Now and C.Now() or 0
      for i = #list, math.max(1, #list - 400), -1 do
        local x = list[i]
        if x.kind == "ahbuy" and x.id == e.id and not x.late and not x.mailed and (tonumber(x.qty) or 0) > 0 and nowT - (x.t or 0) <= 86400 then
          local room = -(x.total or 0) - (x.partSum or 0)
          if cost <= room + 1 then
            x.partSum = (x.partSum or 0) + cost
            if x.partSum >= -(x.total or 0) - 1 then x.mailed = true end
            return
          end
        end
      end
    end



    local est
    if not q then
      local p = C.DayPrice(e.id, C.Now and C.Now())
      if not (p and p > 0 and cost >= p * 0.5) then return end
      q, est = math.max(1, math.floor(cost / p + 0.5)), true
    end
    addTrade({ kind = "ahbuy", id = e.id, item = e.item, qty = q, total = -cost, each = cost / q, mailed = true, late = true, qtyEst = est })
  end
end



C.On("INIT", function()
  if C.db.ledgerFix0110 then return end
  C.db.ledgerFix0110 = true
  local list, drop, fixed = T(), {}, 0
  for i, late in ipairs(list) do
    if late.kind == "ahbuy" and late.late and late.id then
      for j = i - 1, math.max(1, i - 400), -1 do
        local x = list[j]
        if x.kind == "ahbuy" and not x.mailed and x.id ~= late.id and math.abs((x.total or 0) - (late.total or 0)) <= 1 and late.t - x.t < 7 * 86400 then
          x.id, x.item, x.qty, x.mailed, x.fixed = late.id, late.item, late.qty or x.qty, true, true
          x.each = -(x.total or 0) / math.max(1, x.qty or 1)
          drop[i] = true; fixed = fixed + 1
          break
        end
      end
    end
  end
  for i = #list, 1, -1 do if drop[i] then table.remove(list, i) end end
  if fixed > 0 then C.Print(string.format("ledger: corrected %d auction buy%s that were logged under the wrong item.", fixed, fixed == 1 and "" or "s")) end
end)




local function outstandingPosts(id)
  local cut, posted, gone = C.Now() - 2 * 86400, 0, 0
  for _, e in ipairs(T()) do
    if e.id == id and e.t >= cut then
      if e.kind == "post" then posted = posted + (e.qty or 1)
      elseif e.kind == "ahsale" then gone = gone + (e.qty or 1)
      elseif e.kind == "expired" then gone = gone + (e.qty or 1) end
    end
  end
  return math.max(0, posted - gone)
end
function C.LedgerFixHeld()
  local have = C.Holdings and C.Holdings(true) or {}
  local list, lines = {}, {}
  for _, r in ipairs(C.LedgerFlips()) do
    if r.left > 0 and r.id then
      local missing = r.left - (have[r.id] or 0) - outstandingPosts(r.id)
      if missing > 0 then
        local v = C.VendorPrice and C.VendorPrice(r.id, true) or 0
        list[#list + 1] = { id = r.id, n = missing, v = v }
        if #lines < 12 then lines[#lines + 1] = string.format("%d x %s (%s)", missing, (C.Item(r.id) or {}).name or ("item " .. r.id), C.Money(v * missing)) end
      end
    end
  end
  if #list == 0 then C.Print("ledger: every held item is still in your bags, bank or on the AH. Nothing to fix."); return end
  if not (C.Dialogs and StaticPopup_Show) then return end
  C.Dialogs.KINA_FIXHELD = {
    text = "%s", button1 = YES or "Yes", button2 = NO or "No", timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    OnAccept = function(_, data)
      for _, x in ipairs(data) do
        addTrade({ kind = "vendorsale", id = x.id, qty = x.n, total = x.v * x.n, each = x.v, assumed = true })
      end
      C.Print(string.format("ledger: marked %d item type%s as sold to a vendor.", #data, #data == 1 and "" or "s"))
      if C.Refresh then C.Refresh() end
    end,
  }
  C.ShowPopup("KINA_FIXHELD", "Kina: these are no longer in your bags, bank or AH listings. Mark them as sold to a vendor (at vendor price)?\n\n"
    .. table.concat(lines, "\n") .. ((#list > #lines) and ("\n... and " .. (#list - #lines) .. " more") or "")
    .. "\n\n(Items still in your mailbox would be counted too: collect your mail first.)", nil, list)
end


local deOpen, deSnap = {}, nil
local spells = CreateFrame("Frame")
if spells.RegisterUnitEvent then pcall(spells.RegisterUnitEvent, spells, "UNIT_SPELLCAST_SENT", "player") end
spells:SetScript("OnEvent", function(_, _, unit, _, _, spellID)
  if C.Data.disenchant[spellID] then deSnap = snap() end
end)
function C.NoteDELoot(guid, kind, id, qty)
  local e = deOpen[guid]
  if e and e.closed then return true end
  if not e then
    local src
    if C_Item and C_Item.GetItemIDByGUID then local ok, v = pcall(C_Item.GetItemIDByGUID, guid); if ok then src = v end end
    if not src and deSnap then
      local nowBags = snap()
      for bid, n in pairs(deSnap) do
        local r = C.Item(bid)
        if n > (nowBags[bid] or 0) and r and C.IsGear(r) and (r.q or 0) >= 2 then src = bid; break end
      end
    end
    local r = src and C.Item(src)
    if not (r and C.IsGear(r) and (r.q or 0) >= 2) then return false end
    e = addTrade({ kind = "disenchant", id = src, qty = 1, total = 0, out = {} })
    deOpen[guid] = e; deSnap = nil

    local key = C.DETierKey(r)
    C.db.deObs = C.db.deObs or {}
    local o = C.db.deObs[key] or { n = 0, mats = {} }
    C.db.deObs[key] = o
    o.n = o.n + 1; e.obsKey = key
  end
  if id and kind ~= 2 then
    e.out[id] = (e.out[id] or 0) + (qty or 1)
    local o = C.db.deObs[e.obsKey]; if o then o.mats[id] = (o.mats[id] or 0) + (qty or 1) end
  end
  return true
end
C.On("LOOT_CLOSED", function() for _, e in pairs(deOpen) do e.closed = true end end)



local function matsValue(out)
  local v, known = 0, true
  for mat, n in pairs(out or {}) do
    local u = C.Econ and C.Econ.MatNow and C.Econ.MatNow(mat)
    if u then v = v + u * n else known = false end
  end
  return v, known
end
C.MatsValue = matsValue




local GAP = 10 * 60
function C.LedgerFlips(days)
  local cutoff = days and (C.Now() - days * 86400) or 0
  local list = T()

  local resold = {}
  for _, e in ipairs(list) do if e.id and (e.kind == "post" or e.kind == "ahsale") then resold[e.id] = true end end
  local by = {}
  local function row(id) local r = by[id]; if not r then r = { id = id, bought = 0, paid = 0, de = 0, mats = {}, vendorN = 0, vendor = 0, ahN = 0, ah = 0, deposits = 0, first = math.huge, last = 0, events = {} }; by[id] = r end; return r end
  for _, e in ipairs(list) do
    if e.t >= cutoff and e.id and (e.kind == "ahbuy" or (e.kind == "vendorbuy" and resold[e.id])) then
      local r = row(e.id); r.bought = r.bought + (e.qty or 1); r.paid = r.paid - (e.total or 0)
      r.first = math.min(r.first, e.t); r.last = math.max(r.last, e.t); r.events[#r.events + 1] = e
    end
  end

  for _, e in ipairs(list) do
    if e.t >= cutoff and e.kind == "craft" and e.used then
      local cost = 0
      for mat, n in pairs(e.used) do
        local m = by[mat]
        if m and m.bought > 0 and e.t >= m.first then
          local k = math.min(n, m.bought - (m.crafted or 0))
          if k > 0 then
            local each = m.paid / m.bought
            m.crafted = (m.crafted or 0) + k; m.craftCost = (m.craftCost or 0) + each * k
            cost = cost + each * k
            m.events[#m.events + 1] = { kind = "craftuse", t = e.t, qty = k, out = e.id, total = each * k }
            m.last = math.max(m.last, e.t)
          end
        end
      end
      if cost > 0 then
        local p = row(e.id)
        p.bought = p.bought + (e.qty or 1); p.paid = p.paid + cost; p.crafted0 = true
        p.first = math.min(p.first, e.t); p.last = math.max(p.last, e.t); p.events[#p.events + 1] = e
      end
    end
  end
  for _, e in ipairs(list) do
    local r = e.id and by[e.id]
    if r and e.t >= r.first and e.kind ~= "ahbuy" and e.kind ~= "vendorbuy" and e.kind ~= "craft" then
      if e.kind == "disenchant" then r.de = r.de + 1; for m, n in pairs(e.out or {}) do r.mats[m] = (r.mats[m] or 0) + n end
      elseif e.kind == "vendorsale" then r.vendorN = r.vendorN + (e.qty or 1); r.vendor = r.vendor + (e.total or 0)
      elseif e.kind == "ahsale" then r.ahN = r.ahN + (e.qty or 1); r.ah = r.ah + (e.total or 0)
      elseif e.kind == "post" then r.deposits = r.deposits + (e.deposit or 0) end
      r.last = math.max(r.last, e.t); r.events[#r.events + 1] = e
    end
  end
  local out = {}
  local have = C.Holdings and C.Holdings() or nil
  for _, r in pairs(by) do
    table.sort(r.events, function(a, b) return a.t < b.t end)
    r.avg = r.bought > 0 and r.paid / r.bought or 0
    r.matsNow, r.matsKnown = matsValue(r.mats)
    r.done = math.min(r.bought, r.de + r.vendorN + r.ahN + (r.crafted or 0))
    r.left = math.max(0, r.bought - r.done)

    if have then r.left = math.min(r.left, have[r.id] or 0) end

    r.got = r.matsNow + r.vendor + r.ah + (r.craftCost or 0)

    r.result = r.got - r.avg * r.done - r.deposits

    r.realized = r.vendor + r.ah - r.avg * math.min(r.bought, r.vendorN + r.ahN) - r.deposits
    r.matsEstimate = r.matsNow
    r.roi = (r.done > 0 and r.avg > 0) and r.result / (r.avg * r.done) or nil
    out[#out + 1] = r
  end
  table.sort(out, function(a, b) return a.last > b.last end)
  return out
end




function C.TradeHours(flips)
  local times = {}
  for _, r in ipairs(flips) do for _, e in ipairs(r.events) do times[#times + 1] = e.t end end
  table.sort(times)
  local secs, start, prev = 0, nil, nil
  for _, t in ipairs(times) do
    if not start then start = t
    elseif t - prev > GAP then secs = secs + (prev - start) + 120; start = t end
    prev = t
  end
  if start then secs = secs + (prev - start) + 120 end
  return secs / 3600
end




local function worth(id)
  local B = C.Batches
  return (B and B.PriceNow and B.PriceNow(id)) or 1
end
function C.LedgerTradeWindow(t)
  if type(t) ~= "table" then return end
  local give, get = t.give or {}, t.get or {}
  local function log(items, money, kind, sign)

    local B, all = C.Batches, true
    for _, it in ipairs(items) do if not (B and B.PriceNow and B.PriceNow(it.id)) then all = false end end
    local function wt(it) return all and worth(it.id) * it.n or it.n end
    local sum = 0
    for _, it in ipairs(items) do sum = sum + wt(it) end
    for _, it in ipairs(items) do
      local share = math.floor(money * wt(it) / math.max(1, sum) + 0.5)
      addTrade({ kind = kind, id = it.id, qty = it.n, total = sign * share, each = share / it.n, via = "trade", who = t.who })
    end
  end
  if #give > 0 and #get == 0 and (t.theirs or 0) > 0 and (t.mine or 0) == 0 then log(give, t.theirs, "ahsale", 1)
  elseif #get > 0 and #give == 0 and (t.mine or 0) > 0 and (t.theirs or 0) == 0 then log(get, t.mine, "ahbuy", -1) end
end
