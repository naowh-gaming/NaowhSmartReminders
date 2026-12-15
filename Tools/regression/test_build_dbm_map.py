# Runs Tools/bossmods/build_dbm_map.py over a made-up AddOns folder with one module from each boss mod.
# Run from the repo root: python Tools/regression/test_build_dbm_map.py
import os
import sys
import tempfile

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "bossmods"))
import build_dbm_map  # noqa: E402

BIGWIGS = '''local mod, CL = BigWigs:NewBoss("Test Boss", 2912, 2738)
mod:SetEncounterID(9001)
function mod:GetOptions()
	return {
		{100001, "TANK"}, -- Crushing Blow
		100002, -- Void Breath
		100005, -- Shared Name
		100006, -- Shared Name
		32196, -- Stage 1
	}
end
'''
DBM = '''local mod = DBM:NewMod(2738, "DBM-Test")
mod:SetEncounterID(9001)
local specWarnCrushingBlowDefensive = mod:NewSpecialWarningDefensive(200001, nil, nil, nil, 1, 2)
local timerCrushingBlowCD = mod:NewCDTimer(20, 200001, nil, nil, nil, 5)
local timerVoidBreathCD = mod:NewCDTimer(30, 100002, nil, nil, nil, 3)
local warnSharedName = mod:NewSpellAnnounce(200005, 2)
local warnStage = mod:NewPhaseAnnounce(200009, 2)
'''


def main():
    checks = 0

    def check(ok, why):
        nonlocal checks
        if not ok:
            raise SystemExit("FAIL: " + why)
        checks += 1

    with tempfile.TemporaryDirectory() as tmp:
        for folder, name, text in (("BigWigs_Test", "Boss.lua", BIGWIGS), ("DBM-Test", "Boss.lua", DBM)):
            os.makedirs(os.path.join(tmp, folder))
            with open(os.path.join(tmp, folder, name), "w", encoding="utf-8") as f:
                f.write(text)
        out = os.path.join(tmp, "BossModIDs.lua")
        found = build_dbm_map.main([tmp, "--out", out])
        check(found.get(200001) == (100001, "Test Boss: Crushing Blow"),
              "DBM's warning and timer IDs pair with BigWigs' option of the same name")
        check(100002 not in found, "an ID both boss mods use is left alone")
        check(200005 not in found, "a name BigWigs lists twice is not guessed at")
        check(200009 not in found, "stages are not paired")
        check(all(spell in found for spell in build_dbm_map.KEEP), "the checked pairs are always written")
        with open(out, encoding="utf-8", newline="") as f:
            text = f.read()
        check("    [200001] = 100001, -- Test Boss: Crushing Blow\r\n" in text and text.endswith("}\r\n"),
              "the data file is written with CRLF line ends")
    print("test_build_dbm_map: %d checks passed" % checks)


if __name__ == "__main__":
    main()
