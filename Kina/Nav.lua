-- Kina
local _, C = ...

function C.MapName(map)
  local info = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  return info and info.name, info and info.mapType
end


function C.NPCFacts() return nil end


function C.PlayerPos()
  if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
  local map = C_Map.GetBestMapForUnit("player")
  local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
  if not pos then return map end
  local x, y = pos:GetXY()
  return map, x, y
end



function C.Nearest(points)
  if not points or #points == 0 then return nil end
  local map, px, py = C.PlayerPos()
  local best, bestD
  for _, p in ipairs(points) do
    if p[1] == map and px then
      local d = (p[2] - px) ^ 2 + (p[3] - py) ^ 2
      if not bestD or d < bestD then best, bestD = p, d end
    end
  end
  return best or points[1], best ~= nil
end


function C.NearestVendor(itemID)
  local candidates = {}

  local o = C.db.offers and C.db.offers[itemID]
  if o and o.map and o.x then candidates[#candidates + 1] = { o.map, o.x, o.y, name = o.who } end
  local p, same = C.Nearest(candidates)
  if not p then return nil end
  return { name = p.name or "Vendor", map = p[1], x = p[2], y = p[3],
    zone = C.MapName(p[1]), sameZone = same }
end


function C.Waypoint(map, x, y, title)
  if not (map and x and y) then C.Print("no location known."); return false end

  if x > 1 or y > 1 then x, y = x / 100, y / 100 end
  x, y = math.max(0, math.min(1, x)), math.max(0, math.min(1, y))
  if C_Map and C_Map.SetUserWaypoint and UiMapPoint then
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, x, y))
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
  else
    C.Print("no waypoint system available."); return false
  end
  C.Print(string.format("waypoint: /way %s %.1f %.1f %s", C.MapName(map) or "?", x * 100, y * 100, title or ""))
  return true
end

function C.WaypointToVendor(itemID)
  local v = C.NearestVendor(itemID)
  if not v then C.Print("no vendor known for that item."); return false end
  local r = C.Item(itemID)
  return C.Waypoint(v.map, v.x, v.y, v.name .. " (" .. ((r and r.name) or "item") .. ")")
end


local CONTESTED = {
  ["Ashenvale"] = true, ["Stonetalon Mountains"] = true, ["Thousand Needles"] = true, ["Hillsbrad Foothills"] = true,
  ["Wetlands"] = true, ["Arathi Highlands"] = true, ["Badlands"] = true, ["Desolace"] = true, ["Dustwallow Marsh"] = true,
  ["Feralas"] = true, ["Stranglethorn Vale"] = true, ["Swamp of Sorrows"] = true, ["Tanaris"] = true,
  ["Searing Gorge"] = true, ["Burning Steppes"] = true, ["Azshara"] = true, ["Felwood"] = true, ["Un'Goro Crater"] = true,
  ["Winterspring"] = true, ["Blasted Lands"] = true, ["Eastern Plaguelands"] = true, ["Western Plaguelands"] = true,
  ["Silithus"] = true, ["Alterac Mountains"] = true, ["The Hinterlands"] = true, ["Deadwind Pass"] = true,
}
function C.IsPvPRuleset()
  local realm = C.Realm() or ""
  return realm:find("PvP") ~= nil
end


function C.Difficulty(level, rankName, creatureType, zone)
  local me = (UnitLevel and UnitLevel("player")) or 1
  local class = UnitClass and select(2, UnitClass("player"))
  local notes = {}
  local label, color
  if not level then label, color = "Unknown level", "ffffff"
  else
    local d = level - me
    if d <= -6 then label, color = "Trivial (grey: little loot value, no XP)", "9d9d9d"
    elseif d <= -3 then label, color = "Easy", "1eff00"
    elseif d <= 2 then label, color = "Even", "ffff00"
    elseif d <= 4 then label, color = "Hard", "ff8000"
    else label, color = "Very hard", "ff2020" end
  end
  if rankName == "Elite" or rankName == "Rare Elite" or rankName == "Boss" then
    notes[#notes + 1] = (rankName == "Boss") and "Boss: dungeon lockout, group expected" or "Elite: about 3x health and damage; group or careful pulls"
  end
  if rankName == "Rare" or rankName == "Rare Elite" then notes[#notes + 1] = "Rare spawn: long respawn, not a repeatable farm" end
  if class == "ROGUE" and (creatureType == "Humanoid" or creatureType == "Undead") then
    notes[#notes + 1] = "Rogue: Pick Pocket before each kill for extra coin and junkboxes"
  end
  if creatureType == "Beast" and C.char.prof and C.char.prof["Skinning"] then notes[#notes + 1] = "Skinnable: you have Skinning" end
  if zone and CONTESTED[zone] then
    notes[#notes + 1] = C.IsPvPRuleset() and "Contested zone on a PvP ruleset: expect enemy players" or "Contested zone (PvE ruleset: low risk)"
  end
  return label, color, notes
end
