-- Kina: Milestones (2.5.48)
-- Taylor: "a chat message when we level anything up ingame and unlock a new cosmetic or
-- milestone would be cool." Kina keeps a small snapshot of your ladders (Renown rank, every
-- season track, Pets titles, skins and rings) and says in chat what changed since it last
-- looked, in its own orange-on-blue line. The first look is silent (no flood on first run).
local addonName, C = ...
local M = {}
C.Milestones = M

local ORANGE, GOLD, GREY = "|cffff9f1a", "|cffffd24a", "|cff9d9d9d"
local function on() return not (C.settings and C.settings.chatMilestones == false) end

function M.Snap()
  local t = {}
  local P = C.Progress
  if P and P.Tracks then
    local ok, list = pcall(P.Tracks)
    if ok and type(list) == "table" then
      for _, e in ipairs(list) do t["track:" .. tostring(e.id)] = { lv = e.level or 0, name = e.name } end
    end
  end
  if P and P.State and P.Rank then
    local ok, st = pcall(P.State)
    if ok and st then t.rank = { lv = P.Rank(st.renown or 0) } end
  end
  local PT = C.Pets
  if PT and PT.BestLevel then
    local ok, best = pcall(PT.BestLevel)
    if ok then t.petTitles = { lv = best or 0 } end
  end
  return t
end

local function say(msg) if C.Print then C.Print(msg) end end
local function rankTitle(r)
  local rk = C.Season and C.Season.ranks and C.Season.ranks[r]
  return rk and rk.title
end

-- what changed between two snapshots, in the order it happened (lowest level first)
local function lvOf(x) local n = type(x) == "table" and tonumber(x.lv); return (n and n == n and n >= 0 and n < 1000) and math.floor(n) or nil end
local function clean(s)
  local out = {}
  if type(s) ~= "table" then return nil end
  for k, v in pairs(s) do
    local lv = lvOf(v)
    if type(k) == "string" and lv then out[k] = { lv = lv, name = type(v.name) == "string" and v.name or nil } end
  end
  return out
end
M.MAX_LINES = 6
function M.Diff(old, new)
  local out = {}
  old, new = clean(old), clean(new)
  if not (old and new) then return out end
  local full = M.DiffRaw(old, new)
  -- (adversarial pass: a big jump, or a corrupted save, never floods chat)
  if #full <= M.MAX_LINES then return full end
  for i = 1, M.MAX_LINES - 1 do out[i] = full[#full - M.MAX_LINES + 1 + i] end
  table.insert(out, 1, string.format("%s|r and %d more level-ups and unlocks: see your profile.", ORANGE .. "Kina", #full - (M.MAX_LINES - 1)))
  return out
end
function M.DiffRaw(old, new)
  local out = {}
  if new.rank and old.rank and new.rank.lv > old.rank.lv then
    for r = old.rank.lv + 1, new.rank.lv do
      local ti = rankTitle(r)
      out[#out + 1] = "Renown rank " .. GOLD .. r .. "|r reached" .. (ti and (": " .. ORANGE .. ti .. "|r") or "") .. ". See it on your profile."
    end
  end
  for k, v in pairs(new) do
    local id = k:match("^track:(.+)$")
    if id and id ~= "ring" and old[k] and v.lv > old[k].lv then
      for lv = old[k].lv + 1, v.lv do
        out[#out + 1] = ORANGE .. (v.name or id) .. "|r track level " .. GOLD .. lv .. "|r. See it on the You tab."
      end
    end
  end
  local PT, S = C.Pets, C.Skin
  if new.petTitles and old.petTitles and new.petTitles.lv > old.petTitles.lv and PT then
    for lv = old.petTitles.lv + 1, new.petTitles.lv do
      local ti = PT.TITLES and PT.TITLES[lv]
      if ti then out[#out + 1] = "Title unlocked: " .. ORANGE .. ti .. "|r. Pick it under Cosmetics on your profile." end
      if S and S.SKINS then
        for _, sk in pairs(S.SKINS) do
          if sk.need == lv then
            out[#out + 1] = "Cosmetic unlocked: " .. ORANGE .. sk.name .. "|r window skin and ring. Try them under Cosmetics on your profile."
          end
        end
      end
    end
  end
  return out
end

-- (final adversarial pass) the saved snapshot keeps the highest level each ladder has reached this
-- season, so a ladder that reads low for a while (data still loading at login, a new partner's
-- bond) never announces the same level again when it climbs back
local function season() return tostring(C.Season and C.Season.id or "") end
function M.Keep(old, new)
  local o = clean(old)
  if not (o and type(old) == "table" and old._season == season()) then new._season = season(); return new end
  local keep = { _season = season() }
  for k, v in pairs(o) do keep[k] = v end
  for k, v in pairs(clean(new) or {}) do
    if not keep[k] or v.lv > keep[k].lv then keep[k] = v end
  end
  return keep
end
function M.Check(quiet)
  if not C.db then return end
  local new = M.Snap()
  local old = C.db.milestones
  C.db.milestones = M.Keep(old, new)
  if type(old) == "table" and old._season ~= nil and old._season ~= season() then return end -- (a new season: quiet)
  if quiet or not on() then return end
  for _, line in ipairs(M.Diff(old, C.db.milestones)) do say(line) end
end

-- look a little after login (silent the first time ever), then every 20 seconds
local f = CreateFrame and CreateFrame("Frame")
if f then
  f:RegisterEvent("PLAYER_LOGIN")
  f:SetScript("OnEvent", function()
    if not C.After then return end
    C.After(8, function()
      pcall(M.Check, C.db and C.db.milestones == nil)
      if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(20, function() pcall(M.Check) end) end
    end)
  end)
end
