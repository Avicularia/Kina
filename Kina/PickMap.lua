-- Kina


local _, C = ...
local P = C.Pockets
local SQUARE = 1 / 24
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local PAYS = {
  { 0.66, { 1, 0.78, 0.25 }, "One of the best here" },
  { 0.33, { 0.75, 0.75, 0.72 }, "Pays about half as well as the best" },
  { 0, { 0.62, 0.38, 0.2 }, "Pays little" },
}
local PM = {}
C.PickMap = PM


function PM.Squares(map)
  local at, list, best = {}, {}, 0
  for npc, e in pairs(P.DB().loot) do
    local per
    for _, s in ipairs(e.locs or {}) do
      if s.m == map then
        per = per or P.PerPick(e) or 0
        local key = math.floor(s.x / SQUARE) * 100 + math.floor(s.y / SQUARE)
        local q = at[key]
        if not q then q = { x = 0, y = 0, picks = 0, gold = 0, mobs = {} }; at[key] = q; list[#list + 1] = q end
        local n = s.n or 1
        q.x, q.y, q.picks, q.gold = q.x + s.x * n, q.y + s.y * n, q.picks + n, q.gold + per * n
        local m = q.mobs[npc]
        if m then m.picks = m.picks + n else q.mobs[npc] = { name = e.name or "a mob", picks = n, per = per } end
      end
    end
  end
  for _, q in ipairs(list) do
    q.x, q.y, q.per = q.x / q.picks, q.y / q.picks, q.gold / q.picks
    best = math.max(best, q.per)
    local mobs = {}
    for _, m in pairs(q.mobs) do mobs[#mobs + 1] = m end
    table.sort(mobs, function(a, b) if a.per ~= b.per then return a.per > b.per end return a.name < b.name end)
    q.mobs = mobs
  end
  for _, q in ipairs(list) do q.share = best > 0 and q.per / best or 0 end
  return list
end
local function pays(share) for _, row in ipairs(PAYS) do if share >= row[1] then return row end end end
PM.Pays = pays

if not (MapCanvasPinMixin and MapCanvasDataProviderMixin and CreateFromMixins) then return end

KinaPickMapSpot = CreateFromMixins(MapCanvasPinMixin)
function KinaPickMapSpot:OnLoad()
  if self.UseFrameLevelType then self:UseFrameLevelType("PIN_FRAME_LEVEL_AREA_POI") end
  if self.SetScalingLimits then self:SetScalingLimits(1, 0.9, 1.15) end
  self.rim = self:CreateTexture(nil, "BACKGROUND"); self.rim:SetAllPoints(); self.rim:SetTexture(ROUND)
  self.bag = self:CreateTexture(nil, "ARTWORK"); self.bag:SetPoint("TOPLEFT", 2, -2); self.bag:SetPoint("BOTTOMRIGHT", -2, 2)
  self.bag:SetTexture(P.ICON)
  local cut = self.CreateMaskTexture and self:CreateMaskTexture()
  if cut then cut:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); cut:SetAllPoints(self.bag); self.bag:AddMaskTexture(cut) end
end
function KinaPickMapSpot:OnAcquired(q)
  self.square = q
  local size = 16 + math.min(8, math.sqrt(q.picks))
  self:SetSize(size, size); self:SetPosition(q.x, q.y)
  local c = pays(q.share)[2]
  self.rim:SetVertexColor(c[1], c[2], c[3])
end

function KinaPickMapSpot:CheckMouseButtonPassthrough(...)
  local base = MapCanvasPinMixin.CheckMouseButtonPassthrough
  if base and not InCombatLockdown() then base(self, ...) end
end
function KinaPickMapSpot:OnMouseEnter()
  local q = self.square
  if not (q and GameTooltip) then return end
  local row = pays(q.share)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:AddDoubleLine("You picked pockets here", q.picks .. (q.picks == 1 and " time" or " times"), 1, 0.82, 0.3, 0.8, 0.76, 0.66)
  GameTooltip:AddLine(C.Money(math.floor(q.per + 0.5)) .. " a pick. " .. row[3] .. ".", row[2][1], row[2][2], row[2][3])
  for i = 1, math.min(6, #q.mobs) do
    GameTooltip:AddDoubleLine(q.mobs[i].name, C.Money(math.floor(q.mobs[i].per + 0.5)), 1, 1, 1, 0.85, 0.85, 0.85)
  end
  GameTooltip:Show()
end
function KinaPickMapSpot:OnMouseLeave() if GameTooltip then GameTooltip:Hide() end end

local layer = CreateFromMixins(MapCanvasDataProviderMixin)
local SPOT = "KinaPickMapSpotTemplate"
function layer:RemoveAllData() self:GetMap():RemoveAllPinsByTemplate(SPOT) end
function layer:RefreshAllData()
  local canvas = self:GetMap()
  canvas:RemoveAllPinsByTemplate(SPOT)
  local id = P.Active() and P.DB().opts.pins and canvas:GetMapID()
  for _, q in ipairs(id and PM.Squares(id) or {}) do canvas:AcquirePin(SPOT, q) end
end
layer.RefreshAllData = C.Safe("pick map", layer.RefreshAllData)
function P.RefreshPins()
  local canvas = PM.on and layer:GetMap()
  if canvas and canvas:IsShown() then layer:RefreshAllData() end
end
C.On("PLAYER_LOGIN", function()
  if PM.on or not (WorldMapFrame and WorldMapFrame.AddDataProvider) then return end
  local ok, err = pcall(WorldMapFrame.AddDataProvider, WorldMapFrame, layer)
  PM.on = ok
  if not ok then C.LogError("pick map", err) end
end)
