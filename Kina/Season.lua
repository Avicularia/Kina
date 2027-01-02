-- Kina




local _, C = ...
C.Season = {
  id = "S1", name = "Season 1", year = 2026,
  startAt = 1795154400,
  hours = 100,
  masterTitle = "Master of Coin 2026",



  ranks = {
    { at = 0,      title = "the Wanderer",       q = "poor" },
    { at = 700,    title = "the Scavenger",      q = "common" },
    { at = 3800,   title = "the Forager",        q = "uncommon" },
    { at = 10000,  title = "the Pathfinder",     q = "uncommon" },
    { at = 23100,  title = "the Prospector",     q = "rare" },
    { at = 45700,  title = "the Fortune Seeker", q = "rare" },
    { at = 82300,  title = "the Gilded",         q = "epic" },
    { at = 128000, title = "the Goldwarden",     q = "epic" },
    { at = 181400, title = "the Hoardlord",      q = "legendary" },
    { at = 249100, title = "the Everlasting",    q = "artifact" },
  },

  levels = { 0, 370, 1110, 2230, 3820, 6370, 9980, 14790, 20930, 28530, 37380, 49310,
    63910, 81040, 101560, 125360, 151980, 181440, 213850, 249120 },


  perMinute = 10,
  activeWindow = 180,
  pace = { min = 0.5, max = 3 },
  bonus = {
    partyEach = 0.05, partyMax = 0.20,
    streakDay = 0.02, streakMax = 0.20,
    campfire = 0.10,
    commend = 0.10,

    trackLevel = 0.01,
  },
  campfireAuras = { [1229741] = true },
  campfireNames = { "camp benefits" },








  tracks = {
    { id = "ring",   name = "Renown",          stat = "renownRank" },
    { id = "banner", name = "Best gold / hour", stat = "bestGph", tiers = { 1, 2, 3, 5, 7.5, 10, 15, 20 } },


    { id = "hoard",  name = "Gold farmed",     stat = "gold", tiers = { 1, 3, 8, 20, 40, 65, 75, 100, 150, 200 } },




    { id = "pets",   name = "Pets",            stat = "petXP", noMaster = true,
      tiers = { 200, 500, 900, 1200, 1500, 2400, 3500, 4800, 6300, 8000 } },
  },


  cardMobs = nil,
}






function C.Season.Target(level)
  level = math.max(1, math.min(60, level or 1))
  if level >= 60 then return 100000 end
  if level <= 44 then return math.floor(1004 * level ^ 0.726) end
  local c44 = 1004 * 44 ^ 0.726
  return math.floor(c44 * (100000 / c44) ^ ((level - 44) / 16))
end
