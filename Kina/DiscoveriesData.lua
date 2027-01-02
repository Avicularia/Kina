-- Kina
local _, C = ...
C.Data = C.Data or {}
C.Data.discoveries = {
  { id = "vf21939", kind = "vendor", name = "Fel Elemental Rod: vendor to AH", where = "Winterspring", gph = 806700, unit = "a trip", est = true, found = 1797640563, why = "Buys at 36g 00s, sells at 48g 50s: 10g 08s each after the AH cut.",
    steps = { { text = "Buy 8 Fel Elemental Rod from Vi'el (via Mr) (36g 00s each)" }, { text = "List them on the AH at about 48g 50s (5 sellers now; Kina counts up to 53 gone a day, but only 2-23 are ever listed, so sell 8 a trip)" } } },
  { id = "vf17029", kind = "vendor", name = "Sacred Candle: vendor to AH", where = "Arathi Highlands", gph = 5700, unit = "a trip", est = true, found = 1797640563, why = "Buys at 9s 00c, sells at 12s 49c: 2s 86c each after the AH cut.",
    steps = { { text = "Buy 20 Sacred Candle from Deneb Walker (9s 00c each)", map = 1417, x = 0.2700, y = 0.5884 }, { text = "List them on the AH at about 12s 49c (21 sellers now, about 221 sell a day)" } } },
}
