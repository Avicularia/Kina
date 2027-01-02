local _, C = ...







local T = C.Tour
if not T then return end
local G, GR, R, W = "|cffffc54a", "|cff9d9d9d", "|cffff6a50", "|r"

local function widget(part, part2)
  return function()
    if C.ShowWidget then C.ShowWidget(true) end
    local P = C.Widget and C.Widget.Part
    if not P then return nil end
    return P(part), part2 and P(part2) or nil
  end
end
local function mainTab(tab, view)
  return function()
    if C.UI then if view then C.UI.youView = view end end
    if C.Toggle then C.Toggle(tab) end
  end
end
local function mainFrame() return C.UI and C.UI.frame end
local function hideMain() if C.UI and C.UI.frame then C.UI.frame:Hide() end end

local STEPS = {
  { id = "welcome", title = "Welcome to Kina",
    body = "Kina is your gold companion for WoW Forever.\n\n"
      .. "It finds the " .. G .. "hot mobs|r worth farming, tracks your " .. G .. "gold per hour|r live, and when you farm with "
      .. "other Kina users, every Kina keeps the " .. G .. "same record|r of the loot.\n\n"
      .. "Farm with other Kinas and your " .. G .. "Renown|r and rank grow, with titles and cosmetics for everyone to see.\n\n"
      .. GR .. "This tour shows you every part of Kina. It takes about two minutes.|r" },

  { id = "minimap", title = "Your Kina button",
    body = "Click the Kina coin on your minimap to open the Kina window. Drag it to move it around the minimap.\n\n"
      .. "You can also type " .. G .. "/kina|r.",
    target = function() return _G.KinaMinimapButton end },

  { id = "widget", title = "The farm widget",
    body = "Your farm at a glance: your gold per hour, the farm clock and what you've made, live.\n\n"
      .. "Drag it by the iron bar to put it anywhere. Hide or show it in Settings, or with " .. G .. "/kina widget|r.",
    target = widget("frame"), side = "RIGHT" },


  { id = "compact", title = "Make it smaller",
    body = "The " .. G .. "minimize button|r beside the X shrinks the widget to just the gold, the clock and the boxes. "
      .. "Press it again for the minimalist widget, and once more to bring everything back.\n\n"
      .. G .. "Right-click|r the widget any time for Start, Pause, the farm log and Kina.",
    target = widget("miniBtn") },

  { id = "start", title = "Start and stop a farm",
    body = "Press " .. G .. "Start|r when you begin farming. If other Kina users are in your group, they get an invite, "
      .. "and everyone who joins shares " .. G .. "one farm log|r. Your widget keeps showing what you make.\n\n"
      .. "Press " .. G .. "Stop|r when you're done. It stops the farm for everyone. If whoever started it has logged off, "
      .. "Stop takes you out of the farm on your own.",
    rules = "- A farm counts for Renown after " .. G .. "15 minutes|r (paused time doesn't count).\n"
      .. "- If anyone in the farm is " .. R .. "under level 10|r, the farm gives no progression. The gold tracking still works.\n"
      .. "- A solo farm runs until you press Stop. A group farm stops itself " .. G .. "an hour after its last kill|r.",
    target = widget("go") },

  { id = "tiles", title = "The numbers",

    body = G .. "LOOTED|r  what you made: loot, coin and quests, minus what you used. Items count at "
      .. "their best price: auction house, vendor or disenchant.\n"
      .. G .. "XP / HOUR|r  your character's experience per hour. At max level the first box takes the whole row.\n\n"
      .. "Farming with others? The group's total is on the farm's page in the " .. G .. "Ledger|r.",
    target = widget("tNet", "tKills") },

  { id = "sound", title = "Sound",
    body = "Kina plays a few short sounds: farm start and stop, payments, level ups, and its theme when a farm ends. "
      .. "Click the speaker for a volume slider; slide to the bottom to mute.\n\n"
      .. GR .. "While the theme plays, the game's music pauses, then comes back.|r",
    target = widget("snd") },

  { id = "party", title = "Your party",
    body = "In a group, the widget gets a " .. G .. "Party|r button: click it for each portrait in its owner's ring, with their rank.\n\n"
      .. "Click a portrait to open that player's Kina profile.",
    target = function()
      local s = C.Widget and C.Widget.Part and C.Widget.Part("strip")
      if s and s:IsShown() then return s end
      return C.Widget and C.Widget.Part and C.Widget.Part("frame")
    end },

  { id = "commend", title = "Commendations",
    body = "At the end of a qualifying farm, this window asks how your partners did. "
      .. "Give a " .. G .. "thumbs up|r to the ones who made it great, and a " .. R .. "thumbs down|r if someone was a problem.\n\n"
      .. "It stays open until you press Done; then that farm's commendations are closed.",
    rules = "- Up to " .. G .. "2 thumbs up per farm|r: each gives that player +10% Renown for that farm.\n"
      .. "- Thumbs down for as many as deserve one: it shows on their profile, nothing more. Never both to the same person.\n"
      .. "- Never to yourself or your own characters.",
    target = function()
      if C.Vouch and C.Vouch.ShowPrompt then C.Vouch.ShowPrompt(true) end
      return _G.KinaCommend
    end,
    close = function() if _G.KinaCommend then _G.KinaCommend:Hide() end end },


  { id = "hot", title = "Hot Farms",
    body = "Where to farm right now. Every mob near your level, with its " .. G .. "gold per kill|r and " .. G .. "why|r: the drop "
      .. "that makes it worth it and how often it drops.\n\n"
      .. "|cffff7a1aHOT|r mobs stand out in their zone or drop something on a price streak; " .. GR .. "best|r is the top of each level. "
      .. "Hot mobs carry the burning Kina logo on their nameplate.\n\n"
      .. "Turn on " .. G .. "Dungeons|r or " .. G .. "Elites|r at the top to add those mobs. " .. G .. "All levels|r shows every level, and "
      .. G .. "Gathering|r lists the nodes you can gather.",
    rules = "- The list updates right after an AH scan, so scan now and then to keep it fresh.\n"
      .. "- A HOT mob's logo lights up after 30 of your own kills.",
    open = mainTab("Hot Farms"), target = mainFrame, close = hideMain },

  { id = "session", title = "The Session page",
    body = "Your farm in detail: every kill and item in the shared log, who looted it, and what it's worth.\n\n"
      .. "Right-click a partner's item to " .. G .. "leave it out|r of the farm, or " .. G .. "dispute|r its price.",
    rules = "- You can't leave out your own loot. A partner can.\n"
      .. "- A dispute counts the item at its vendor price for everyone, and it's logged.",
    open = mainTab("Session"), target = mainFrame, close = hideMain },

  { id = "ledger", title = "The Ledger",
    body = "Every farm you've done, with what the group looted. " .. G .. "Gold flow|r and "
      .. G .. "XP|r show where your gold and Renown came from.",
    open = mainTab("Ledger"), target = mainFrame, close = hideMain },

  { id = "you", title = "Your profile",
    body = "Your Kina " .. G .. "level|r (I to XX), your " .. G .. "Renown|r rank and title, the gold plate (gold farmed or gold "
      .. "per hour: click it), and your farming record. The Commendations and Farm stats pages show who you farm with most.\n\n"
      .. "Other players' profiles look the same: click a party portrait or a name.",
    rules = "Renown come from farms another Kina confirmed:\n"
      .. "- 10 a minute while you're active, times your pace for your level (0.5x to 3x).\n"
      .. "- Bonuses add up: party, daily streak, campfire, track levels, and +10% per commendation.\n"
      .. "- Quest gold and XP never count.",
    open = mainTab("You", "you"), target = mainFrame, close = hideMain },

  { id = "standing", title = "Renown",
    body = "Renown is your farming rank: ten ranks from " .. G .. "the Wanderer|r to " .. G .. "the Everlasting|r, each a title "
      .. "in its quality color, for everyone to see.",
    rules = "- It only goes up: nothing you do loses Renown.\n"
      .. "- Each season starts every track and its bonus over. Your titles and cosmetics stay.",
    open = mainTab("You", "you"), target = mainFrame, close = hideMain },


  { id = "cosmetics", title = "Your cosmetics",
    body = "The " .. G .. "Cosmetics|r button, bottom left of your profile: choose your title, the pet that stands on your profile, "
      .. "and your window skin and ring. " .. G .. "Demo|r shows a skin running before you've earned it.",
    rules = "- The Pets track (You > Pets) earns titles and two skins: Scarlet Rose at level 5, Scarlet Obsession at level 10.\n"
      .. "- Everything you earn stays yours forever.",
    open = mainTab("You", "you"), target = function() return C.UI and C.UI.cosmeticsButton or mainFrame() end, close = hideMain },

  { id = "settings", title = "Settings",
    body = "Switches for everything: data sharing with your group, farm options (the AH scan question, farm stats posted to party chat), "
      .. "sounds, the widget, and item tooltips.",
    rules = "- Keep Kina up to date. When someone in your group runs a newer Kina, your Renown and Kina XP are saved "
      .. "instead of added, and added the moment you update. Nothing is lost.",
    open = mainTab("Settings"), target = mainFrame, close = hideMain },

  { id = "tooltip", title = "Item tooltips",
    body = "Kina adds a price block to the top of item tooltips: auction, vendor and disenchant values, "
      .. "and the best way to turn the item into gold.\n\n"
      .. "Turn it off, or show only Kina's part, in Settings > Item tooltips.",
    target = function()
      if not (GameTooltip and GameTooltip.SetOwner) then return nil end
      GameTooltip:SetOwner(UIParent, "ANCHOR_NONE"); GameTooltip:ClearAllPoints(); GameTooltip:SetPoint("CENTER", UIParent, "CENTER", -220, 40)


      local done = false
      local CC = C_Container
      if CC and CC.GetContainerNumSlots and CC.GetContainerItemID and GameTooltip.SetBagItem then
        for bag = 0, 4 do
          for slot = 1, (CC.GetContainerNumSlots(bag) or 0) do
            local id = CC.GetContainerItemID(bag, slot)
            local sell = id and C_Item and C_Item.GetItemInfo and select(11, C_Item.GetItemInfo(id))
            if id and (sell or 0) > 0 and not done then done = pcall(GameTooltip.SetBagItem, GameTooltip, bag, slot) end
          end
        end
      end
      if not done and GameTooltip.SetHyperlink then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:2589") end
      GameTooltip:Show()
      return GameTooltip
    end,
    close = function() if GameTooltip then GameTooltip:Hide() end end },

  { id = "help", title = "Help, any time",
    body = "The " .. G .. "Help|r tab explains every rule in plain words, and can replay this tour.\n\n"
      .. "Commands: " .. G .. "/kina|r opens Kina, " .. G .. "/kina tour|r replays this, " .. G .. "/kina help|r opens Help.",
    open = mainTab("Help"),
    target = function() return C.UI and C.UI.tabButtons and C.UI.tabButtons.Help end,
    beside = mainFrame, close = hideMain },

  { id = "done", title = "You're ready",

    body = function() return "1.  Group up with other Kina users.\n"
      .. "2.  Press " .. G .. "Start|r and farm together for 15 minutes or more.\n"
      .. "3.  Press " .. G .. "Stop|r, and scan the auction house when asked.\n"
      .. "4.  Commend the partners who made it great: each one is +10% for them.\n\n"
      .. "Good hunting!"
      .. ((T.Rewarded and not T.Rewarded()) and ("\n\n" .. G .. "One more thing: finishing the tour earns you " .. ((C.Rep and C.Rep.TOUR_XP) or 50)
        .. " XP. Press Finish to claim it!|r") or "") end },
}

for _, s in ipairs(STEPS) do T.Add(s) end
