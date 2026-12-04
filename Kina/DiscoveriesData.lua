-- Kina Discoveries, written by tools/discover.lua on 2026-12-04 04:14
local _, C = ...
C.Data = C.Data or {}
C.Data.discoveries = {
  { id = "cr1266931", kind = "craft", name = "EZ-Thro Mana Bomb: craft and sell", where = "Engineering", gph = 581300, unit = "a batch", est = true, found = 1796379253, needs = { prof = { ["Engineering"] = 300 } }, why = "58g 12s profit a craft, 157% over the materials.",
    steps = { { text = "Buy the materials (36g 86s a craft)" }, { text = "Craft 1 EZ-Thro Mana Bomb" }, { text = "Sell on the AH (94g 99s each)" } } },
  { id = "cr12622", kind = "craft", name = "Green Lens: craft and sell", where = "Engineering", gph = 473800, unit = "a batch", est = true, found = 1796379253, needs = { prof = { ["Engineering"] = 265 } }, why = "11g 84s profit a craft, 905% over the materials.",
    steps = { { text = "Buy the materials (1g 30s a craft)" }, { text = "Craft 4 Green Lens" }, { text = "Sell on the AH (13g 15s each)" } } },
  { id = "cr23081", kind = "craft", name = "Hyper-Radiant Flame Reflector: craft and sell", where = "Engineering", gph = 361900, unit = "a batch", est = true, found = 1796379253, needs = { prof = { ["Engineering"] = 290 } }, why = "36g 18s profit a craft, 60% over the materials.",
    steps = { { text = "Buy the materials (59g 70s a craft)" }, { text = "Craft 1 Hyper-Radiant Flame Reflector" }, { text = "Sell on the AH (95g 89s each)" } } },
  { id = "cr1266932", kind = "craft", name = "EZ-Thro Field Transporter: Gadgetzan: craft and sell", where = "Engineering", gph = 98300, unit = "a batch", est = true, found = 1796379253, needs = { prof = { ["Engineering"] = 300 } }, why = "4g 91s profit a craft, 42% over the materials.",
    steps = { { text = "Buy the materials (11g 52s a craft)" }, { text = "Craft 2 EZ-Thro Field Transporter: Gadgetzan" }, { text = "Sell on the AH (16g 44s each)" } } },
  { id = "cr1266933", kind = "craft", name = "SAF-T Emergency Ripper: Everlook: craft and sell", where = "Engineering", gph = 61800, unit = "a batch", est = true, found = 1796379253, needs = { prof = { ["Engineering"] = 300 } }, why = "6g 18s profit a craft, 52% over the materials.",
    steps = { { text = "Buy the materials (11g 84s a craft)" }, { text = "Craft 1 SAF-T Emergency Ripper: Everlook" }, { text = "Sell on the AH (18g 03s each)" } } },
  { id = "vf13941", kind = "vendor", name = "Recipe: Filet of Redgill: vendor to AH", where = "Stranglethorn Vale", gph = 40300, unit = "a trip", est = true, found = 1796379253, why = "Buys at 1g 60s, sells at 3g 09s: 1g 34s each after the AH cut.",
    steps = { { text = "Buy 3 Recipe: Filet of Redgill from Kelsey Yance (via Mr (via Scàrlet) (1g 60s each)" }, { text = "List them on the AH at about 3g 09s (35 sellers now)" } } },
  { id = "vf8495", kind = "vendor", name = "Parrot Cage (Senegal): vendor to AH", where = "Stranglethorn Vale", gph = 38500, unit = "a trip", est = true, found = 1796379253, why = "Buys at 40s 00c, sells at 1g 77s: 1g 28s each after the AH cut.",
    steps = { { text = "Buy 3 Parrot Cage (Senegal) from Narkk (via Scàrlet) (40s 00c each)" }, { text = "List them on the AH at about 1g 77s (39 sellers now)" } } },
  { id = "vf16112", kind = "vendor", name = "Manual: Heavy Silk Bandage: vendor to AH", where = "Arathi Highlands", gph = 32100, unit = "a trip", est = true, found = 1796379253, why = "Buys at 19s 80c, sells at 45s 00c: 22s 95c each after the AH cut.",
    steps = { { text = "Buy 14 Manual: Heavy Silk Bandage from Deneb Walker (19s 80c each)", map = 1417, x = 0.2700, y = 0.5884 }, { text = "List them on the AH at about 45s 00c (140 sellers now)" } } },
  { id = "vf260631", kind = "vendor", name = "Arcane Wine: vendor to AH", where = "Shen'dralas", gph = 25900, unit = "a trip", est = true, found = 1796379253, why = "Buys at 1s 50c, sells at 19s 78c: 17s 29c each after the AH cut.",
    steps = { { text = "Buy 15 Arcane Wine from Kerelle (via Scàrlet) (1s 50c each)" }, { text = "List them on the AH at about 19s 78c (8 sellers now)" } } },
}
