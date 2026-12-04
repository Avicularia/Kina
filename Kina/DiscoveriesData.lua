-- Kina Discoveries, written by tools/discover.lua on 2026-12-04 13:20
local _, C = ...
C.Data = C.Data or {}
C.Data.discoveries = {
  { id = "cr1266933", kind = "craft", name = "SAF-T Emergency Ripper: Everlook: craft and sell", where = "Engineering", gph = 309200, unit = "a batch", est = true, found = 1796412027, needs = { prof = { ["Engineering"] = 300 } }, why = "6g 18s profit a craft, 52% over the materials.",
    steps = { { text = "Buy the materials (11g 84s a craft)" }, { text = "Craft 5 SAF-T Emergency Ripper: Everlook" }, { text = "Sell on the AH (18g 03s each, about 22 sell a day)" } } },
  { id = "cr23489", kind = "craft", name = "Ultrasafe Transporter - Gadgetzan: craft and sell", where = "Engineering", gph = 230500, unit = "a batch", est = true, found = 1796412027, needs = { prof = { ["Engineering"] = 285 } }, why = "2g 56s profit a craft, 33% over the materials.",
    steps = { { text = "Buy the materials (7g 73s a craft)" }, { text = "Craft 9 Ultrasafe Transporter - Gadgetzan" }, { text = "Sell on the AH (10g 29s each, about 36 sell a day)" } } },
  { id = "cr1266932", kind = "craft", name = "EZ-Thro Field Transporter: Gadgetzan: craft and sell", where = "Engineering", gph = 196700, unit = "a batch", est = true, found = 1796412027, needs = { prof = { ["Engineering"] = 300 } }, why = "4g 91s profit a craft, 42% over the materials.",
    steps = { { text = "Buy the materials (11g 52s a craft)" }, { text = "Craft 4 EZ-Thro Field Transporter: Gadgetzan" }, { text = "Sell on the AH (16g 44s each, about 19 sell a day)" } } },
  { id = "cr19793", kind = "craft", name = "Lifelike Mechanical Toad: craft and sell", where = "Engineering", gph = 114900, unit = "a batch", est = true, found = 1796412027, needs = { prof = { ["Engineering"] = 265 } }, why = "2g 29s profit a craft, 56% over the materials.",
    steps = { { text = "Buy the materials (4g 07s a craft)" }, { text = "Craft 5 Lifelike Mechanical Toad" }, { text = "Sell on the AH (6g 37s each, about 21 sell a day)" } } },
  { id = "vf16042", kind = "vendor", name = "Schematic: Thorium Widget: vendor to AH", where = "Ironforge", gph = 65600, unit = "a trip", est = true, found = 1796412027, why = "Buys at 1g 08s, sells at 1g 99s: 81s 99c each after the AH cut.",
    steps = { { text = "Buy 8 Schematic: Thorium Widget from Gearcutter Cogspinne (via Scàrlet) (1g 08s each)" }, { text = "List them on the AH at about 1g 99s (21 sellers now, about 32 sell a day)" } } },
  { id = "cr12617", kind = "craft", name = "Deepdive Helmet: craft and sell", where = "Engineering", gph = 57500, unit = "a batch", est = true, found = 1796412027, needs = { prof = { ["Engineering"] = 230 } }, why = "1g 91s profit a craft, 136% over the materials.",
    steps = { { text = "Buy the materials (1g 40s a craft)" }, { text = "Craft 3 Deepdive Helmet" }, { text = "Sell on the AH (3g 31s each, about 12 sell a day)" } } },
  { id = "vf6039", kind = "vendor", name = "Recipe: Giant Clam Scorcho: vendor to AH", where = "Stranglethorn Vale", gph = 33700, unit = "a trip", est = true, found = 1796412027, why = "Buys at 50s 00c, sells at 97s 00c: 42s 15c each after the AH cut.",
    steps = { { text = "Buy 8 Recipe: Giant Clam Scorcho from Kelsey Yance (via Mr (via Scàrlet) (50s 00c each)" }, { text = "List them on the AH at about 97s 00c (43 sellers now, about 35 sell a day)" } } },
  { id = "vf16112", kind = "vendor", name = "Manual: Heavy Silk Bandage: vendor to AH", where = "Arathi Highlands", gph = 26300, unit = "a trip", est = true, found = 1796412027, why = "Buys at 19s 80c, sells at 34s 67c: 13s 13c each after the AH cut.",
    steps = { { text = "Buy 20 Manual: Heavy Silk Bandage from Deneb Walker (19s 80c each)", map = 1417, x = 0.2700, y = 0.5884 }, { text = "List them on the AH at about 34s 67c (140 sellers now, about 284 sell a day)" } } },
  { id = "vf17038", kind = "vendor", name = "Ironwood Seed: vendor to AH", where = "Arathi Highlands", gph = 5300, unit = "a trip", est = true, found = 1796412027, why = "Buys at 18s 00c, sells at 24s 57c: 5s 34c each after the AH cut.",
    steps = { { text = "Buy 10 Ironwood Seed from Deneb Walker (18s 00c each)", map = 1417, x = 0.2700, y = 0.5884 }, { text = "List them on the AH at about 24s 57c (24 sellers now, about 40 sell a day)" } } },
}
