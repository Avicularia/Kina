-- Kina







local _, C = ...
local U = {}
C.Update = U
U.URL = "https://www.curseforge.com/projects/1793386"
U.NEED_PLAYERS = 3

local function verNum(v)
  local a, b, c = tostring(v or ""):match("^(%d+)%.(%d+)%.?(%d*)")
  return a and (tonumber(a) * 10000 + tonumber(b) * 100 + (tonumber(c) or 0)) or 0
end
U.VerNum = verNum
local seen = {}
U.newest = nil


U.KEEP = 3 * 86400
local function believe(v)
  if verNum(v) <= verNum(C.version) then return end
  if v == U.newest and C.db and C.Now then C.db.updateNewestAt = C.Now() end
  if not U.newest or verNum(v) > verNum(U.newest) then
    U.newest = v
    U.shown = false
    if C.After then C.After(1, function() pcall(U.Notify) end) end
  end
end
function U.Heard(from, v)
  if type(v) ~= "string" or not v:match("^%d+%.%d+") then return end
  if verNum(v) <= verNum(C.version) then return end
  if C.Net and C.Net.IsDeveloper(from) then believe(v); return end
  seen[v] = seen[v] or {}
  seen[v][tostring(from):lower()] = true
  local n = 0
  for _ in pairs(seen[v]) do n = n + 1 end
  if n >= U.NEED_PLAYERS then believe(v) end
end
function U.Available() return U.newest ~= nil and verNum(U.newest) > verNum(C.version) end



function U.Announced()
  local pub = C.PUBLIC_VERSION
  if pub and verNum(pub) < verNum(C.version) then return pub end
  return C.version
end


local win
local function build()
  win = CreateFrame("Frame", "KinaUpdateWindow", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  win:SetSize(420, 210); win:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
  win:SetFrameStrata("FULLSCREEN_DIALOG"); win:SetFrameLevel(120); win:SetClampedToScreen(true); win:EnableMouse(true); win:SetMovable(true)
  win:RegisterForDrag("LeftButton"); win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
  if C.Skin and C.Skin.On and C.Skin.On() and C.Skin.Frame then C.Skin.Frame(win, 20) elseif win.SetBackdrop then
    win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    win:SetBackdropColor(0.07, 0.055, 0.04, 0.97); win:SetBackdropBorderColor(0.3, 0.85, 0.4)
  end
  local logo = win:CreateTexture(nil, "ARTWORK"); logo:SetSize(40, 40); logo:SetPoint("TOPLEFT", 18, -16)
  logo:SetTexture("Interface\\AddOns\\Kina\\Media\\KinaLogo")
  win.title = C.Text(win, "OVERLAY", "GameFontNormalLarge"); win.title:SetPoint("LEFT", logo, "RIGHT", 10, 6)
  win.sub = C.Text(win, "OVERLAY", "GameFontHighlightSmall"); win.sub:SetPoint("TOPLEFT", win.title, "BOTTOMLEFT", 0, -3)
  win.body = C.Text(win, "OVERLAY", "GameFontHighlight"); win.body:SetPoint("TOPLEFT", 20, -70); win.body:SetPoint("TOPRIGHT", -20, -70)
  win.body:SetJustifyH("LEFT"); if win.body.SetWordWrap then win.body:SetWordWrap(true) end
  win.body:SetText("Open the |cffffc54aCurseForge app|r and press |cffffc54aUpdate|r on Kina, then fully restart WoW.\nNo app? Copy the link (Ctrl+C) and download it there.")
  local eb = CreateFrame("EditBox", nil, win, "InputBoxTemplate")
  eb:SetSize(300, 20); eb:SetPoint("BOTTOMLEFT", 26, 44); eb:SetAutoFocus(false)
  eb:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  eb:SetScript("OnTextChanged", function(self) if self:GetText() ~= U.URL then self:SetText(U.URL); self:HighlightText() end end)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  win.link = eb
  local ok = CreateFrame("Button", nil, win, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(ok) end
  ok:SetSize(110, 24); ok:SetPoint("BOTTOMRIGHT", -16, 12); ok:SetText("Got it")
  ok:SetScript("OnClick", function() win:Hide() end)
  local copy = CreateFrame("Button", nil, win, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(copy) end
  copy:SetSize(70, 22); copy:SetPoint("LEFT", eb, "RIGHT", 8, 0); copy:SetText("Select")
  copy:SetScript("OnClick", function() eb:SetFocus(); eb:HighlightText() end)
  local x = CreateFrame("Button", nil, win, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -4, -4)
    if C.Skin and C.Skin.CornerX then C.Skin.CornerX(win, x) end
  tinsert(UISpecialFrames, "KinaUpdateWindow")
  win:Hide()
end
function U.Show()
  if not U.Available() then return false end
  if not win then build() end
  win.title:SetText("|cff3fd03fKina " .. U.newest .. " is out|r")
  win.sub:SetText("|cff9d9d9dYou have " .. tostring(C.version) .. "|r")
  win.link:SetText(U.URL)
  win:Show(); win:Raise()
  return true
end





function U.Refresh() end
local loginAt
local function say()
  if not U.Available() or U.said then return end
  U.said = true
  if C.Print then C.Print("|cff3fd03fKina " .. tostring(U.newest) .. " is out|r (you have " .. tostring(C.version)
    .. "). Update it in the CurseForge app, then fully restart WoW.") end
end
function U.Notify()
  if not U.Available() then return end
  if C.db then C.db.updateNewest = U.newest; C.db.updateNewestAt = C.Now and C.Now() or nil end

  if loginAt and C.Now and C.Now() - loginAt <= 90 then say() end
end
C.On("PLAYER_LOGIN", function()
  loginAt = C.Now and C.Now() or 0
  local saved = C.db and C.db.updateNewest
  local at = C.db and tonumber(C.db.updateNewestAt)
  local now = C.Now and C.Now() or 0
  if saved and at and now - at > U.KEEP then saved = nil end
  if saved and verNum(saved) > verNum(C.version) then
    U.newest = U.newest or saved
    if not at and C.db then C.db.updateNewestAt = now end
  elseif C.db then C.db.updateNewest = nil; C.db.updateNewestAt = nil end
  if C.After then C.After(8, function() pcall(say) end); C.After(60, function() pcall(say) end) end
end)



C.On("PLAYER_LOGIN", function()
  if C.After then C.After(20, function() if C.Net and C.Net.Broadcast then C.Net.Broadcast("V|" .. tostring(U.Announced())) end end) end
end)
if C.After then
  C.After(0, function()
    if not C.Net then return end
    C.Net.On("V", function(from, f) U.Heard(from, f[2]) end)
    C.Net.On("O", function(from, f) U.Heard(from, f[2]) end)
  end)
end
